import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import 'app.dart';
import 'core/app_info.dart';
import 'core/core_services.dart';
import 'overlay/overlay_app.dart';
import 'services/calendar_reminder_service.dart';
import 'services/hermes_evolution_service.dart';
import 'services/jarvis_service.dart';
import 'services/native_bridge_service.dart';
import 'services/screen_automation_service.dart';
import 'services/sentry_service.dart';
import 'services/settings_service.dart';
import 'services/task_executor.dart';
import 'services/telegram_service.dart';
import 'services/notes_knowledge_service.dart';
import 'services/stage4_service.dart';
import 'services/stage5_service.dart';
import 'services/stage6_service.dart';
import 'services/stage7_service.dart';
import 'services/todo_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Kararlılık: yakalanmayan hatalar uygulamayı kapatmaz, türü günlüğe yazılır.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    CoreServices.instance.recordError('arayuz', details.exception);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    CoreServices.instance.recordError('arka_plan', error);
    return true;
  };
  NativeBridgeService.instance.init();

  final settings = SettingsService.instance;
  await settings.init();

  final executor = TaskExecutor.instance;
  await executor.init();

  await HermesEvolutionService.instance.init();
  try {
    await CoreServices.instance.init();
  } catch (e) {
    debugPrint('[main] JARVIS CORE başlatılamadı: ${e.runtimeType}');
  }
  await CalendarReminderService.instance.init();
  await TodoService.instance.init();
  try {
    await NotesKnowledgeService.instance.init();
    await Stage4Service.instance.init(appVersion: kAppVersion);
  } catch (e) {
    debugPrint('[main] Aşama 4 başlatılamadı: ${e.runtimeType}');
  }
  try {
    await Stage5Service.instance.init();
  } catch (e) {
    debugPrint('[main] Aşama 5 başlatılamadı: ${e.runtimeType}');
  }
  try {
    await Stage6Service.instance.init();
  } catch (e) {
    debugPrint('[main] Aşama 6 başlatılamadı: ${e.runtimeType}');
  }
  try {
    await Stage7Service.instance.init();
  } catch (e) {
    debugPrint('[main] Aşama 7 başlatılamadı: ${e.runtimeType}');
  }

  if (settings.jarvisAlwaysOn) {
    JarvisService.instance.ensureAlwaysOnRunning();
  }

  _wireTelegram(executor, settings);
  _wireOverlayCommands(executor);

  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(['JARVIS (temel kod)'], _baseCodeLicense);
  });

  runApp(const PrivateAgentApp());
}

const String _baseCodeLicense = '''MIT License

Copyright (c) 2026 AbuZar Ansarii

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';

/// Telegram bot -> task executor wiring.
void _wireTelegram(TaskExecutor executor, SettingsService settings) {
  final telegram = TelegramService.instance;

  telegram.onCommand = (chatId, text) async {
    final lower = text.toLowerCase();
    if (lower == '/status' || lower == '/durum') {
      final running = executor.isBusy
          ? 'Çalışıyor: "${executor.currentGoal}" (adım ${executor.step})'
          : 'Boşta';
      final serviceOn =
          await ScreenAutomationService.instance.isServiceEnabled();
      await telegram.sendMessage(chatId,
          '📱 $running\nErişilebilirlik hizmeti: ${serviceOn ? 'AÇIK ✅' : 'KAPALI ❌'}');
      return;
    }
    if (lower == '/screenshot' || lower == '/ekran') {
      final shot =
          await ScreenAutomationService.instance.takeScreenshotBase64();
      if (shot == null) {
        await telegram.sendMessage(chatId, '⚠️ Ekran görüntüsü alınamadı.');
      } else {
        await telegram.sendScreenshot(chatId, shot);
      }
      return;
    }
    if (lower == '/cancel' ||
        lower == '/stop' ||
        lower == '/iptal' ||
        lower == '/dur') {
      if (executor.isBusy) {
        executor.cancel();
        await telegram.sendMessage(chatId, '⏹️ Mevcut görev iptal ediliyor…');
      } else {
        await telegram.sendMessage(chatId, 'Şu anda çalışan bir görev yok.');
      }
      return;
    }
    if (executor.isBusy) {
      await telegram.sendMessage(
          chatId, '⏳ Başka bir görevle meşgulüm. Durdurmak için /iptal gönder.');
      return;
    }
    await telegram.sendMessage(chatId, '🚀 Görev başlatılıyor: $text');
    unawaited(executor.executeTask(text, telegramChatId: chatId));
  };

  // Push the final result (plus screenshot) back to the originating chat.
  executor.onTaskFinished = (chatId, entry) async {
    await telegram.sendMessage(chatId, telegram.formatTaskResult(entry));
    final shot = await ScreenAutomationService.instance.takeScreenshotBase64();
    if (shot != null) {
      await telegram.sendScreenshot(chatId, shot,
          caption: 'Son ekran durumu');
    }
  };

  if (settings.telegramEnabled) {
    unawaited(telegram.start());
  }
}

/// Commands coming from the floating overlay bubble/panel.
void _wireOverlayCommands(TaskExecutor executor) {
  FlutterOverlayWindow.overlayListener.listen((event) async {
    if (event is! String) return;
    Map<String, dynamic> decoded;
    try {
      final d = jsonDecode(event);
      if (d is! Map) return;
      decoded = d.map((k, v) => MapEntry('$k', v));
    } catch (_) {
      return;
    }
    if (decoded['type'] != 'command') return;
    switch (decoded['command']) {
      case 'start':
        final goal = decoded['goal']?.toString().trim() ?? '';
        if (goal.isNotEmpty && !executor.isBusy) {
          unawaited(executor.executeTask(goal));
        }
        break;
      case 'pause':
        executor.pause();
        break;
      case 'resume':
        executor.resume();
        break;
      case 'cancel':
        executor.cancel();
        break;
      case 'summarize_screen':
        unawaited(JarvisService.instance.processCommand('summarize this screen article'));
        break;
      case 'jarvis_command':
        final goal = decoded['goal']?.toString().trim() ?? '';
        if (goal.isNotEmpty) {
          unawaited(JarvisService.instance.processCommand(goal));
        }
        break;
      case 'listen':
        unawaited(JarvisService.instance.startListeningFromScreen());
        break;
      case 'toggle_sentry':
        unawaited(SentryService.instance.toggleSentry());
        break;
    }
  });
}

/// Entry point for the floating overlay window (separate Flutter engine
/// running in its own isolate). Must stay a top-level function annotated
/// with vm:entry-point.
@pragma('vm:entry-point')
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OverlayApp());
}
