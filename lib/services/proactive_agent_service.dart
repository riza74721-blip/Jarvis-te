import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'ai_service.dart';
import 'calendar_reminder_service.dart';
import 'commute_traffic_service.dart';
import 'conversational_memory_service.dart';
import 'jarvis_service.dart';
import 'jarvis_tools_service.dart';
import 'screen_automation_service.dart';
import 'settings_service.dart';
import '../core/core_services.dart';
import 'todo_service.dart';

class ProactiveSuggestion {
  final String id;
  final String title;
  final String description;
  final String actionGoal;
  final String spokenPrompt;
  final String actionLabel;
  final DateTime timestamp;

  const ProactiveSuggestion({
    required this.id,
    required this.title,
    required this.description,
    required this.actionGoal,
    required this.spokenPrompt,
    this.actionLabel = 'Uygula',
    required this.timestamp,
  });
}

/// Advanced Jarvis-level intelligence:
/// - Proactive autonomous suggestions & scheduled voice prompts.
/// - Anticipates user needs based on temporal, calendar & battery context.
/// - Hands-free conversational confirmation daemon.
/// - Continuous preference learning.
/// - Multi-step agentic task planning.
/// - Vision: Screen & UI visual understanding.
class ProactiveAgentService extends ChangeNotifier {
  ProactiveAgentService._();
  static final ProactiveAgentService instance = ProactiveAgentService._();

  ProactiveSuggestion? _currentSuggestion;
  ProactiveSuggestion? get currentSuggestion => _currentSuggestion;

  Timer? _monitorTimer;
  DateTime? _lastProactiveSpokenTime;
  final Set<String> _spokenDeduplicationIds = {};

  bool get isMonitoring => _monitorTimer != null;

  /// Starts the autonomous periodic monitor daemon (runs every 45 seconds).
  void startProactiveMonitor({Duration interval = const Duration(seconds: 45)}) {
    _monitorTimer?.cancel();
    _monitorTimer = Timer.periodic(interval, (_) {
      // Aşama 7: pil koruması devredeyken kendiliğinden uyarı turu atlanır.
      if (CoreServices.instance.lowPower) return;
      unawaited(checkAndTriggerProactiveAlert());
    });
  }

  /// Stops the periodic monitor daemon.
  void stopProactiveMonitor() {
    _monitorTimer?.cancel();
    _monitorTimer = null;
  }

  /// Clears deduplication cache (useful for testing or day transitions).
  void clearDeduplicationHistory() {
    _spokenDeduplicationIds.clear();
    _lastProactiveSpokenTime = null;
  }

  /// Evaluates context to generate an intelligent proactive recommendation.
  /// Optional [nowOverride] allows deterministic unit testing across any hour of the day.
  Future<ProactiveSuggestion?> evaluateProactiveNeeds({DateTime? nowOverride}) async {
    final now = nowOverride ?? DateTime.now();

    // 1. Proactive Meeting Commute Departure Warning (High urgency)
    if (SettingsService.instance.proactiveCommuteEnabled) {
      try {
        final commute = await CommuteTrafficService.instance.checkUpcomingMeetingCommute();
        if (commute != null && commute.isUrgent) {
          final dedupId = 'commute_${commute.destination}';
          _currentSuggestion = ProactiveSuggestion(
            id: dedupId,
            title: 'Yola Çıkma Uyarısı: ${commute.destination}',
            description: commute.spokenSummary,
            actionGoal: 'Check traffic',
            spokenPrompt: commute.spokenSummary,
            actionLabel: 'Rotayı Gör',
            timestamp: now,
          );
          notifyListeners();
          return _currentSuggestion;
        }
      } catch (_) {}
    }

    // 2. Upcoming Meeting / Calendar Alert (15 - 30 minutes prior)
    if (SettingsService.instance.proactiveMeetingReminders) {
      try {
        final calendarItems = CalendarReminderService.instance.items;
        final upcomingMeetings = calendarItems.where((item) {
          if (item.isCompleted) return false;
          final diff = item.dateTime.difference(now).inMinutes;
          return diff >= 0 && diff <= 30;
        }).toList();

        if (upcomingMeetings.isNotEmpty) {
          final meeting = upcomingMeetings.first;
          final timeStr = DateFormat('HH:mm').format(meeting.dateTime);
          final hasLoc = meeting.location != null && meeting.location!.trim().isNotEmpty;
          final spoken = hasLoc
              ? "Böldüğüm için kusura bakmayın efendim. '${meeting.title}' etkinliğiniz saat $timeStr için ${meeting.location} adresinde planlanmış. Trafiği ve rotayı kontrol etmemi ister misiniz?"
              : "Böldüğüm için kusura bakmayın efendim. '${meeting.title}' etkinliğiniz saat $timeStr için planlanmış. Sizin için bir özet hazırlamamı ister misiniz?";

          final dedupId = 'meeting_${meeting.id}';
          _currentSuggestion = ProactiveSuggestion(
            id: dedupId,
            title: 'Yaklaşan Toplantı: ${meeting.title}',
            description: 'Saat $timeStr${hasLoc ? ' (${meeting.location})' : ''}, efendim.',
            actionGoal: hasLoc ? 'Check traffic' : 'Show calendar',
            spokenPrompt: spoken,
            actionLabel: 'İncele',
            timestamp: now,
          );
          notifyListeners();
          return _currentSuggestion;
        }
      } catch (_) {}
    }

    // 3. Critical Battery check (< 20%)
    if (SettingsService.instance.proactiveBatteryAlert) {
      try {
        final battery = await JarvisToolsService.instance.getBatteryStatus();
        final level = battery['level'] as int;
        final isCharging = battery['isCharging'] as bool;
        if (level > 0 && level <= 20 && !isCharging) {
          final dedupId = 'battery_${now.year}_${now.month}_${now.day}_${level <= 10 ? '10' : '20'}';
          _currentSuggestion = ProactiveSuggestion(
            id: dedupId,
            title: 'Pil Kritik Seviyede (%$level)',
            description: 'Pil azaldı, efendim. Pil Tasarrufunu açmamı ister misiniz?',
            actionGoal: 'Turn on battery saver',
            spokenPrompt: 'Efendim, pil yüzde $level seviyesine düştü. Pili korumak için Pil Tasarrufunu açayım mı?',
            actionLabel: 'Pil Tasarrufu',
            timestamp: now,
          );
          notifyListeners();
          return _currentSuggestion;
        }
      } catch (_) {}
    }

    // 4. Night Mode / Sleep Protocol check (Between 9 PM and 3 AM)
    if (SettingsService.instance.proactiveNightModePrompt) {
      if (now.hour >= 21 || now.hour < 3) {
        final dedupId = 'night_prompt_${now.year}_${now.month}_${now.day}';
        _currentSuggestion = ProactiveSuggestion(
          id: dedupId,
          title: 'Gece Modu Hazır',
          description: 'Saat geç oldu, efendim. Gece Protokolünü başlatıp ortamı uykuya hazırlayayım mı?',
          actionGoal: 'turn on night mode',
          spokenPrompt: 'Gece oldu, efendim. Gece modunu açayım mı?',
          actionLabel: 'Aç',
          timestamp: now,
        );
        notifyListeners();
        return _currentSuggestion;
      }
    }

    // 5. Study & Focus Protocol check (Afternoon focus block: 2 PM - 4:59 PM)
    if (SettingsService.instance.proactiveStudyPrompt) {
      if (now.hour >= 14 && now.hour <= 16) {
        final dedupId = 'study_prompt_${now.year}_${now.month}_${now.day}';
        _currentSuggestion = ProactiveSuggestion(
          id: dedupId,
          title: 'Çalışma Protokolü Zamanı',
          description: 'Öğleden sonra odaklanma zamanı. Dikkat dağıtıcıları susturup parlaklığı ayarlamaya hazırım, efendim.',
          actionGoal: 'study mode',
          spokenPrompt: 'Efendim, öğleden sonra çalışma ve odaklanma zamanı geldi. Çalışma Protokolünü başlatıp dikkat dağıtıcıları susturayım mı?',
          actionLabel: 'Başlat',
          timestamp: now,
        );
        notifyListeners();
        return _currentSuggestion;
      }
    }

    // 6. Pending high-priority / remaining tasks check (Evening review: 5 PM - 8:59 PM)
    if (SettingsService.instance.proactiveTaskReminderPrompt) {
      if (now.hour >= 17 && now.hour <= 20) {
        final pendingTodos = TodoService.instance.pendingItems;
        if (pendingTodos.isNotEmpty) {
          final top = pendingTodos.where((t) => t.priority == TodoPriority.high).firstOrNull ?? pendingTodos.first;
          final count = pendingTodos.length;
          final dedupId = 'todo_prompt_${now.year}_${now.month}_${now.day}';
          _currentSuggestion = ProactiveSuggestion(
            id: dedupId,
            title: 'Ajandada Bekleyen $count Görev',
            description: 'Hatırlatma: "${top.title}" ilginizi bekliyor, efendim.',
            actionGoal: 'Show my tasks',
            spokenPrompt: count == 1
                ? "Efendim, bugün ajandanızda bir görev kaldı: '${top.title}'. Yapılacaklar listenizi okuyayım mı?"
                : "Efendim, bugün ajandanızda $count görev kaldı, aralarında '${top.title}' de var. Yapılacaklar listenizi okuyayım mı?",
            actionLabel: 'Görevleri İncele',
            timestamp: now,
          );
          notifyListeners();
          return _currentSuggestion;
        }
      }
    }

    // 7. Morning Routine check (Between 7 AM and 9:59 AM)
    if (SettingsService.instance.proactiveMorningBriefingPrompt) {
      if (now.hour >= 7 && now.hour <= 9) {
        final dedupId = 'morning_prompt_${now.year}_${now.month}_${now.day}';
        _currentSuggestion = ProactiveSuggestion(
          id: dedupId,
          title: 'Sabah Özeti Hazır',
          description: 'Hava durumu, program ve günün öne çıkan haberleri hazır, efendim.',
          actionGoal: 'Good morning',
          spokenPrompt: 'Günaydın efendim. Bugünün hava durumu, programı ve haberleriyle sabah özetinizi ister misiniz?',
          actionLabel: 'Özet',
          timestamp: now,
        );
        notifyListeners();
        return _currentSuggestion;
      }
    }

    _currentSuggestion = null;
    notifyListeners();
    return null;
  }

  /// Evaluates triggers and autonomously vocalizes proactive prompts when appropriate.
  Future<void> checkAndTriggerProactiveAlert({bool forceSpeak = false}) async {
    final suggestion = await evaluateProactiveNeeds();
    if (suggestion == null) return;

    // Check master auto-speak preference
    if (!SettingsService.instance.jarvisAutoSpeakEnabled && !forceSpeak) {
      return;
    }

    // Deduplication check: avoid repeating the same prompt in the same cycle
    if (_spokenDeduplicationIds.contains(suggestion.id) && !forceSpeak) {
      return;
    }

    // Minimum cooldown check: at least 15 minutes between auto-spoken prompts
    if (!forceSpeak && _lastProactiveSpokenTime != null) {
      final elapsed = DateTime.now().difference(_lastProactiveSpokenTime!).inMinutes;
      if (elapsed < 15) {
        return;
      }
    }

    // Sessiz saatlerde kendiliğinden konuşma (Madde 107).
    if (!forceSpeak && CoreServices.instance.inQuietHours) {
      return;
    }

    // Jarvis state check: only speak if system is idle (never interrupt user speech or tasks)
    if (JarvisService.instance.phase != JarvisPhase.idle && !forceSpeak) {
      return;
    }

    _spokenDeduplicationIds.add(suggestion.id);
    _lastProactiveSpokenTime = DateTime.now();

    // Trigger proactive speech and hands-free conversational confirmation window
    await JarvisService.instance.proactivelySpeakAndAwaitConfirmation(suggestion);
  }

  /// Triggers a test proactive prompt for user verification from settings or testing.
  Future<void> testProactivePrompt(String type) async {
    final now = DateTime.now();
    ProactiveSuggestion suggestion;
    switch (type.toLowerCase()) {
      case 'night':
        suggestion = ProactiveSuggestion(
          id: 'test_night_${now.millisecondsSinceEpoch}',
          title: 'Gece Modu Önerisi (Test)',
          description: 'Saat geç oldu, efendim. Gece Protokolünü başlatıp uykuya hazırlayayım mı?',
          actionGoal: 'turn on night mode',
          spokenPrompt: 'Gece oldu, efendim. Gece modunu açayım mı?',
          actionLabel: 'Aç',
          timestamp: now,
        );
        break;
      case 'study':
        suggestion = ProactiveSuggestion(
          id: 'test_study_${now.millisecondsSinceEpoch}',
          title: 'Çalışma Protokolü Zamanı (Test)',
          description: 'Dikkat dağıtıcıları susturup parlaklığı ayarlamaya hazırım, efendim.',
          actionGoal: 'study mode',
          spokenPrompt: 'Efendim, öğleden sonra çalışma ve odaklanma zamanı geldi. Çalışma Protokolünü başlatıp dikkat dağıtıcıları susturayım mı?',
          actionLabel: 'Başlat',
          timestamp: now,
        );
        break;
      case 'meeting':
        suggestion = ProactiveSuggestion(
          id: 'test_meeting_${now.millisecondsSinceEpoch}',
          title: 'Yaklaşan Toplantı: Ürün Değerlendirmesi (Test)',
          description: 'Saat 10:30, B Toplantı Salonu.',
          actionGoal: 'show calendar',
          spokenPrompt: "Böldüğüm için kusura bakmayın efendim. Saat 10:30'da 'Ürün Değerlendirmesi' toplantınız var. Sizin için bir özet hazırlamamı ister misiniz?",
          actionLabel: 'İncele',
          timestamp: now,
        );
        break;
      case 'todo':
      case 'tasks':
        suggestion = ProactiveSuggestion(
          id: 'test_todo_${now.millisecondsSinceEpoch}',
          title: 'Ajandada Kalan 3 Görev (Test)',
          description: 'Bekleyen: "Müşteri teklifini tamamla" ve 2 görev daha.',
          actionGoal: 'show my tasks',
          spokenPrompt: "Efendim, bugün ajandanızda 3 görev kaldı, aralarında 'Müşteri teklifini tamamla' da var. Yapılacaklar listenizi okuyayım mı?",
          actionLabel: 'Görevleri Gör',
          timestamp: now,
        );
        break;
      case 'morning':
        suggestion = ProactiveSuggestion(
          id: 'test_morning_${now.millisecondsSinceEpoch}',
          title: 'Sabah Özeti (Test)',
          description: 'Hava durumu, program ve öne çıkan haberler hazır, efendim.',
          actionGoal: 'good morning',
          spokenPrompt: 'Günaydın efendim. Bugünün hava durumu, programı ve haberleriyle sabah özetinizi ister misiniz?',
          actionLabel: 'Özet',
          timestamp: now,
        );
        break;
      case 'battery':
      default:
        suggestion = ProactiveSuggestion(
          id: 'test_battery_${now.millisecondsSinceEpoch}',
          title: 'Pil Kritik Seviyede (%18) (Test)',
          description: 'Pil azaldı, efendim. Pil Tasarrufunu açmamı ister misiniz?',
          actionGoal: 'turn on battery saver',
          spokenPrompt: 'Efendim, pil yüzde 18 seviyesine düştü. Pili korumak için Pil Tasarrufunu açayım mı?',
          actionLabel: 'Pil Tasarrufu',
          timestamp: now,
        );
        break;
    }

    _currentSuggestion = suggestion;
    notifyListeners();
    await JarvisService.instance.proactivelySpeakAndAwaitConfirmation(suggestion);
  }

  void dismissSuggestion() {
    _currentSuggestion = null;
    if (JarvisService.instance.isAwaitingProactiveConfirmation) {
      JarvisService.instance.dismissProactiveConfirmation();
    }
    notifyListeners();
  }

  /// Multi-step agentic decomposition: breaks down complex goals into actionable sub-steps.
  Future<List<String>> planMultiStepGoal(String highLevelGoal) async {
    final prompt = '''
You are an autonomous Chief of Staff AI.
Break down this high-level user goal into 3 to 5 clear, sequential, actionable steps:
"$highLevelGoal"

LANGUAGE RULE: The steps are shown and read aloud to a Turkish user. Write every step in natural, fluent Turkish.

Output ONLY a JSON array of strings:
["Adım 1: ...", "Adım 2: ...", "Adım 3: ..."]
''';

    try {
      final raw = await AiService.instance.chat(message: prompt);
      final start = raw.indexOf('[');
      final end = raw.lastIndexOf(']');
      if (start != -1 && end != -1) {
        final decoded = jsonDecode(raw.substring(start, end + 1));
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      }
    } catch (_) {}

    return [
      '1. Şunun için gerekenleri araştır: $highLevelGoal',
      '2. Ayrıntılı bir plan ve yapılacaklar listesi çıkar',
      '3. Uygulama için takvim hatırlatıcıları kur',
    ];
  }

  /// Vision: Analyzes current screen UI hierarchy and captures screenshot to explain what is visible.
  Future<String> analyzeCurrentScreen({String? userQuestion}) async {
    final automation = ScreenAutomationService.instance;
    final isOnline = await automation.isServiceEnabled();
    if (!isOnline) {
      return 'Ekran otomasyonu için erişilebilirlik hizmeti şu an kapalı, efendim. Ekranınızı görebilmem için lütfen Ayarlar\'dan açın.';
    }

    final dump = await automation.dumpScreen();
    if (dump.isEmpty) {
      return 'Şu anki ekran boş görünüyor ya da erişilemiyor, efendim.';
    }

    final query = userQuestion?.trim().isNotEmpty == true
        ? userQuestion!
        : 'Şu anki ekranı ve görünen seçenekleri anlat.';

    final prompt = '''
You are Jarvis. You are inspecting the user's active Android smartphone screen.
Current screen UI hierarchy dump:
$dump

User Question: "$query"

LANGUAGE RULE: Answer ALWAYS in natural, fluent, spoken Turkish, even if the screen content is in English or another language.
Explain clearly and concisely in natural spoken Turkish (2 to 3 short sentences) what is on the screen and what the user can do next. Address the user as "efendim". No markdown.
''';

    try {
      final reply = await AiService.instance.chat(message: prompt);
      return reply.trim();
    } catch (_) {
      return 'Ekrandaki öğeleri görüyorum, efendim. Ekranda ne yapmamı istediğinizi söyleyin.';
    }
  }

  /// Continuous learning: learns user preferences from actions taken.
  Future<void> recordObservedPreference(String preferenceKey, String value) async {
    final fact = 'Kullanıcı tercihi: $preferenceKey = "$value"';
    await ConversationalMemoryService.instance.addFact(fact, category: 'preference');
  }
}
