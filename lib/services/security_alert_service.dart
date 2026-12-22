import 'package:flutter/foundation.dart';
import 'settings_service.dart';
import 'telegram_service.dart';

enum RiskLevel {
  low,
  medium,
  high,
}

class SecurityAssessment {
  final RiskLevel riskLevel;
  final String reason;
  final bool requiresConfirmation;

  const SecurityAssessment({
    required this.riskLevel,
    required this.reason,
    required this.requiresConfirmation,
  });
}

/// Security monitoring & risk assessment engine:
/// - Classifies actions by risk level before execution.
/// - Requires user confirmation before high-risk operations (sending messages, calls, purchases, data deletion).
/// - Monitors battery levels and dispatches emergency alerts via Telegram when enabled.
class SecurityAlertService extends ChangeNotifier {
  SecurityAlertService._();
  static final SecurityAlertService instance = SecurityAlertService._();

  /// Evaluates risk for an action before executing on the device.
  SecurityAssessment evaluateActionRisk(String actionGoal) {
    final lower = actionGoal.toLowerCase();
    // Turkish-safe variant for Turkish commands ("parayı gönder", "uygulamayı sil", "annemi ara").
    final tr = actionGoal
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('\u0307', '');
    final trHighRisk = tr.contains('para gönder') ||
        tr.contains('para yolla') ||
        tr.contains('para transfer') ||
        tr.contains('havale') ||
        RegExp(r'(^|[^a-zçğıöşü])eft([^a-zçğıöşü]|$)', unicode: true).hasMatch(tr) ||
        tr.contains('satın al') ||
        tr.contains('sipariş ver') ||
        tr.contains('ödeme yap') ||
        tr.contains('fabrika ayar') ||
        tr.contains('mesaj gönder') ||
        tr.contains('mesaj at') ||
        tr.contains('mesaj yolla') ||
        tr.contains('sms at') ||
        tr.contains('sms gönder') ||
        tr.contains('telefon et') ||
        tr.contains('kaldır') ||
        RegExp(r'(^|[\s\x27’])(sil|silin|siler|silme|ara|arayın|arar mısın)(\s|$|[.,!?])', unicode: true).hasMatch(tr);

    // High risk: sending messages, phone calls, purchases, deletions, money transfers
    if (trHighRisk ||
        lower.contains('send money') ||
        lower.contains('transfer') ||
        lower.contains('buy') ||
        lower.contains('purchase') ||
        lower.contains('delete') ||
        lower.contains('uninstall') ||
        lower.contains('factory reset') ||
        lower.contains('send message') ||
        lower.contains('send text') ||
        lower.contains('call ')) {
      return SecurityAssessment(
        riskLevel: RiskLevel.high,
        reason: 'Hassas işlem: veri değiştiriyor, mesaj gönderiyor ya da arama başlatıyor.',
        requiresConfirmation: true,
      );
    }

    // Medium risk: settings changes, launching third party apps
    if (lower.contains('settings') ||
        lower.contains('permission') ||
        lower.contains('bluetooth') ||
        lower.contains('wifi') ||
        tr.contains('ayar') ||
        tr.contains('izin') ||
        tr.contains('wi-fi') ||
        tr.contains('kablosuz')) {
      return const SecurityAssessment(
        riskLevel: RiskLevel.medium,
        reason: 'Cihaz ayarı değişikliği.',
        requiresConfirmation: false,
      );
    }

    // Low risk: reading information, weather, playback, searching
    return const SecurityAssessment(
      riskLevel: RiskLevel.low,
      reason: 'Standart, güvenli işlem.',
      requiresConfirmation: false,
    );
  }

  /// Sends a security alert message to the owner via Telegram if configured.
  Future<void> dispatchSecurityAlert(String alertMessage) async {
    final telegram = TelegramService.instance;
    final settings = SettingsService.instance;
    final ownerChatId = settings.telegramOwnerChatId;
    if (telegram.isRunning && ownerChatId.isNotEmpty) {
      try {
        await telegram.sendMessage(
          ownerChatId,
          '🚨 JARVIS GÜVENLİK UYARISI:\n$alertMessage',
        );
      } catch (_) {}
    }
  }
}
