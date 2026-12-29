import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/atlas.dart';
import '../core/authority.dart';
import '../core/core_services.dart';
import 'stage7_service.dart';
import '../core/home_control.dart';
import '../core/pc_link.dart';
import '../core/stage6_router.dart';
import 'ai_service.dart';
import 'settings_service.dart';
import 'todo_service.dart';

/// Aşama 6'nın gerçek bağlantıları: herkese açık veri kaynakları (anahtarsız),
/// kullanıcının kendi Brave/AIS anahtarları, Home Assistant ve JARVIS PC
/// yardımcısı (AES-256-GCM). Ayarlar cihazda şifreli saklanır.
class Stage6Service extends ChangeNotifier implements Stage6Port {
  Stage6Service._();
  static final Stage6Service instance = Stage6Service._();

  late final Stage6Router router = Stage6Router(this);
  final http.Client _http = http.Client();
  bool _loaded = false;

  GeoPlace? _homeCity;
  String _braveKey = '';
  String _aisKey = '';
  List<NewsFeed> _feeds = List.of(kDefaultFeeds);
  PcPairing? _pc;
  bool _continuity = false;

  List<HaEntity> _haCache = [];
  String? lastHaError;
  String? lastPcError;
  DateTime? lastPcSeen;

  /// Bilgisayar işi bitince ya da devamlılık mesajı gelince JARVIS konuşur.
  void Function(String text)? onAnnounce;

  /// Bilgisayardaki sayfadan yazılan mesaj -> normal komut akışı.
  Future<void> Function(String text)? onRemoteCommand;

  Timer? _inboxTimer;
  final Map<String, Timer> _jobs = {};
  final List<Map<String, String>> _recentTurns = [];
  DateTime _lastPush = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> init() async {
    if (_loaded) return;
    final core = CoreServices.instance;
    await core.init();
    try {
      final j = await core.stage6Store.load();
      if (j is Map) {
        final city = j['homeCity'];
        if (city is Map) _homeCity = GeoPlace.fromJson(city.cast<String, dynamic>());
        _braveKey = (j['braveKey'] as String?) ?? '';
        _aisKey = (j['aisKey'] as String?) ?? '';
        final feeds = j['feeds'];
        if (feeds is List && feeds.isNotEmpty) {
          _feeds = [
            for (final f in feeds)
              if (f is Map && f['url'] is String) NewsFeed('${f['name'] ?? f['url']}', f['url'] as String)
          ];
        }
        final pc = j['pc'];
        if (pc is Map) _pc = PcPairing.fromJson(pc.cast<String, dynamic>());
        _continuity = j['continuity'] == true;
      }
    } catch (e) {
      core.recordError('stage6.load', e);
    }
    core.turnListeners.add(_onTurn);
    core.authority.registerStopHandler(stopAll);
    _loaded = true;
    _applyContinuity();
  }

  Future<Stage6Reply?> handle(String text) async {
    if (!_loaded) return null;
    return router.handle(text);
  }

  Future<void> _save() async {
    if (!_loaded) return;
    try {
      await CoreServices.instance.stage6Store.save({
        'homeCity': _homeCity?.toJson(),
        'braveKey': _braveKey,
        'aisKey': _aisKey,
        'feeds': [for (final f in _feeds) f.toJson()],
        'pc': _pc?.toJson(),
        'continuity': _continuity,
      });
    } catch (e) {
      CoreServices.instance.recordError('stage6.save', e);
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ genel

  @override
  DateTime now() => DateTime.now();

  @override
  Future<String?> fetch(Uri uri, {Map<String, String> headers = const {}}) async {
    try {
      final r = await _http
          .get(uri, headers: {'User-Agent': 'JARVIS-TR/1.9 (Android)', ...headers})
          .timeout(const Duration(seconds: 12));
      if (r.statusCode < 200 || r.statusCode >= 300) return null;
      return utf8.decode(r.bodyBytes, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  @override
  GeoPlace? get homeCity => _homeCity;
  @override
  Future<void> setHomeCity(GeoPlace p) async {
    _homeCity = p;
    await _save();
  }

  @override
  String get braveKey => _braveKey;
  Future<void> setBraveKey(String k) async {
    _braveKey = k.trim();
    await _save();
  }

  @override
  String get aisKey => _aisKey;
  Future<void> setAisKey(String k) async {
    _aisKey = k.trim();
    await _save();
  }

  @override
  List<NewsFeed> get feeds => List.unmodifiable(_feeds);
  Future<void> setFeeds(List<NewsFeed> f) async {
    _feeds = f.isEmpty ? List.of(kDefaultFeeds) : List.of(f);
    await _save();
  }

  @override
  bool get canChat => AiService.instance.canChat;

  @override
  Future<String> ask(String system, String user) => AiService.instance.chatMessages([
        {'role': 'system', 'content': system},
        {'role': 'user', 'content': user},
      ]);

  @override
  AuthorityDecision check(ActionKind k) => CoreServices.instance.authority.check(k);

  @override
  Future<bool> confirmIdentity(ActionKind k, String what) => Stage7Service.instance.confirmIdentity(k, what);

  // ------------------------------------------------------------ gemiler (AIS)

  @override
  Future<List<ShipFix>> listenAis(GeoBox box, int seconds) async {
    final out = <ShipFix>[];
    WebSocket? ws;
    try {
      ws = await WebSocket.connect('wss://stream.aisstream.io/v0/stream').timeout(const Duration(seconds: 10));
      ws.add(jsonEncode({
        'APIKey': _aisKey,
        'BoundingBoxes': [box.aisBox],
        'FilterMessageTypes': ['PositionReport'],
      }));
      final done = Completer<void>();
      final sub = ws.listen((m) {
        final s = m is String ? m : utf8.decode(m as List<int>, allowMalformed: true);
        final f = parseAisMessage(s);
        if (f != null) out.add(f);
      }, onDone: () {
        if (!done.isCompleted) done.complete();
      }, onError: (_) {
        if (!done.isCompleted) done.complete();
      });
      await Future.any([done.future, Future.delayed(Duration(seconds: seconds))]);
      await sub.cancel();
    } catch (_) {
      // Bağlantı kurulamadıysa boş liste: rapor "bildirim gelmedi" der.
    } finally {
      try {
        await ws?.close();
      } catch (_) {}
    }
    return out;
  }

  // ------------------------------------------------------------ akıllı ev

  String _haBase() {
    var url = SettingsService.instance.homeAssistantUrl.trim();
    if (url.isEmpty) return '';
    if (!url.startsWith('http://') && !url.startsWith('https://')) url = 'http://$url';
    return url.replaceAll(RegExp(r'/+$'), '');
  }

  Map<String, String> _haHeaders() => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${SettingsService.instance.homeAssistantToken.trim()}',
      };

  @override
  bool get haConfigured => _haBase().isNotEmpty && SettingsService.instance.homeAssistantToken.trim().isNotEmpty;

  @override
  List<HaEntity> get haCache => List.unmodifiable(_haCache);

  @override
  Future<List<HaEntity>?> haStates() async {
    if (!haConfigured) return null;
    try {
      final r = await _http.get(Uri.parse('${_haBase()}/api/states'), headers: _haHeaders()).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) {
        lastHaError = r.statusCode == 401 ? 'Home Assistant anahtarı kabul edilmedi (401).' : 'Home Assistant cevap kodu ${r.statusCode}.';
        notifyListeners();
        return null;
      }
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is! List) return null;
      _haCache = parseHaStates(d);
      lastHaError = null;
      notifyListeners();
      return _haCache;
    } catch (e) {
      lastHaError = 'Home Assistant\'a ulaşılamadı.';
      notifyListeners();
      return null;
    }
  }

  @override
  Future<bool> haCall(HaCall c) async {
    if (!haConfigured) return false;
    try {
      final r = await _http
          .post(Uri.parse('${_haBase()}/api/services/${c.domain}/${c.service}'), headers: _haHeaders(), body: jsonEncode(c.data))
          .timeout(const Duration(seconds: 8));
      return r.statusCode == 200 || r.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------ bilgisayar

  @override
  PcPairing? get pc => _pc;

  Future<void> pair(PcPairing p) async {
    _pc = p;
    lastPcError = null;
    await _save();
    _applyContinuity();
  }

  @override
  Future<void> unpair() async {
    _pc = null;
    _continuity = false;
    _applyContinuity();
    for (final t in _jobs.values) {
      t.cancel();
    }
    _jobs.clear();
    await _save();
  }

  Future<String> _transport(Uri uri, String body, Duration timeout) async {
    final r = await _http.post(uri, headers: {'Content-Type': 'application/json'}, body: body).timeout(timeout);
    return utf8.decode(r.bodyBytes);
  }

  @override
  PcLinkClient? pcClient() => _pc == null ? null : PcLinkClient(_pc!, _transport);

  /// Ekrandan "Bağlantıyı dene".
  Future<String> ping() async {
    final c = pcClient();
    if (c == null) return 'Eşleşmiş bilgisayar yok.';
    try {
      final s = await c.call('status');
      lastPcSeen = DateTime.now();
      lastPcError = null;
      notifyListeners();
      return pcStatusText(_pc!.name, s);
    } catch (e) {
      lastPcError = '$e';
      notifyListeners();
      return '$e';
    }
  }

  Future<List<String>> pcCommandNames() async {
    final c = pcClient();
    if (c == null) return const [];
    try {
      final r = await c.call('commands');
      return [
        for (final k in (r['komutlar'] as List? ?? const [])) '$k',
        for (final k in (r['uygulamalar'] as List? ?? const [])) 'uygulama: $k',
      ];
    } catch (e) {
      lastPcError = '$e';
      notifyListeners();
      return const [];
    }
  }

  @override
  bool get continuity => _continuity;

  @override
  Future<void> setContinuity(bool on) async {
    _continuity = on && _pc != null;
    _applyContinuity();
    await _save();
    if (_continuity) unawaited(_pushSnapshot(force: true));
  }

  void _applyContinuity() {
    _inboxTimer?.cancel();
    _inboxTimer = null;
    if (_continuity && _pc != null) {
      // Pil koruması devredeyken bilgisayar kutusu 10 sn yerine 60 sn'de bir okunur.
      var tick = 0;
      _inboxTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        tick++;
        if (CoreServices.instance.lowPower && tick % 6 != 0) return;
        unawaited(pullInboxNow());
      });
    }
  }

  bool _pulling = false;

  @override
  Future<int> pullInboxNow() async {
    final c = pcClient();
    if (c == null || _pulling) return 0;
    _pulling = true;
    try {
      final r = await c.call('inbox_get', const {}, const Duration(seconds: 8));
      lastPcSeen = DateTime.now();
      final msgs = (r['messages'] as List? ?? const []).map((e) => '$e'.trim()).where((s) => s.isNotEmpty).toList();
      for (final m in msgs) {
        final h = onRemoteCommand;
        if (h != null) await h(m);
      }
      return msgs.length;
    } catch (e) {
      lastPcError = '$e';
      return 0;
    } finally {
      _pulling = false;
    }
  }

  void _onTurn(String user, String assistant) {
    _recentTurns.add({'sen': user, 'jarvis': assistant});
    if (_recentTurns.length > 20) _recentTurns.removeAt(0);
    if (_continuity) unawaited(_pushSnapshot());
  }

  Future<void> _pushSnapshot({bool force = false}) async {
    final c = pcClient();
    if (c == null) return;
    if (!force && DateTime.now().difference(_lastPush).inSeconds < 3) return;
    _lastPush = DateTime.now();
    final tasks = TodoService.instance.pendingItems.map((t) => t.title).toList();
    try {
      await c.call('handoff_put', {'snapshot': handoffSnapshot(turns: List.of(_recentTurns), openTasks: tasks, now: DateTime.now())},
          const Duration(seconds: 8));
    } catch (e) {
      lastPcError = '$e';
    }
  }

  static const _maxFile = 25 * 1024 * 1024;

  @override
  Future<String> sendFileToPc() async {
    final c = pcClient();
    if (c == null) return 'Eşleşmiş bilgisayar yok.';
    final f = await FilePicker.pickFile();
    if (f == null) return 'Dosya seçmedin, bir şey göndermedim.';
    final Uint8List bytes;
    try {
      bytes = await f.readAsBytes();
    } catch (_) {
      return 'Dosyayı okuyamadım.';
    }
    if (bytes.length > _maxFile) return '${f.name} 25 MB\'tan büyük; bu bağlantıyla göndermiyorum.';
    try {
      final r = await c.call('file_put', {'name': f.name, 'data': base64.encode(bytes)}, const Duration(seconds: 90));
      return '${f.name} ${_pc!.name} bilgisayarında ${r['saved'] ?? 'İndirilenler/JARVIS'} olarak kaydedildi.';
    } catch (e) {
      return '$e';
    }
  }

  @override
  void watchPcJob(String jobId, String name) {
    final c = pcClient();
    if (c == null) return;
    final started = DateTime.now();
    _jobs[jobId]?.cancel();
    _jobs[jobId] = Timer.periodic(const Duration(seconds: 5), (t) async {
      if (DateTime.now().difference(started).inMinutes >= 30) {
        t.cancel();
        _jobs.remove(jobId);
        onAnnounce?.call('$name 30 dakikadır sürüyor; takibi bıraktım. Sonucu bilgisayardan kontrol et.');
        return;
      }
      try {
        final r = await c.call('job', {'id': jobId}, const Duration(seconds: 8));
        if (r['done'] == true) {
          t.cancel();
          _jobs.remove(jobId);
          final code = r['code'];
          onAnnounce?.call(code == 0 ? '$name bitti, sorunsuz tamamlandı.' : '$name bitti ama hata koduyla çıktı ($code).');
        }
      } catch (_) {
        // geçici ağ hatası: sonraki turda yeniden dener
      }
    });
  }

  /// "Bütün görevleri durdur" (Madde 93): iş takipleri ve devamlılık durur.
  void stopAll() {
    for (final t in _jobs.values) {
      t.cancel();
    }
    _jobs.clear();
    _inboxTimer?.cancel();
    _inboxTimer = null;
    if (_continuity) {
      _continuity = false;
      unawaited(_save());
    }
  }
}
