import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app.dart';
import '../screens/security/code_black_screen.dart';
import 'edge_tts_service.dart';
import 'stage7_service.dart';

/// Gizlilik perdesi (eski adı "Code Black").
///
/// Ekrandakini siyah bir perdeyle gizler. Telefonu kilitlemez, donanım arızası
/// taklidi yapmaz. Kimlik koruması açıksa perde sesle kaldırılamaz: ekrandaki
/// düğmeye basılı tutup telefon kilidi ya da PIN ile doğrulamak gerekir.
class CodeBlackService extends ChangeNotifier {
  CodeBlackService._();
  static final CodeBlackService instance = CodeBlackService._();

  bool _isArmed = false;
  int _breachAttemptCount = 0;
  DateTime? _activatedAt;

  static const List<String> disarmPassphrases = [
    'override alpha',
    'stand down jarvis',
    'stand down',
    'jarvis override',
    'alpha protocol',
    'disarm',
    'cancel lockdown',
    'stop code black',
    'emergency override',
    // Turkish passphrases
    'alfa iptal',
    'alfa geçersiz',
    'geri çekil',
    'jarvis iptal',
    'cervis iptal',
    'kilitlemeyi iptal',
    'kilidi iptal',
    'kod siyahı durdur',
    'kod siyah durdur',
    'code black durdur',
    'code black kapat',
    'acil durum iptal',
    'devre dışı bırak',
    'kilidi aç',
  ];

  bool get isArmed => _isArmed;
  int get breachAttemptCount => _breachAttemptCount;
  DateTime? get activatedAt => _activatedAt;

  /// Arms Code Black deceptive lockdown and displays the panic interface.
  Future<void> arm() async {
    if (_isArmed) return;
    _isArmed = true;
    _breachAttemptCount = 0;
    _activatedAt = DateTime.now();
    notifyListeners();
    HapticFeedback.heavyImpact();

    final navState = PrivateAgentApp.navigatorKey.currentState;
    if (navState != null) {
      unawaited(navState.push(
        MaterialPageRoute(builder: (_) => const CodeBlackScreen()),
      ));
    }

    unawaited(EdgeTtsService.instance.speak(
      'Gizlilik perdesi açıldı. Telefonu kilitlemez, yalnızca ekranı gizler. Kaldırmak için düğmeye basılı tut.',
    ));
  }

  /// Disarms Code Black.
  Future<void> disarm() async {
    if (!_isArmed) return;
    _isArmed = false;
    _breachAttemptCount = 0;
    notifyListeners();
    HapticFeedback.mediumImpact();

    unawaited(EdgeTtsService.instance.speak(
      'Gizlilik perdesi kaldırıldı.',
    ));
  }

  /// Increments breach counter and emits alarming haptics when intruder touches screen.
  void recordIntruderTouch() {
    _breachAttemptCount++;
    notifyListeners();
    HapticFeedback.vibrate();
  }

  /// Sesle kaldırma yalnızca kimlik koruması kapalıyken çalışır: ses tek
  /// başına yetki sayılmaz.
  bool checkVoiceDisarm(String spokenText) {
    if (Stage7Service.instance.identity.enabled) return false;
    final lower = spokenText.toLowerCase();
    final trLower = _normTr(spokenText);
    for (final pass in disarmPassphrases) {
      if (lower.contains(pass) || trLower.contains(pass)) {
        disarm();
        return true;
      }
    }
    return false;
  }

  /// Turkish-safe lowercase (İ→i, I→ı, strips combining dot U+0307).
  static String _normTr(String s) => s
      .replaceAll('İ', 'i')
      .replaceAll('I', 'ı')
      .toLowerCase()
      .replaceAll('\u0307', '');
}
