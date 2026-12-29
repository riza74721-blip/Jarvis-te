import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'edge_tts_service.dart';
import 'system_control_service.dart';

/// 🖐️ Iron Man Zero-Touch Air Gestures Service
///
/// Enables touch-free phone control using the device's optical proximity
/// and front sensory matrix. Allows mid-air hand waves, double-waves, and
/// palm hovers to control media playback, wake J.A.R.V.I.S., and trigger actions.
class AirGestureService extends ChangeNotifier {
  AirGestureService._();

  static final AirGestureService instance = AirGestureService._();
  static const MethodChannel _channel = MethodChannel('com.privateagent/accessibility');

  bool _isEnabled = false;
  String _lastGesture = 'none';
  DateTime? _lastGestureTime;
  int _gestureCount = 0;
  String _statusMessage = 'Hava hareketleri kapalı';
  bool _voiceFeedback = true;

  final ValueNotifier<String?> activeGestureBanner = ValueNotifier<String?>(null);
  Timer? _bannerTimer;

  bool get isEnabled => _isEnabled;
  String get lastGesture => _lastGesture;
  DateTime? get lastGestureTime => _lastGestureTime;
  int get gestureCount => _gestureCount;
  String get statusMessage => _statusMessage;
  bool get voiceFeedback => _voiceFeedback;

  set voiceFeedback(bool val) {
    _voiceFeedback = val;
    notifyListeners();
  }

  /// Handles native air gesture call dispatched by [NativeBridgeService].
  Future<void> handleNativeCall(MethodCall call) async {
    if (call.method == 'onAirGesture') {
      final args = call.arguments;
      if (args is Map) {
        final gesture = (args['gesture'] ?? 'wave').toString();
        final duration = (args['durationMs'] as num?)?.toInt() ?? 100;
        await processGesture(gesture, durationMs: duration);
      }
    }
  }

  /// Toggles Air Gestures active state.
  Future<bool> toggleAirGestures() async {
    if (_isEnabled) {
      return stop();
    } else {
      return start();
    }
  }

  /// Arms optical proximity sensor for mid-air gesture monitoring.
  Future<bool> start() async {
    try {
      final res = await _channel.invokeMethod<bool>('startAirGestures');
      _isEnabled = res == true;
      _statusMessage = _isEnabled
          ? 'Yakınlık sensörü aktif. Kontrol için elini salla ya da ekranın üstünde tut.'
          : 'Bu telefonda yakınlık sensörüne ulaşamadım; hava hareketleri çalışmaz.';
      notifyListeners();
      if (_voiceFeedback) {
        unawaited(EdgeTtsService.instance.speak(_isEnabled
            ? 'Dokunmasız hava hareketleri devrede. Sensör ekranın üstünü izliyor.'
            : 'Yakınlık sensörüne ulaşamadım, hava hareketleri çalışmaz.'));
      }
      return _isEnabled;
    } catch (_) {
      // 1.10.0: sensör yokken "yazılım modunda aktif" denmez.
      _isEnabled = false;
      _statusMessage = 'Yakınlık sensörü açılamadı; hava hareketleri kapalı.';
      notifyListeners();
      return false;
    }
  }

  /// Disarms air gesture sensors.
  Future<bool> stop() async {
    try {
      await _channel.invokeMethod<bool>('stopAirGestures');
    } catch (_) {}
    _isEnabled = false;
    _statusMessage = 'Hava hareketleri kapalı';
    notifyListeners();
    if (_voiceFeedback) {
      unawaited(EdgeTtsService.instance.speak(
        'Hava hareketi sensörleri kapatıldı efendim.',
      ));
    }
    return false;
  }

  /// Processes an incoming gesture (native sensor or user simulation).
  Future<String> processGesture(String gesture, {int durationMs = 150}) async {
    _lastGesture = gesture;
    _lastGestureTime = DateTime.now();
    _gestureCount++;
    HapticFeedback.heavyImpact();

    String resultAction = '';

    switch (gesture.toLowerCase()) {
      case 'wave':
      case 'swipe_left':
      case 'swipe':
        resultAction = 'Sonraki parça';
        await SystemControlService.instance.nextTrack();
        break;

      case 'swipe_right':
        resultAction = 'Önceki parça';
        await SystemControlService.instance.previousTrack();
        break;

      case 'palm_hover':
      case 'hover':
        resultAction = 'Oynat / Duraklat';
        await SystemControlService.instance.togglePlayPause();
        break;

      case 'double_wave':
      case 'double':
        resultAction = 'Ekran görüntüsü alındı';
        await SystemControlService.instance.takeScreenshot();
        break;

      default:
        resultAction = 'Yakınlık sinyali algılandı';
    }

    _statusMessage = 'Algılanan hareket ${_gestureLabel(gesture)}: $resultAction';
    activeGestureBanner.value = '🖐️ HAVA HAREKETİ: ${_gestureLabel(gesture)} ($resultAction)';
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(milliseconds: 2500), () {
      activeGestureBanner.value = null;
    });
    notifyListeners();
    return resultAction;
  }

  /// Turkish display label for a gesture id (display only; ids stay English).
  String _gestureLabel(String gesture) {
    switch (gesture.toLowerCase()) {
      case 'wave':
      case 'swipe':
        return 'el sallama';
      case 'swipe_left':
        return 'sola kaydırma';
      case 'swipe_right':
        return 'sağa kaydırma';
      case 'palm_hover':
      case 'hover':
        return 'avuç bekletme';
      case 'double_wave':
      case 'double':
        return 'çift sallama';
      default:
        return gesture.replaceAll('_', ' ');
    }
  }

  /// Allows interactive simulation from the Air Gestures HUD.
  Future<String> simulateGesture(String gesture) async {
    return processGesture(gesture);
  }
}

