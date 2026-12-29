import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../comm/native_comm.dart';
import '../core/ar_furniture.dart';
import '../core/business.dart';
import '../core/core_services.dart';
import '../core/furniture.dart';
import '../core/furniture_export.dart';
import '../core/furniture_pdf.dart';
import '../core/stage5_router.dart';
import 'ai_service.dart';
import 'todo_service.dart';

/// Aşama 5'in gerçek bağlantıları: şifreli kayıt, yapay zekâ, pano, GitHub'ın
/// herkese açık API'si (anahtarsız), dosya paylaşımı ve hatırlatıcılar.
class Stage5Service extends ChangeNotifier implements Stage5Port {
  Stage5Service._();
  static final Stage5Service instance = Stage5Service._();

  @override
  BusinessBook book = BusinessBook();
  FurnitureProject _furniture = FurnitureProject();
  bool _headset = false;
  bool _loaded = false;
  late final Stage5Router router = Stage5Router(this);

  Future<void> init() async {
    if (_loaded) return;
    final core = CoreServices.instance;
    await core.init();
    try {
      final j = await core.stage5Store.load();
      if (j is Map) {
        book.loadJsonString(j['book'] as String?);
        _furniture = FurnitureProject.fromJson(j['furniture']);
      }
    } catch (e) {
      core.recordError('stage5.load', e);
    }
    _loaded = true;
  }

  /// Sesli komuttan önce kulaklık durumunu tazeler.
  Future<Stage5Reply?> handle(String text) async {
    if (!_loaded) return null;
    try {
      _headset = await NativeComm.instance.headsetConnected();
    } catch (_) {
      _headset = false;
    }
    return router.handle(text);
  }

  @override
  FurnitureProject get furniture => _furniture;
  @override
  set furniture(FurnitureProject p) {
    _furniture = p;
    notifyListeners();
  }

  @override
  bool get privateAudio => _headset;
  @override
  bool get canChat => AiService.instance.canChat;
  @override
  DateTime now() => DateTime.now();

  @override
  void save() => unawaited(_save());

  Future<void> _save() async {
    if (!_loaded) return;
    try {
      await CoreServices.instance.stage5Store.save({'book': book.toJsonString(), 'furniture': _furniture.toJson()});
    } catch (e) {
      CoreServices.instance.recordError('stage5.save', e);
    }
    notifyListeners();
  }

  @override
  Future<String?> ask(String system, String user) async {
    try {
      final r = await AiService.instance.chatMessages([
        {'role': 'system', 'content': system},
        {'role': 'user', 'content': user},
      ]);
      CoreServices.instance.recordAiUsage('forge');
      return r;
    } catch (e) {
      CoreServices.instance.recordAiUsage('forge', failed: true);
      CoreServices.instance.recordError('forge.ai', e);
      return null;
    }
  }

  @override
  Future<String?> clipboard() async {
    try {
      return (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<dynamic> githubGet(String path) async {
    try {
      final readme = path.endsWith('/readme');
      final res = await http.get(Uri.https('api.github.com', '/$path'), headers: {
        'Accept': readme ? 'application/vnd.github.raw' : 'application/vnd.github+json',
        'User-Agent': 'jarvis-tr-app',
      }).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      if (readme) return {'text': utf8.decode(res.bodyBytes, allowMalformed: true)};
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> addReminder(String title, DateTime due) async {
    try {
      await TodoService.instance.addTask(title, dueDate: due);
    } catch (e) {
      CoreServices.instance.recordError('stage5.reminder', e);
    }
  }

  static const _ar = MethodChannel('jarvis/ar');

  @override
  Future<String?> arAvailability() async {
    try {
      return await _ar.invokeMethod<String>('availability');
    } catch (e) {
      CoreServices.instance.recordError('stage5.ar', e);
      return null;
    }
  }

  @override
  Future<String?> openAr(ArPayload payload) async {
    try {
      return await _ar.invokeMethod<String>('open', payload.toArgs());
    } on PlatformException catch (e) {
      return e.code == 'AR_BUSY' ? 'closed' : 'error:${e.code}';
    } catch (e) {
      CoreServices.instance.recordError('stage5.ar', e);
      return 'error:${e.runtimeType}';
    }
  }

  String get _baseName {
    final raw = [_furniture.customer, _furniture.name].where((e) => e.trim().isNotEmpty).join('-');
    final n = raw.isEmpty ? 'mobilya' : raw;
    return n.replaceAll(RegExp(r'[^A-Za-z0-9ÇĞİÖŞÜçğıöşü_-]+'), '_');
  }

  /// Dosyayı uygulamanın geçici klasöründe oluşturur ve Android paylaşım
  /// penceresini açar. Nereye gideceğini kullanıcı seçer.
  Future<File?> exportFile(String kind) async {
    if (_furniture.items.isEmpty) return null;
    final t = _furniture.totals();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$_baseName.$kind');
    switch (kind) {
      case 'csv':
        await file.writeAsString(cutListCsv(t, project: _furniture.name));
      case 'dxf':
        await file.writeAsString(layoutDxf(t), encoding: latin1);
      case 'obj':
        await file.writeAsString(projectObj(t));
      default:
        final font = await rootBundle.load('assets/fonts/DejaVuSans.ttf');
        final bold = await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf');
        final bytes = await furniturePdf(
            font: font,
            boldFont: bold,
            project: _furniture.name.isEmpty ? 'Mobilya projesi' : _furniture.name,
            totals: t,
            cost: costReport(t, _furniture.prices),
            quote: _furniture.lastQuote);
        await file.writeAsBytes(bytes);
    }
    return file;
  }

  @override
  Future<String?> share(String kind) async {
    try {
      final f = await exportFile(kind);
      if (f == null) return null;
      unawaited(SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: 'JARVIS mobilya: ${_furniture.name}')));
      return f.uri.pathSegments.last;
    } catch (e) {
      CoreServices.instance.recordError('stage5.share', e);
      return null;
    }
  }

  /// Ekrandan düzenleme sonrası.
  void changed() => save();
}
