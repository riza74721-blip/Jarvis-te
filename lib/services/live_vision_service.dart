import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Offset;
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../comm/native_comm.dart';
import '../core/stage3_router.dart';
import '../core/vision_session.dart';
import 'ai_service.dart';

/// Canlı kamera oturumu (Madde 38–48).
///
/// Kurallar:
/// * Kamera yalnızca kullanıcı açınca açılır; ekran açıkken çalışır, uygulama
///   arka plana geçince kapanır. Android'in kamera göstergesi hiç gizlenmez.
/// * Görüntü kaydedilmez. Yapay zekâya yalnızca soru sorulunca ya da izleme
///   modunda gerçek bir değişiklik olunca tek kare gider (bütçe sınırlı).
/// * Kutular ve güven yüzdeleri yalnızca cihaz içi ML Kit sonucudur.
class LiveVisionService extends ChangeNotifier implements VisionPort {
  LiveVisionService._();
  static final LiveVisionService instance = LiveVisionService._();

  CameraController? _controller;
  CameraController? get controller => _controller;
  List<CameraDescription> _cameras = const [];
  CameraDescription? _current;

  @override
  bool get isOpen => _controller?.value.isInitialized == true;
  bool _opening = false;
  bool get opening => _opening;

  bool get isFront => _current?.lensDirection == CameraLensDirection.front;
  String get lensLabel {
    final c = _current;
    if (c == null) return '';
    if (c.lensDirection == CameraLensDirection.front) return 'Ön kamera';
    if (c.lensDirection == CameraLensDirection.external) return 'Harici kamera';
    return switch (c.lensType) {
      CameraLensType.ultraWide => 'Geniş açı',
      CameraLensType.telephoto => 'Tele',
      _ => 'Arka kamera',
    };
  }

  double _zoom = 1, _minZoom = 1, _maxZoom = 1;
  double get zoom => _zoom;
  double get minZoom => _minZoom;
  double get maxZoom => _maxZoom;
  bool _torch = false;
  bool get torch => _torch;

  bool analysisEnabled = true;
  @override
  final FurnitureMode furniture = FurnitureMode();
  final FrameMemory memory = FrameMemory();
  final VisionBudget budget = VisionBudget();
  final MotionDetector _motion = MotionDetector();

  List<DetectedThing> _things = const [];
  List<DetectedThing> get things => _things;
  List<String> _codes = const [];
  List<String> get codes => _codes;
  String _lastText = '';
  String get lastText => _lastText;

  int? _trackId;
  int? get trackId => _trackId;
  String? _watchTarget;
  String? get watchTarget => _watchTarget;
  bool get watching => _watchTarget != null;
  double _lastChange = 0;
  double get lastChange => _lastChange;

  String _lastAnswer = '';
  String get lastAnswer => _lastAnswer;
  bool _thinking = false;
  bool get thinking => _thinking;
  String _status = '';
  String get status => _status;

  Duration? _interval = const Duration(milliseconds: 500);
  double? _temperature;
  double? get temperature => _temperature;
  bool get thermalPaused => _interval == null;

  /// İzleme modunda değişiklik olunca söylenecek cümle (JarvisService dinler).
  final StreamController<String> _alerts = StreamController<String>.broadcast();
  Stream<String> get alerts => _alerts.stream;

  ObjectDetector? _objects;
  BarcodeScanner? _barcodes;
  TextRecognizer? _text;
  bool _busy = false;
  DateTime _lastFrame = DateTime.fromMillisecondsSinceEpoch(0);
  int _frameNo = 0;
  Timer? _thermalTimer;
  bool _streaming = false;
  bool _wantText = false;
  Completer<String>? _textWaiter;

  // ── Oturum ────────────────────────────────────────────────────────────

  @override
  Future<String> open({bool front = false}) async {
    if (isOpen) {
      if (front != isFront) await switchTo(front ? CameraLensDirection.front : CameraLensDirection.back);
      return front ? 'Ön kamera açık. Seni görüyorum.' : 'Gözlerim zaten açık.';
    }
    _opening = true;
    notifyListeners();
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return 'Bu telefonda kullanabileceğim bir kamera bulamadım.';
      final want = front ? CameraLensDirection.front : CameraLensDirection.back;
      final pick = _cameras.firstWhere((c) => c.lensDirection == want, orElse: () => _cameras.first);
      await _start(pick);
      _objects ??= ObjectDetector(options: ObjectDetectorOptions(mode: DetectionMode.stream, classifyObjects: true, multipleObjects: true));
      _barcodes ??= BarcodeScanner();
      _text ??= TextRecognizer(script: TextRecognitionScript.latin);
      _thermalTimer ??= Timer.periodic(const Duration(seconds: 30), (_) => _checkThermal());
      unawaited(_checkThermal());
      _status = 'Kamera açık';
      return isFront ? 'Ön kamerayı açtım, seni görüyorum.' : 'Gözlerimi açtım. Ne görmemi istersin?';
    } on CameraException catch (e) {
      _status = 'Kamera açılamadı';
      if (e.code.contains('Permission') || e.code.contains('AccessDenied')) {
        return 'Kamera izni yok. Ayarlardan JARVIS\'e kamera izni verirsen açabilirim.';
      }
      return 'Kamera açılamadı: ${e.description ?? e.code}';
    } catch (e) {
      _status = 'Kamera açılamadı';
      return 'Kamera açılamadı: $e';
    } finally {
      _opening = false;
      notifyListeners();
    }
  }

  Future<void> _start(CameraDescription cam) async {
    await _stopController();
    final c = CameraController(cam, ResolutionPreset.medium,
        enableAudio: false, imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888);
    await c.initialize();
    _controller = c;
    _current = cam;
    _torch = false;
    _motion.reset();
    _things = const [];
    try {
      _minZoom = await c.getMinZoomLevel();
      _maxZoom = await c.getMaxZoomLevel();
    } catch (_) {
      _minZoom = 1;
      _maxZoom = 1;
    }
    _zoom = _minZoom;
    await _startStream();
    notifyListeners();
  }

  Future<void> _startStream() async {
    final c = _controller;
    if (c == null || _streaming || !analysisEnabled) return;
    try {
      await c.startImageStream(_onFrame);
      _streaming = true;
    } catch (e) {
      debugPrint('[LiveVision] stream başlamadı: $e');
    }
  }

  Future<void> _stopStream() async {
    final c = _controller;
    if (c == null || !_streaming) return;
    try {
      await c.stopImageStream();
    } catch (_) {}
    _streaming = false;
  }

  Future<void> _stopController() async {
    await _stopStream();
    final c = _controller;
    _controller = null;
    if (c != null) {
      try {
        await c.dispose();
      } catch (_) {}
    }
  }

  /// "Gözlerini kapat": kamera, analiz ve izleme tamamen durur.
  @override
  Future<String> close() async {
    final was = isOpen;
    _watchTarget = null;
    _trackId = null;
    _thermalTimer?.cancel();
    _thermalTimer = null;
    await _stopController();
    _things = const [];
    _codes = const [];
    _status = 'Kamera kapalı';
    notifyListeners();
    return was ? 'Gözlerimi kapattım. Kamera tamamen kapalı.' : 'Kamera zaten kapalı.';
  }

  /// Uygulama arka plana geçince çağrılır: arka planda kamera çalışmaz.
  Future<void> pauseForBackground() async {
    if (!isOpen) return;
    await close();
    _status = 'Uygulama arka plana geçtiği için kamerayı kapattım';
    notifyListeners();
  }

  // ── Kamera kontrolleri ───────────────────────────────────────────────

  Future<String> switchTo(CameraLensDirection dir) async {
    if (_cameras.isEmpty) _cameras = await availableCameras();
    final cam = _cameras.where((c) => c.lensDirection == dir).toList();
    if (cam.isEmpty) return dir == CameraLensDirection.front ? 'Ön kamera bulamadım.' : 'Arka kamera bulamadım.';
    await _start(cam.first);
    return dir == CameraLensDirection.front ? 'Ön kameraya geçtim.' : 'Arka kameraya geçtim.';
  }

  /// Geniş açı: telefon ayrı bir lens bildiriyorsa ona geçer; bildirmiyorsa
  /// en düşük yakınlaştırmaya iner ve bunu söyler.
  @override
  Future<String> switchWide() async {
    if (_cameras.isEmpty) _cameras = await availableCameras();
    final wide = _cameras.where((c) => c.lensType == CameraLensType.ultraWide).toList();
    if (wide.isNotEmpty) {
      await _start(wide.first);
      return 'Geniş açı kamerasına geçtim.';
    }
    if (!isOpen) return 'Önce kamerayı açmam gerek.';
    await setZoom(_minZoom);
    return _minZoom < 1
        ? 'Geniş açıya geçtim.'
        : 'Telefon ayrı bir geniş açı lensi bildirmiyor; en geniş görüntüye indim.';
  }

  @override
  Future<String> switchMacro() async {
    if (!isOpen) return 'Önce kamerayı açmam gerek.';
    return 'Telefon makro lensini uygulamalara ayrıca bildirmiyor. Arka kamerayla yaklaşıp odaklanabilirim; "şuraya odaklan" de.';
  }

  Future<void> setZoom(double z) async {
    final c = _controller;
    if (c == null) return;
    _zoom = z.clamp(_minZoom, _maxZoom).toDouble();
    try {
      await c.setZoomLevel(_zoom);
    } catch (_) {}
    notifyListeners();
  }

  @override
  Future<String> zoomBy(double factor) async {
    if (!isOpen) return 'Önce kamerayı açmam gerek.';
    if (_maxZoom <= _minZoom) return 'Bu kamera yakınlaştırmayı desteklemiyor.';
    await setZoom(_zoom * factor);
    return 'Yakınlaştırma ${_zoom.toStringAsFixed(1)}x.';
  }

  @override
  Future<String> setTorch(bool on) async {
    final c = _controller;
    if (c == null) return 'Önce kamerayı açmam gerek.';
    if (isFront) return 'Ön kamerada fener yok.';
    try {
      await c.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      _torch = on;
      notifyListeners();
      return on ? 'Feneri açtım.' : 'Feneri kapattım.';
    } catch (_) {
      return 'Bu kamerada feneri açamadım.';
    }
  }

  /// Odak: ekranda dokunulan nokta ya da (sesle) takip edilen / ortadaki nesne.
  Future<String> focusAt([Offset? point]) async {
    final c = _controller;
    if (c == null) return 'Önce kamerayı açmam gerek.';
    var p = point;
    if (p == null) {
      final t = _tracked() ?? centralThing(_things);
      p = t != null ? Offset(t.cx, t.cy) : const Offset(0.5, 0.5);
    }
    try {
      await c.setFocusPoint(p);
      await c.setExposurePoint(p);
      return 'Odaklandım.';
    } catch (_) {
      return 'Bu kamera elle odaklamayı desteklemiyor.';
    }
  }

  @override
  Future<String> switchFront() => switchTo(CameraLensDirection.front);

  @override
  Future<String> switchBack() => switchTo(CameraLensDirection.back);

  @override
  Future<String> focusCenter() => focusAt();

  // ── Takip ve izleme ──────────────────────────────────────────────────

  DetectedThing? _tracked() {
    if (_trackId == null) return null;
    for (final t in _things) {
      if (t.trackingId == _trackId) return t;
    }
    return null;
  }

  @override
  String track() {
    if (!isOpen) return 'Önce kamerayı açmam gerek.';
    final t = centralThing(_things);
    if (t == null || t.trackingId == null) return 'Ortada takip edebileceğim bir nesne seçemedim. Nesneyi ekranın ortasına getir.';
    _trackId = t.trackingId;
    notifyListeners();
    final what = t.label != null ? '${t.label} olarak gördüğüm nesneyi' : 'ortadaki nesneyi';
    return '$what takip ediyorum. Ekranda yeşil çerçeveyle işaretli.';
  }

  @override
  String startWatch(String? target) {
    if (!isOpen) return 'Önce kamerayı açmam gerek.';
    _watchTarget = (target == null || target.trim().isEmpty) ? 'görüntü' : target.trim();
    _motion.reset();
    notifyListeners();
    return 'Tamam, izliyorum. Görüntüde gerçek bir değişiklik olursa söylerim. Kamera açık kaldığı sürece izlerim.';
  }

  @override
  String stopWatch() {
    final was = _watchTarget != null || _trackId != null;
    _watchTarget = null;
    _trackId = null;
    notifyListeners();
    return was ? 'İzlemeyi bıraktım.' : 'Şu an bir şeyi izlemiyordum.';
  }

  // ── Kare işleme (cihaz içi) ──────────────────────────────────────────

  Future<void> _checkThermal() async {
    _temperature = await NativeComm.instance.batteryTemperature();
    final next = frameIntervalForTemperature(_temperature);
    if (next == null && _interval != null) {
      _status = 'Telefon ısındı (${_temperature?.toStringAsFixed(0)}°C); analizi duraklattım, görüntü açık.';
    } else if (next != null && _interval == null) {
      _status = 'Telefon soğudu; analiz devam ediyor.';
    }
    _interval = next;
    notifyListeners();
  }

  void _onFrame(CameraImage img) {
    final now = DateTime.now();
    final iv = _interval;
    if (_busy || iv == null || now.difference(_lastFrame) < iv) return;
    _lastFrame = now;
    _busy = true;
    unawaited(_process(img, now).whenComplete(() => _busy = false));
  }

  InputImage? _toInput(CameraImage img) {
    final cam = _current;
    if (cam == null || img.planes.isEmpty) return null;
    final rotation = InputImageRotationValue.fromRawValue(cam.sensorOrientation) ?? InputImageRotation.rotation0deg;
    final format = InputImageFormatValue.fromRawValue(img.format.raw as int);
    if (format == null) return null;
    final Uint8List bytes;
    if (img.planes.length == 1) {
      bytes = img.planes.first.bytes;
    } else {
      final b = BytesBuilder(copy: false);
      for (final p in img.planes) {
        b.add(p.bytes);
      }
      bytes = b.toBytes();
    }
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(img.width.toDouble(), img.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: img.planes.first.bytesPerRow,
      ),
    );
  }

  Future<void> _process(CameraImage img, DateTime now) async {
    // 1) Hareket: Y düzleminden kaba parlaklık ızgarası (ücretsiz, cihaz içi).
    final grid = MotionDetector.gridFromLuma(img.planes.first.bytes, img.width, img.height, img.planes.first.bytesPerRow);
    final m = _motion.feed(grid, now);
    _lastChange = m.changedRatio;

    final input = _toInput(img);
    if (input == null) return;
    final rot = _current?.sensorOrientation ?? 0;
    final w = (rot == 90 || rot == 270) ? img.height.toDouble() : img.width.toDouble();
    final h = (rot == 90 || rot == 270) ? img.width.toDouble() : img.height.toDouble();
    _frameNo++;

    // 2) Nesne kutuları (gerçek ML Kit sonucu; etiket ve güven ML Kit'ten).
    try {
      final objs = await _objects?.processImage(input) ?? const <DetectedObject>[];
      _things = objs.map((o) {
        final best = o.labels.isEmpty ? null : (o.labels.toList()..sort((a, b) => b.confidence.compareTo(a.confidence))).first;
        var l = o.boundingBox.left / w, r = o.boundingBox.right / w;
        if (isFront) {
          final t = l;
          l = 1 - r;
          r = 1 - t;
        }
        return DetectedThing(
          trackingId: o.trackingId,
          label: best == null ? null : (mlKitCategoriesTr[best.text] ?? best.text),
          confidence: best?.confidence,
          left: l.clamp(0, 1).toDouble(),
          top: (o.boundingBox.top / h).clamp(0, 1).toDouble(),
          right: r.clamp(0, 1).toDouble(),
          bottom: (o.boundingBox.bottom / h).clamp(0, 1).toDouble(),
        );
      }).toList();
    } catch (e) {
      debugPrint('[LiveVision] nesne: $e');
    }

    // 3) Barkod / QR: her üçüncü karede.
    if (_frameNo % 3 == 0) {
      try {
        final codes = await _barcodes?.processImage(input) ?? const <Barcode>[];
        final vals = codes.map((c) => c.rawValue ?? c.displayValue ?? '').where((v) => v.isNotEmpty).toSet().toList();
        if (vals.isNotEmpty) _codes = vals;
      } catch (e) {
        debugPrint('[LiveVision] barkod: $e');
      }
    }

    // 4) Yazı: yalnızca istenince (pil için).
    if (_wantText) {
      _wantText = false;
      try {
        final r = await _text?.processImage(input);
        _lastText = r?.text.trim() ?? '';
      } catch (e) {
        _lastText = '';
      }
      _textWaiter?.complete(_lastText);
      _textWaiter = null;
    }

    // 5) İzleme: gerçek değişiklikte (ve bütçe izin verirse) tek kare yorum.
    if (_watchTarget != null && m.alert) {
      unawaited(_onWatchAlert(m, now));
    }
    if (_trackId != null && _tracked() == null && _frameNo % 5 == 0 && _watchTarget != null) {
      _alerts.add('Takip ettiğim nesne görüntüden çıktı.');
      _trackId = null;
    }
    notifyListeners();
  }

  Future<void> _onWatchAlert(MotionResult m, DateTime now) async {
    final pct = (m.changedRatio * 100).round();
    if (budget.allowAuto(now, changedRatio: m.changedRatio)) {
      budget.record(now, auto: true);
      final ans = await _askFrame(
        'İzleme modundasın. Kullanıcı şunu izlemeni istedi: "$_watchTarget". Görüntünün yaklaşık %$pct kadarı değişti. '
        'Ne değiştiğini bir cümleyle söyle. Değişiklik ışık ya da titreme gibi önemsizse "önemli bir değişiklik yok" de.',
        auto: true,
      );
      if (ans != null && !trLowerSafe(ans).contains('önemli bir değişiklik yok')) _alerts.add(ans);
    } else {
      _alerts.add('Görüntüde değişiklik oldu (yaklaşık %$pct). Ne olduğunu sormamı istersen "neler görüyorsun" de.');
    }
  }

  static String trLowerSafe(String s) => s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

  // ── Soru-cevap ───────────────────────────────────────────────────────

  LocalFindings get findings => LocalFindings(objects: _things, codes: _codes, text: _lastText);

  /// Kullanıcının sorusu: tek kare + kısa hafıza + cihaz içi bulgular.
  @override
  Future<String> ask(String question) async {
    if (!isOpen) return 'Kamera kapalı. "Gözlerini aç" dersen bakarım.';
    final now = DateTime.now();
    if (!budget.allowUser(now)) {
      return 'Bugünkü görüntü sorma sınırına geldim (${budget.dailyCap}). Cihaz içinde gördüklerim: ${findings.promptLine().isEmpty ? 'net bir şey yok' : findings.promptLine()}';
    }
    budget.record(now);
    final ans = await _askFrame(question);
    return ans ?? 'Kareyi alamadım, bir daha dener misin?';
  }

  Future<String?> _askFrame(String question, {bool auto = false}) async {
    final c = _controller;
    if (c == null) return null;
    _thinking = true;
    notifyListeners();
    try {
      XFile shot;
      try {
        shot = await c.takePicture();
      } catch (_) {
        // Bazı telefonlar akış açıkken fotoğraf çekemez: akışı kısa durdur.
        await _stopStream();
        shot = await c.takePicture();
        await _startStream();
      }
      final bytes = await shot.readAsBytes();
      unawaited(File(shot.path).delete().catchError((_) => File(shot.path)));
      final now = DateTime.now();
      final prompt = buildVisionPrompt(
        question: question,
        now: now,
        memory: memory,
        furniture: furniture,
        findings: findings,
        watchContext: _watchTarget == null ? null : 'Kullanıcı şunu izlemeni istedi: $_watchTarget',
      );
      final ans = (await AiService.instance.completeMultimodal(prompt: prompt, base64Image: base64Encode(bytes))).trim();
      if (!auto) memory.add(VisualObservation(now, question, ans));
      _lastAnswer = ans;
      return ans;
    } catch (e) {
      debugPrint('[LiveVision] soru: $e');
      return 'Görüntüyü yorumlayamadım: ${e.toString().replaceAll('Exception:', '').trim()}';
    } finally {
      _thinking = false;
      notifyListeners();
    }
  }

  /// Cihaz içinde yazı okur (ücretsiz). Boşsa null.
  @override
  Future<String?> readTextLocal() async {
    if (!isOpen) return null;
    if (!_streaming) await _startStream();
    final w = Completer<String>();
    _textWaiter = w;
    _wantText = true;
    final t = await w.future.timeout(const Duration(seconds: 4), onTimeout: () => '');
    return t.isEmpty ? null : t;
  }

  @override
  String scanCodes() {
    if (!isOpen) return 'Önce kamerayı açmam gerek.';
    if (_codes.isEmpty) return 'Henüz bir barkod ya da QR kod okuyamadım. Kodu kameraya yaklaştırıp sabit tut.';
    return _codes.length == 1 ? 'Kodda şu yazıyor: ${_codes.first}' : 'Okuduğum kodlar: ${_codes.join(', ')}';
  }

  /// Analizi duraklat / sürdür (görüntü açık kalır).
  Future<void> setAnalysis(bool on) async {
    analysisEnabled = on;
    if (on) {
      await _startStream();
    } else {
      await _stopStream();
      _things = const [];
    }
    notifyListeners();
  }

  /// Gerçek sayılar: ekranda gösterilen durum satırı.
  String statsLine() {
    final parts = <String>[lensLabel];
    if (_maxZoom > _minZoom) parts.add('${_zoom.toStringAsFixed(1)}x');
    if (_temperature != null) parts.add('${_temperature!.toStringAsFixed(0)}°C');
    final iv = _interval;
    parts.add(iv == null ? 'analiz duraklatıldı (ısı)' : '${(1000 / iv.inMilliseconds).toStringAsFixed(1)} kare/sn analiz');
    parts.add('görsel soru: ${budget.usedToday}/${budget.dailyCap}');
    return parts.where((p) => p.isNotEmpty).join(' · ');
  }
}
