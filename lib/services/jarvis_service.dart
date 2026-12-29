import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../models/task_history_entry.dart';
import '../widgets/airspace_radar_dialog.dart';
import '../widgets/brain_dump_dialog.dart';
import '../widgets/network_audit_dialog.dart';
import '../widgets/optical_solver_dialog.dart';
import '../widgets/polyglot_diplomat_dialog.dart';
import 'ai_service.dart';
import 'air_gesture_service.dart';
import 'airspace_radar_service.dart';
import 'app_launcher_service.dart';
import 'app_usage_service.dart';
import 'calendar_reminder_service.dart';
import 'charging_telemetry_service.dart';
import 'code_black_service.dart';
import 'commute_traffic_service.dart';
import 'conversational_memory_service.dart';
import 'email_triage_service.dart';
import 'finance_tracking_service.dart';
import 'floating_copilot_service.dart';
import 'form_filling_service.dart';
import 'hermes_evolution_service.dart';
import 'inbox_service.dart';
import 'jarvis_tools_service.dart';
import 'macro_recorder_service.dart';
import 'message_drafting_service.dart';
import 'multi_task_service.dart';
import 'network_audit_service.dart';
import 'notes_knowledge_service.dart';
import 'optical_solver_service.dart';
import 'personality_service.dart';
import 'phone_storage_service.dart';
import 'polyglot_diplomat_service.dart';
import 'proactive_agent_service.dart';
import 'routine_automation_service.dart';
import 'screen_automation_service.dart';
import 'stage4_service.dart';
import 'stage5_service.dart';
import '../core/stage5_router.dart';
import '../screens/stage5/business_screen.dart';
import '../screens/stage5/furniture_screen.dart';
import 'stage6_service.dart';
import '../core/stage6_router.dart';
import '../screens/stage6/devices_screen.dart';
import '../screens/stage6/pc_pair_screen.dart';
import 'stage7_service.dart';
import '../core/stage7_router.dart';
import '../screens/stage7/security_center_screen.dart';
import 'security_alert_service.dart';
import 'sentry_service.dart';
import 'settings_service.dart';
import 'skill_memory_service.dart';
import 'smart_home_service.dart';
import 'sound_radar_service.dart';
import 'sports_service.dart';
import 'system_control_service.dart';
import 'system_diagnostics_service.dart';
import 'task_executor.dart';
import 'todo_service.dart';
import 'vision_perception_service.dart';
import 'voice_service.dart';
import 'workflow_service.dart';
import '../comm/comm_service.dart';
import '../comm/turkish_text.dart';
import '../core/jarvis_core.dart';
import '../core/core_services.dart';
import '../core/speech_session.dart';
import '../core/voice_cue.dart';
import '../core/stage3_router.dart';
import '../core/screen_marking.dart';
import '../core/conversation_insight.dart';
import '../core/live_translator.dart';
import '../screens/vision/live_translator_screen.dart';
import 'live_translator_service.dart';
import '../comm/native_comm.dart';
import '../screens/vision/live_vision_screen.dart';
import 'live_vision_service.dart';
import 'camera_center_service.dart';
import '../screens/vision/camera_center_screen.dart';
import '../comm/live_awareness.dart' show LiveCommand;

/// Active operational phase of JARVIS.
enum JarvisPhase {
  idle, // Standby, listening for wake word or prompt
  listening, // Actively recording user speech
  thinking, // Processing intent / AI reasoning
  executing, // Device automation or workflow in progress
  speaking, // Vocalizing audio reply via TTS
}

/// Central controller for JARVIS Mode:
/// - Always-On hands-free voice assistant with Wake Words ("Hey Jarvis", "Hello Jarvis", "Jarvis")
/// - Ignores ambient room chatter in standby until wake word is recognized
/// - Active conversational continuation window for hands-free follow-up queries
/// - Hermes Self-Evolving Workflow Engine integration (Study, Night, Work, Cinema)
/// - Connects to [AiService.interpretJarvisCommand] for action vs chat vs system vs news
/// - Dispatches automation directly to [TaskExecutor]
/// - Emits high-frequency telemetry for the HUD animation painter
class JarvisService extends ChangeNotifier {
  JarvisService._() {
    _initListeners();
  }
  static final JarvisService instance = JarvisService._();

  final VoiceService _voice = VoiceService.instance;
  final AiService _ai = AiService.instance;
  final TaskExecutor _executor = TaskExecutor.instance;
  final SystemControlService _system = SystemControlService.instance;
  final ScreenAutomationService _automation = ScreenAutomationService.instance;

  JarvisPhase _phase = JarvisPhase.idle;
  JarvisPhase get phase => _phase;

  String _lastUserSpeech = '';
  String get lastUserSpeech => _lastUserSpeech;

  String _lastJarvisSpeech = 'Hizmetinizdeyim efendim. İstediğiniz an "Hey Jarvis" deyin.';
  String get lastJarvisSpeech => _lastJarvisSpeech;

  String _statusMessage = 'BEKLEMEDE // "HEY JARVIS" DE';
  String get statusMessage => _statusMessage;

  String? _currentTaskGoal;
  String? get currentTaskGoal => _currentTaskGoal;

  int _currentStep = 0;
  int get currentStep => _currentStep;

  double _soundLevel = 0.0;
  double get soundLevel => _soundLevel;

  bool _initialized = false;
  bool _isInJarvisMode = false;
  bool get isInJarvisMode => _isInJarvisMode;
  bool _isAwake = false;
  bool get isAwake => _isAwake;

  VoidCallback? onWakeWordTriggered;

  Timer? _awakeTimer;
  Timer? _speechSilenceTimer;
  Timer? _proactiveConfirmationTimer;
  Timer? _followUpSilenceTimer;

  /// Ses seviyesi ve hızından kaba üslup ipucu (ses kaydı tutulmaz).
  final VoiceCueMeter _cueMeter = VoiceCueMeter();

  /// Sohbet modu: uyandırma kelimesi olmadan uzun süre dinlemeye devam eder.
  bool _chatMode = false;
  bool get chatMode => _chatMode;
  Timer? _chatRestartTimer;
  bool _isInFollowUp = false;
  bool get isInFollowUp => _isInFollowUp;
  ProactiveSuggestion? _pendingProactiveSuggestion;
  final List<Map<String, String>> _dialogHistory = [];

  bool get isAlwaysOn => SettingsService.instance.jarvisAlwaysOn;
  bool get _shouldListenContinuously => isAlwaysOn || _isInJarvisMode;
  ProactiveSuggestion? get pendingProactiveSuggestion => _pendingProactiveSuggestion;
  bool get isAwaitingProactiveConfirmation => _pendingProactiveSuggestion != null;

  @override
  void notifyListeners() {
    super.notifyListeners();
    _broadcastOverlayState();
  }

  void _broadcastOverlayState() {
    try {
      FlutterOverlayWindow.shareData(jsonEncode({
        'type': 'jarvis_state',
        'phase': _phase.name,
        'status': _statusMessage,
        'lastSpeech': _lastJarvisSpeech,
      }));
    } catch (_) {}
  }

  void _initListeners() {
    if (_initialized) return;
    _initialized = true;

    // Ensure workflows and intelligence modules are initialized
    WorkflowService.instance.init();
    ConversationalMemoryService.instance.init();
    PersonalityService.instance.init();
    CalendarReminderService.instance.init();
    TodoService.instance.init();
    NotesKnowledgeService.instance.init();
    MacroRecorderService.instance.init();
    // JARVIS CORE iletişim + LIVE modülü (çökerse uygulama devam eder).
    CommService.instance.speakPrivately = (t) async {
      _lastJarvisSpeech = t;
      notifyListeners();
      await _voice.speak(t, track: false);
    };
    CommService.instance.stopSpeaking = () => _voice.stopSpeaking();
    unawaited(JarvisCore.instance.run('comm', () => CommService.instance.init()));
    // Tek komutla durdurma: her modül kendi durdurucusunu bağlar.
    final authority = CoreServices.instance.authority;
    authority.registerStopHandler(() => unawaited(_voice.stopSpeaking()));
    authority.registerStopHandler(() => _executor.cancel());
    authority.registerStopHandler(() {
      final comm = CommService.instance;
      if (!comm.ready) return;
      unawaited(comm.setAutoReplyMaster(false));
      unawaited(comm.runLive(LiveCommand.stopAll));
    });
    unawaited(ProactiveAgentService.instance.evaluateProactiveNeeds());
    if (!authority.halted) ProactiveAgentService.instance.startProactiveMonitor();
    authority.registerStopHandler(() => ProactiveAgentService.instance.stopProactiveMonitor());
    // Aşama 6: bilgisayar işi bittiğinde haber ver; bilgisayardan yazılan
    // mesajlar normal komut gibi işlenir (Seviye 3 yine telefonda onay ister).
    Stage6Service.instance.onAnnounce = (t) {
      if (CoreServices.instance.authority.halted) return;
      unawaited(_say(t));
    };
    Stage6Service.instance.onRemoteCommand = (t) => processCommand(t);
    CoreServices.instance.resumeHandlers.add(() => ProactiveAgentService.instance.startProactiveMonitor());
    // Aşama 3: "her şeyi durdur" canlı kamerayı ve izlemeyi de kapatır.
    authority.registerStopHandler(() => unawaited(LiveVisionService.instance.close()));
    authority.registerStopHandler(() => LiveTranslatorService.instance.stop());
    LiveVisionService.instance.alerts.listen((a) {
      if (CoreServices.instance.authority.halted) return;
      unawaited(_say(a));
    });

    _voice.soundLevel.addListener(() {
      _soundLevel = _voice.soundLevel.value;
      notifyListeners();
    });

    _voice.onSpeechStatus = (status) {
      if (status == 'endOfSpeech') {
        if (_isAwake && _lastUserSpeech.isNotEmpty) {
          _speechSilenceTimer?.cancel();
          _speechSilenceTimer = Timer(const Duration(milliseconds: 350), () {
            final trimmed = _lastUserSpeech.trim();
            if (trimmed.isNotEmpty) {
              unawaited(_handleSpeechResult(trimmed));
            }
          });
        }
      }
    };

    _voice.isSpeaking.addListener(() {
      if (_voice.isSpeaking.value) {
        _speechSilenceTimer?.cancel();
        if (_phase != JarvisPhase.executing) {
          _phase = JarvisPhase.speaking;
          notifyListeners();
        }
      } else {
        if (_phase == JarvisPhase.speaking) {
          _phase = _executor.isBusy ? JarvisPhase.executing : JarvisPhase.idle;
          notifyListeners();
        }
        // Continuous listening trigger: when speech output finishes, resume passive wake-word listening
        if (_shouldListenContinuously) {
          if (_isAwake) {
            _keepAwake();
          }
          startListening();
        }
      }
    });

    _voice.soundLevel.addListener(() {
      if (_voice.isListening) _cueMeter.addLevel(_voice.soundLevel.value);
    });

    _voice.listeningNotifier.addListener(() {
      if (!_voice.listeningNotifier.value) {
        // Sohbet modunda tanıyıcı sessizlikte kapanınca pencere içinde yeniden aç.
        if (_chatMode && _isInFollowUp && (_phase == JarvisPhase.listening || _phase == JarvisPhase.idle)) {
          _chatRestartTimer?.cancel();
          _chatRestartTimer = Timer(const Duration(milliseconds: 600), () {
            if (_chatMode && _isInFollowUp && !_voice.isListening && !_voice.isSpeaking.value) {
              unawaited(startListening(manual: true));
            }
          });
        }
        if (_phase == JarvisPhase.listening) {
          _phase = _executor.isBusy ? JarvisPhase.executing : JarvisPhase.idle;
          notifyListeners();
        }
      }
    });

    _executor.addListener(() {
      if (_phase == JarvisPhase.executing) {
        _currentStep = _executor.step;
        if (!_executor.isBusy) {
          _currentStep = 0;
          _currentTaskGoal = null;
          _phase =
              _voice.isSpeaking.value ? JarvisPhase.speaking : JarvisPhase.idle;
          notifyListeners();
          if (_shouldListenContinuously) {
            startListening();
          }
        }
      } else {
        notifyListeners();
      }
    });

    if (isAlwaysOn) {
      ensureAlwaysOnRunning();
    }
  }

  void _wakeUp() {
    _isAwake = true;
    _keepAwake();
  }

  void _keepAwake() {
    _awakeTimer?.cancel();
    final awakeSeconds = _chatMode ? 75 : (CoreServices.instance.followUpSeconds + 7).clamp(15, 130);
    _awakeTimer = Timer(Duration(seconds: awakeSeconds), () {
      if (_phase != JarvisPhase.executing) {
        _isAwake = false;
        _statusMessage = _shouldListenContinuously
            ? 'BEKLEMEDE // "HEY JARVIS" DE'
            : 'HAZIR // KONUŞMAK İÇİN DOKUN';
        notifyListeners();
      }
    });
  }

  void _standDown() {
    _speechSilenceTimer?.cancel();
    _proactiveConfirmationTimer?.cancel();
    _followUpSilenceTimer?.cancel();
    _isInFollowUp = false;
    _pendingProactiveSuggestion = null;
    _isAwake = false;
    _awakeTimer?.cancel();
    _lastUserSpeech = '';
    _statusMessage = _shouldListenContinuously
        ? 'BEKLEMEDE // "HEY JARVIS" DE'
        : 'HAZIR // KONUŞMAK İÇİN DOKUN';
    _phase = JarvisPhase.idle;
    notifyListeners();
  }

  /// Engages immediate hands-free follow-up continuous listening after speaking.
  /// Allows the user to ask follow-up questions or give consecutive commands
  /// without repeating the wake word.
  Future<void> _startFollowUpListening({int? seconds}) async {
    _followUpSilenceTimer?.cancel();
    _speechSilenceTimer?.cancel();

    _wakeUp();
    _isInFollowUp = true;
    _phase = JarvisPhase.listening;
    _statusMessage = 'DİNLİYOR // YENİ SORU YA DA KOMUT SÖYLE';
    notifyListeners();

    await startListening(manual: true);

    // Konuşma penceresi: Ayarlar > Konuşma ve bildirimler (varsayılan 8 sn),
    // sohbet modunda 60 sn.
    final window = seconds ?? (_chatMode ? 60 : CoreServices.instance.followUpSeconds);
    _followUpSilenceTimer = Timer(Duration(seconds: window), () {
      _onFollowUpTimeout();
    });
  }

  void _onFollowUpTimeout() {
    _followUpSilenceTimer?.cancel();
    _isInFollowUp = false;
    _standDown();
    if (!_shouldListenContinuously) {
      stopListening();
    }
  }

  /// Ensures the Google Assistant style continuous listener is running.
  void ensureAlwaysOnRunning() {
    if (!SettingsService.instance.jarvisAlwaysOn) return;
    startListening();
  }

  /// Stops Always-On supervision.
  void stopAlwaysOn() {
    _standDown();
    stopListening();
  }

  /// Extracts the wake word command from speech with robust normalization.
  /// Supports J.A.R.V.I.S., phonetic variants, and Google Assistant wake phrases.
  /// Handles punctuation (commas like "Hey, Jarvis"), accents, and alternate STT hypotheses.
  /// Returns:
  /// - '' (empty string) if only wake word / greeting was spoken (to wake up and start listening)
  /// - the extracted user command if wake word + command was spoken
  /// - null if no wake word was spoken
  static String? extractWakeCommand(String speech) {
    final raw = speech.trim();
    if (raw.isEmpty) return null;

    // 1. Normalize acronyms, punctuation, and multiple spaces
    // Turkish speech recognition often spells the wake word "cervis",
    // "carvis", "çarvis" or "jarvıs"; map those to "jarvis" first and drop a
    // Turkish suffix after it ("Jarvis'e", "Cervis'i").
    var normalized = raw
        .replaceAllMapped(
          RegExp(
            r"(^|[\s,.;:!?])(?:çarvis|çarvıs|çervis|çervıs|carvis|carvıs|cervis|cervıs|jarvıs|cerviz|carviz|jarviz|çarviz)(?=$|[\s,.;:!?'’])",
            caseSensitive: false,
          ),
          (m) => '${m[1]}jarvis',
        )
        .replaceAll(RegExp(r"\b(jarvis)['’][^\s,.;:!?]*", caseSensitive: false), 'jarvis')
        .replaceAll(
          RegExp(r'j\s*\.?\s*a\s*\.?\s*r\s*\.?\s*v\s*\.?\s*i\s*\.?\s*s\.?', caseSensitive: false),
          'jarvis',
        )
        .replaceAll(RegExp(r'[,;:!?]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (normalized.isEmpty) return null;

    // 2. Comprehensive Wake Phrase Pattern
    // Matches:
    // - (hey | hello | hi | ok | okay | yo | listen | wake up | dear) + [optional space] + (jarvis | javis | jervis | jarves | jarvice | travis | service | davis | davies | harvest | jarvi | google)
    // - standalone (jarvis | javis | jervis | jarves | jarvice | charvis | garvis | jarvi)
    // - (wake up jarvis | jarvis wake up | jarvis please)
    final wakePattern = RegExp(
      r'\b(?:(?:hey|hello|hi|okay|ok|yo|listen|wake\s+up|dear|merhaba|selam|alo)\s+(?:jarvis|javis|jervis|jarves|jarvice|charvis|garvis|gervis|travis|service|davis|davies|harvest|jarvi|google)|(?:jarvis|javis|jervis|jarves|jarvice|charvis|garvis|jarvi)\s+(?:wake\s+up|please|online|uyan|lütfen)|(?:jarvis|javis|jervis|jarves|jarvice|charvis|garvis|jarvi)|(?:hey|okay|ok|hello|hi)\s+google)\b',
      caseSensitive: false,
    );

    final match = wakePattern.firstMatch(normalized);
    if (match == null) return null;

    // Command after wake word: e.g. "Hey Jarvis, what time is it" -> "what time is it"
    final after = normalized
        .substring(match.end)
        .replaceAll(RegExp(r'^[,\s!?\-:;]+'), '')
        .trim();

    // Command before wake word: e.g. "What time is it, Jarvis" -> "What time is it"
    final before = normalized
        .substring(0, match.start)
        .replaceAll(RegExp(r'[,\s!?\-:;]+$'), '')
        .trim();

    if (after.isNotEmpty) {
      final cleanAfter = after.replaceFirst(
        RegExp(r'^(?:wake\s+up|please|online|uyan|lütfen)\s*', caseSensitive: false),
        '',
      ).trim();
      return cleanAfter.isNotEmpty ? cleanAfter : '';
    }

    if (before.isNotEmpty) {
      final lowerBefore = before.toLowerCase();
      // If "before" was just a greeting prefix (e.g. "Hey" from "Hey, Jarvis"), return empty string so it wakes up
      if (lowerBefore == 'hey' ||
          lowerBefore == 'hello' ||
          lowerBefore == 'hi' ||
          lowerBefore == 'ok' ||
          lowerBefore == 'okay' ||
          lowerBefore == 'yo' ||
          lowerBefore == 'wake up' ||
          lowerBefore == 'merhaba' ||
          lowerBefore == 'selam' ||
          lowerBefore == 'alo') {
        return '';
      }
      return before;
    }

    // Only wake word was spoken: e.g. "Hey Jarvis" or "Jarvis"
    return '';
  }

  String? _extractWakeCommand(String speech) => extractWakeCommand(speech);

  /// Displays a modal dialog safely using the global navigation key.
  void _showModalSafely(Widget dialog) {
    try {
      final nav = PrivateAgentApp.navigatorKey.currentState;
      if (nav != null && nav.context.mounted) {
        showDialog(
          context: nav.context,
          barrierColor: const Color(0xB3000000),
          builder: (_) => dialog,
        );
      }
    } catch (e) {
      debugPrint('[JarvisService] Modal launch error: $e');
    }
  }

  /// Called when user navigates into JARVIS mode.
  void onEnterJarvisMode() {
    _isInJarvisMode = true;
    _standDown();
    startListening();
    // Arm mid-air proximity sensor for zero-touch gestures while in JARVIS mode
    unawaited(AirGestureService.instance.start());
    _statusMessage = 'BEKLEMEDE // "HEY JARVIS" DE';
    notifyListeners();
  }

  /// Called when user leaves JARVIS mode to prevent background audio captures.
  void onExitJarvisMode() {
    _isInJarvisMode = false;
    unawaited(AirGestureService.instance.stop());
    // Always-On mode listens continuously across the app like Google Assistant
    if (!isAlwaysOn) {
      _standDown();
      if (_phase == JarvisPhase.listening) {
        stopListening();
      }
    }
  }

  /// Toggles Always-On Hands-Free continuous listening mode.
  Future<void> toggleAlwaysOn() async {
    final current = SettingsService.instance.jarvisAlwaysOn;
    final next = !current;
    await SettingsService.instance.setJarvisAlwaysOn(next);
    notifyListeners();

    if (next) {
      _wakeUp();
      ensureAlwaysOnRunning();
      const msg =
          'Sürekli dinleme aktif efendim. İstediğiniz an "Hey Jarvis" deyin.';
      _lastJarvisSpeech = msg;
      _statusMessage = 'BEKLEMEDE // "HEY JARVIS" DE';
      notifyListeners();
      await _voice.speak(msg);
    } else {
      stopAlwaysOn();
      const msg = 'Sürekli dinleme kapatıldı efendim, beklemedeyim.';
      _lastJarvisSpeech = msg;
      _statusMessage = 'HAZIR // KONUŞMAK İÇİN DOKUN';
      notifyListeners();
      await _voice.speak(msg);
    }
  }

  /// Session guard to ensure rich executive greeting is spoken once per session upon launch
  bool _hasGreetedThisSession = false;

  /// Initial vocal greeting when user enters JARVIS mode.
  /// Dynamically synthesizes date, time, calendar meetings (e.g. Jack), and pending to-dos.
  Future<void> speakGreeting({bool force = false}) async {
    if (!force && _hasGreetedThisSession) return;
    _hasGreetedThisSession = true;

    onEnterJarvisMode();
    _wakeUp();
    _phase = JarvisPhase.thinking;
    _statusMessage = 'YÖNETİCİ ÖZETİ HAZIRLANIYOR';
    notifyListeners();

    final greeting = await PersonalityService.instance.generateExecutiveGreeting();
    _lastJarvisSpeech = greeting;
    _phase = JarvisPhase.speaking;
    _statusMessage = 'YÖNETİCİ ÖZETİ // HAZIR';
    notifyListeners();
    await _voice.speak(greeting);
    _standDown();
  }

  /// Autonomously speaks a proactive question and opens a hands-free confirmation listening window.
  Future<void> proactivelySpeakAndAwaitConfirmation(ProactiveSuggestion suggestion) async {
    // If Jarvis is currently busy in execution, do not interrupt
    if (_phase == JarvisPhase.executing) return;

    _proactiveConfirmationTimer?.cancel();
    _pendingProactiveSuggestion = suggestion;
    _lastJarvisSpeech = suggestion.spokenPrompt;
    _statusMessage = 'PROAKTİF UYARI // ${_trUpper(suggestion.title)}';
    _phase = JarvisPhase.speaking;
    notifyListeners();

    await _voice.speak(suggestion.spokenPrompt);

    if (SettingsService.instance.proactiveVoiceConfirmationEnabled) {
      _wakeUp();
      _phase = JarvisPhase.listening;
      _statusMessage = 'YANIT BEKLENİYOR // "EVET" YA DA "HAYIR" DE';
      notifyListeners();

      await startListening(manual: true);

      // 8-second confirmation window before gracefully standing down
      _proactiveConfirmationTimer?.cancel();
      _proactiveConfirmationTimer = Timer(const Duration(seconds: 8), () {
        if (_pendingProactiveSuggestion != null) {
          debugPrint('[JarvisService] Proactive confirmation timed out with no response');
          _pendingProactiveSuggestion = null;
          _standDown();
        }
      });
    } else {
      _pendingProactiveSuggestion = null;
      if (_shouldListenContinuously) {
        _standDown();
      } else {
        _phase = JarvisPhase.idle;
        _statusMessage = 'HAZIR // KONUŞMAK İÇİN DOKUN';
        notifyListeners();
      }
    }
  }

  /// Cancels any active proactive confirmation window and returns to standby.
  void dismissProactiveConfirmation() {
    _proactiveConfirmationTimer?.cancel();
    _pendingProactiveSuggestion = null;
    if (_phase == JarvisPhase.listening) {
      _standDown();
    }
  }

  /// Checks if spoken response is an affirmative confirmation.
  static bool isAffirmativeResponse(String input) {
    final lower = _trFold(input.trim());
    final patterns = [
      r'\b(yes|yeah|yep|yup|sure|please|do\s+it|turn\s+it\s+on|turn\s+on|engage|activate|ok|okay|go\s+ahead|proceed|definitely|affirmative|sounds\s+good|why\s+not|let\x27s\s+do\s+it)\b',
      // Turkish (ASCII-folded): evet, tabii, olur, tamam, yap, aç, başlat...
      r'\b(evet|evt|tabii|tabi|tabiki|elbette|olur|tamam|tamamdir|peki|yap|yapalim|hadi|kesinlikle|aynen|ac|baslat|devam|devam et|onayliyorum|onayla|uygun)\b',
    ];
    for (final pattern in patterns) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(lower)) return true;
    }
    return false;
  }

  /// Checks if spoken response is a negative dismissal.
  static bool isNegativeResponse(String input) {
    final lower = _trFold(input.trim());
    final patterns = [
      r'\b(no|nope|nah|not\s+now|never\s+mind|nevermind|don\x27t|cancel|later|dismiss|leave\s+it|negative|stop|skip)\b',
      // Turkish (ASCII-folded): hayır, yok, istemiyorum, iptal, sonra, vazgeç...
      r'\b(hayir|yok|istemiyorum|istemem|iptal|sonra|daha sonra|vazgec|vazgectim|dur|gerek yok|bosver|bos ver|olmaz|yapma|gec|reddet)\b',
    ];
    for (final pattern in patterns) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(lower)) return true;
    }
    return false;
  }

  Stage3Router? _stage3Router;
  Stage3Router get _stage3 => _stage3Router ??= Stage3Router(
        vision: LiveVisionService.instance,
        places: CoreServices.instance.places,
        negotiation: CoreServices.instance.negotiation,
        headset: () => NativeComm.instance.headsetConnected(),
        cameras: CoreServices.instance.cameras,
        lookAtCamera: CameraCenterService.instance.look,
      );

  Future<void> _deliverStage3(String said, Stage3Reply r) async {
    if (r.openScreen) _openLiveVision();
    if (r.openCameras) _openNamed('camera_center', (_) => const CameraCenterScreen());
    _lastJarvisSpeech = r.display;
    _phase = JarvisPhase.speaking;
    _statusMessage = 'JARVIS GÖZ';
    notifyListeners();
    await _voice.speak(r.speak, track: false);
    unawaited(CoreServices.instance.onTurn(said, r.display));
    await _startFollowUpListening();
  }

  /// Ekranda işaretleme ve sohbet gözlemi. Komut değilse null.
  Future<String?> _handleMarkOrInsight(String text) async {
    final mark = parseMarkCommand(text);
    if (mark != null) {
      final scr = ScreenAutomationService.instance;
      if (mark.clear) {
        await scr.clearMark();
        return 'İşaretleri kaldırdım.';
      }
      if (!await scr.isServiceEnabled()) {
        return 'Ekranda işaretlemek için erişilebilirlik iznini açman gerekiyor.';
      }
      final r = await scr.markText(mark.target, shape: mark.shapeKey);
      return r == null
          ? 'Ekranda "${mark.target}" yazan bir öğe bulamadım, o yüzden işaretlemedim.'
          : 'İşaretledim. Birkaç saniye ekranda kalacak.';
    }
    final who = parseInsightTarget(trFold(text).replaceAll(RegExp("[’'`´]"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim());
    if (who == null) return null;
    final repo = CommService.instance.repo;
    if (!repo.loaded) await repo.load();
    final hits = repo.profiles.values.where((p) => trFold(p.displayName).contains(who)).toList();
    if (hits.isEmpty) {
      return 'Bu isimle içe aktarılmış bir sohbet bulamadım. Ayarlardan sohbet dosyasını içe aktarabilirsin.';
    }
    if (hits.length > 1) {
      final names = hits.take(4).map((p) => p.displayName).join(', ');
      return 'Bu isimde birden fazla kişi var: $names. Hangisi olduğunu tam adıyla söyler misin?';
    }
    final p = hits.first;
    final arch = await repo.loadArchive(p.key);
    final stats = analyzeConversation(arch, (s) => repo.ownerNames.contains(s));
    return statsSummary(p.displayName, stats);
  }

  void _openLiveVision() => _openNamed('live_vision', (_) => const LiveVisionScreen());


  Future<bool> _handleTranslator(String text) async {
    final tr = LiveTranslatorService.instance;
    final cmd = parseTranslatorCommand(text);
    if (cmd != null) {
      switch (cmd.kind) {
        case TranslatorCmdKind.start:
          final msg = tr.start(cmd.other);
          _chatMode = true;
          _openNamed('live_translator', (_) => const LiveTranslatorScreen());
          await _say(cmd.other == null ? '$msg Başka dil için "karşı taraf Almanca" diyebilirsin.' : msg);
          await _startFollowUpListening();
          return true;
        case TranslatorCmdKind.stop:
          _chatMode = false;
          await _say(tr.stop());
          _standDown();
          return true;
        case TranslatorCmdKind.swapTurn:
          if (!tr.active) return false;
          tr.setTurn(Speaker.other);
          await _startFollowUpListening();
          return true;
        case TranslatorCmdKind.setOther:
          if (!tr.active) return false;
          tr.setOther(cmd.other!);
          await _say('Karşı taraf ${cmd.other!.tr}.');
          await _startFollowUpListening();
          return true;
      }
    }
    if (!tr.active) return false;
    _phase = JarvisPhase.thinking;
    _statusMessage = 'TERCÜME';
    notifyListeners();
    final line = await tr.translate(text);
    if (line == null) {
      await _say('Bunu çeviremedim, tekrar eder misin?');
    } else {
      _lastJarvisSpeech = line.translated;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      if (line.speaker == Speaker.me) {
        await tr.speakForeign(line.translated, tr.state.other);
      } else {
        await _voice.speak(line.translated, track: false);
      }
    }
    await _startFollowUpListening();
    return true;
  }

  void _openNamed(String name, WidgetBuilder builder) {
    try {
      final nav = PrivateAgentApp.navigatorKey.currentState;
      if (nav == null || !nav.context.mounted) return;
      var already = false;
      nav.popUntil((route) {
        if (route.settings.name == name) already = true;
        return true;
      });
      if (!already) nav.push(MaterialPageRoute(settings: RouteSettings(name: name), builder: builder));
    } catch (e) {
      debugPrint('[JarvisService] ekran açılamadı: $e');
    }
  }

  Future<void> stopTranslatorFromScreen() async {
    _chatMode = false;
    await _say(LiveTranslatorService.instance.stop());
    _standDown();
  }

  /// Kamera ekranındaki düğmelerin cevabı.
  Future<void> speakFromScreen(String text) => _say(text);

  /// Kamera ekranındaki mikrofon düğmesi.
  Future<void> startListeningFromScreen() async {
    _wakeUp();
    await startListening(manual: true);
  }

  /// Toggles speech recognition manually via the UI.
  Future<void> toggleListening() async {
    if (_phase == JarvisPhase.listening) {
      await stopListening();
      if (_shouldListenContinuously) {
        _standDown();
        await startListening();
      }
    } else {
      _wakeUp();
      await startListening(manual: true);
    }
  }

  /// Begins recording voice input.
  Future<bool> startListening({bool manual = false}) async {
    await _voice.stopSpeaking();
    _cueMeter.reset();

    if (manual) {
      _wakeUp();
    }

    // Google Home / Google Assistant Architecture:
    // Only set phase to listening if awake or manual tap.
    // In passive standby background waiting for wake-word, stay in idle so UI is calm and does NOT flicker!
    if (_isAwake || !_shouldListenContinuously) {
      _phase = JarvisPhase.listening;
      _statusMessage = 'DİNLİYOR // MİKROFON AKTİF';
    } else {
      _phase = JarvisPhase.idle;
      _statusMessage = 'BEKLEMEDE // "HEY JARVIS" DE';
    }
    notifyListeners();

    final started = await _voice.startListening(
      continuous: _shouldListenContinuously,
      manual: manual,
      onResult: (words, isFinal, candidates) {
        _lastUserSpeech = words;
        debugPrint('[JarvisService] Heard: "$words" (candidates: $candidates, isFinal: $isFinal, isAwake: $_isAwake)');

        // Immediate wake detection on partial speech stream
        if (_shouldListenContinuously && !_isAwake) {
          String? wakeCmd = _extractWakeCommand(words);
          if (wakeCmd == null) {
            for (final cand in candidates) {
              final cCmd = _extractWakeCommand(cand);
              if (cCmd != null) {
                wakeCmd = cCmd;
                break;
              }
            }
          }
          if (wakeCmd != null) {
            _wakeUp();
            onWakeWordTriggered?.call();
            HapticFeedback.mediumImpact();

            // Set visual listening state immediately, but NEVER cut off the user!
            // Let the user finish speaking their full command until silence / isFinal.
            _phase = JarvisPhase.listening;
            _statusMessage = 'DİNLİYOR // MİKROFON AKTİF';
            notifyListeners();
          }
        } else if (_isAwake) {
          notifyListeners();
        }

        // Voice Activity / Silence Debounce Timer:
        // When awake or wake-word is present, whenever user stops speaking (silence for ~950ms),
        // automatically trigger command processing so the user never gets stuck waiting on Android's silence detector!
        final hasWake = _extractWakeCommand(words) != null ||
            candidates.any((c) => _extractWakeCommand(c) != null);
        if (_isAwake || hasWake) {
          _speechSilenceTimer?.cancel();
          _speechSilenceTimer = Timer(const Duration(milliseconds: 950), () {
            final trimmed = _lastUserSpeech.trim();
            if (trimmed.isNotEmpty) {
              debugPrint('[JarvisService] Silence debounce timer fired for: "$trimmed"');
              unawaited(_handleSpeechResult(trimmed, candidates));
            }
          });
        }

        if (isFinal) {
          _speechSilenceTimer?.cancel();
          final trimmed = words.trim();
          if (trimmed.isNotEmpty) {
            unawaited(_handleSpeechResult(trimmed, candidates));
          } else {
            _phase = _executor.isBusy ? JarvisPhase.executing : JarvisPhase.idle;
            _statusMessage = _shouldListenContinuously
                ? (_isAwake
                    ? 'DİNLİYOR // MİKROFON AKTİF'
                    : 'BEKLEMEDE // "HEY JARVIS" DE')
                : 'HAZIR // KONUŞMAK İÇİN DOKUN';
            notifyListeners();
          }
        }
      },
    );

    if (!started) {
      _phase = _executor.isBusy ? JarvisPhase.executing : JarvisPhase.idle;
      _statusMessage = 'MİKROFON KULLANILAMIYOR';
      notifyListeners();
    }
    return started;
  }

  /// Handles incoming speech results, applying wake-word filtering in continuous mode.
  Future<void> _handleSpeechResult(String speech, [List<String>? candidates]) async {
    _speechSilenceTimer?.cancel();

    // Guard against duplicate execution while already busy
    if (_phase == JarvisPhase.thinking ||
        _phase == JarvisPhase.executing ||
        _phase == JarvisPhase.speaking) {
      return;
    }

    final trimmed = speech.trim();
    if (trimmed.isEmpty) return;

    _followUpSilenceTimer?.cancel();
    _isInFollowUp = false;

    _lastUserSpeech = '';
    debugPrint('[JarvisService] _handleSpeechResult: "$trimmed" (candidates: $candidates, isAwake: $_isAwake)');

    // Proactive conversational confirmation check:
    // If Jarvis just asked a proactive question (e.g. "It's night time, sir. Should I turn on the night mode?"),
    // interpret the user's natural answer ("yes", "sure", "no", "later") immediately without requiring a wake word.
    if (_pendingProactiveSuggestion != null) {
      final suggestion = _pendingProactiveSuggestion!;
      _pendingProactiveSuggestion = null;
      _proactiveConfirmationTimer?.cancel();

      final answer = trimmed.toLowerCase();
      final isAffirmative = isAffirmativeResponse(answer);
      final isNegative = isNegativeResponse(answer);

      debugPrint('[JarvisService] Proactive response: "$answer" (yes: $isAffirmative, no: $isNegative)');

      if (isAffirmative) {
        _wakeUp();
        _phase = JarvisPhase.thinking;
        _statusMessage = 'ONAYLANDI // BAŞLATILIYOR: ${_trUpper(suggestion.title)}';
        notifyListeners();

        const ack = 'Hemen efendim. Şimdi uyguluyorum.';
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(ack);

        await processCommand(suggestion.actionGoal);
        return;
      } else if (isNegative) {
        _phase = JarvisPhase.speaking;
        _statusMessage = 'REDDEDİLDİ // BEKLEMEYE GEÇİLİYOR';
        const ack = 'Anlaşıldı efendim. Beklemedeyim.';
        _lastJarvisSpeech = ack;
        notifyListeners();
        await _voice.speak(ack);
        _standDown();
        return;
      }
    }

    // 1. If continuous listening is NOT active (user explicitly pressed talk button in Agent/Chat mode):
    if (!_shouldListenContinuously) {
      _wakeUp();
      await processCommand(trimmed);
      return;
    }

    // 2. Continuous listening is active (Jarvis HUD or Always-On): Check for wake word across speech and candidates
    var wakeCommand = _extractWakeCommand(trimmed);
    if (wakeCommand == null && candidates != null) {
      for (final cand in candidates) {
        final cCmd = _extractWakeCommand(cand);
        if (cCmd != null) {
          wakeCommand = cCmd;
          break;
        }
      }
    }

    if (wakeCommand != null) {
      _wakeUp();
      onWakeWordTriggered?.call();
      HapticFeedback.mediumImpact();

      if (wakeCommand.isEmpty) {
        // User said ONLY "Hey Jarvis" or "Jarvis" -> Stay in LISTENING state waiting for command
        _wakeUp();
        _phase = JarvisPhase.listening;
        _statusMessage = 'DİNLİYOR // MİKROFON AKTİF';
        notifyListeners();
        return;
      } else {
        // User said "Hey Jarvis [command]" e.g. "Hey Jarvis, what are today to new headlines"
        await processCommand(wakeCommand);
        return;
      }
    }

    // 3. User is already awake (from previous "Hey Jarvis" greeting or manual screen tap):
    // Execute direct follow-up commands!
    if (_isAwake) {
      await processCommand(trimmed);
      return;
    }

    // 4. In background standby mode, user spoke WITHOUT wake word:
    // (e.g. talking to a friend on the desk):
    // COMPLETELY IGNORE ambient chatter to never interrupt room conversation!
    debugPrint('[JarvisService] Ambient conversation ignored: "$trimmed"');
    _standDown();
  }

  /// Stops voice input.
  Future<void> stopListening() async {
    _followUpSilenceTimer?.cancel();
    _isInFollowUp = false;
    _speechSilenceTimer?.cancel();
    await _voice.stopListening();
    if (_phase == JarvisPhase.listening) {
      _phase = _executor.isBusy ? JarvisPhase.executing : JarvisPhase.idle;
      _statusMessage = _shouldListenContinuously
          ? 'BEKLEMEDE // "HEY JARVIS" DE'
          : 'HAZIR // KONUŞMAK İÇİN DOKUN';
      notifyListeners();
    }
  }

  /// Aborts any running task immediately.
  Future<void> abortTask() async {
    _standDown();
    if (_executor.isBusy) {
      _executor.cancel();
      _phase = JarvisPhase.speaking;
      _statusMessage = 'PROTOKOL İPTAL // BEKLEMEYE GEÇİLİYOR';
      const speech = 'Görevi hemen iptal ediyorum efendim.';
      _lastJarvisSpeech = speech;
      notifyListeners();
      await _voice.speak(speech);
    } else {
      await _voice.stopSpeaking();
      _phase = JarvisPhase.idle;
      _statusMessage = _shouldListenContinuously
          ? 'BEKLEMEDE // "HEY JARVIS" DE'
          : 'HAZIR // KONUŞMAK İÇİN DOKUN';
      notifyListeners();
    }
  }

  /// "Dur, sus, geç, kısalt, devam et, baştan anlat, orayı tekrar söyle,
  /// konuyu değiştir, bir dakika, beni dinle" ve sohbet modu komutları.
  /// İşlediyse true döner.
  Future<bool> _handleConversationControl(String text) async {
    final f = _trFold(text).replaceAll(RegExp(r'[.!?,;:]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (RegExp(r'^(jarvis )?(sohbet|konusma) modu(nu)? (ac|baslat)$|^(jarvis )?sohbet edelim$|^(jarvis )?biraz konusalim$')
        .hasMatch(f)) {
      _chatMode = true;
      await _say('Sohbet modu açık. Uyandırma kelimesi demeden konuşabilirsin; bitince "sohbet modunu kapat" de.');
      await _startFollowUpListening();
      return true;
    }
    if (RegExp(r'^(jarvis )?(sohbet|konusma) modu(nu)? (kapat|bitir|durdur)$').hasMatch(f)) {
      _chatMode = false;
      _chatRestartTimer?.cancel();
      await _say('Sohbet modu kapandı.');
      _standDown();
      return true;
    }

    final kind = parseInterruption(text);
    if (kind == null) return false;
    final session = _voice.session;

    switch (kind) {
      case InterruptKind.stop:
        // Çalışan bir ekran görevi varsa "dur" görevi iptal eder (eski davranış).
        if (_executor.isBusy) return false;
        await _voice.stopSpeaking();
        await _startFollowUpListening();
        return true;
      case InterruptKind.silence:
        await _voice.stopSpeaking();
        _chatMode = false;
        _standDown();
        if (!_shouldListenContinuously) await _voice.stopListening();
        return true;
      case InterruptKind.resume:
      case InterruptKind.skip:
      case InterruptKind.restart:
      case InterruptKind.shorten:
        // Konuşulacak bir şey yoksa normal sohbet gibi işlensin.
        if (session.isEmpty) return false;
      default:
        break;
    }

    final plan = planInterruption(kind, session);
    if (plan.clearSession) {
      session.clear();
      if (CoreServices.instance.ready) CoreServices.instance.memory.clearInstant();
    }
    if (plan.ack != null) await _say(plan.ack!);
    if (plan.toShorten != null) {
      final short = await _shorten(plan.toShorten!);
      _lastJarvisSpeech = short;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(short);
    } else if (plan.speak.isNotEmpty) {
      _lastJarvisSpeech = plan.speak.join(' ');
      _phase = JarvisPhase.speaking;
      _statusMessage = 'KONUŞUYOR';
      notifyListeners();
      await _voice.speakSessionParts(plan.speak, plan.startIndex);
    }
    if (plan.standDown) {
      _standDown();
    } else {
      await _startFollowUpListening(seconds: plan.listenSeconds);
    }
    return true;
  }

  /// Kısa onay: "devam et / tekrar söyle" için son konuşma olarak kaydedilmez.
  Future<void> _say(String text) async {
    _lastJarvisSpeech = text;
    _phase = JarvisPhase.speaking;
    notifyListeners();
    await _voice.speak(text, track: false);
  }

  Future<String> _shorten(String text) async {
    try {
      final r = await _ai.chatMessages([
        {
          'role': 'system',
          'content': 'Aşağıdaki metni Türkçe, en fazla iki kısa cümleyle özetle. Yeni bilgi ekleme, yalnızca özeti yaz.',
        },
        {'role': 'user', 'content': text},
      ]).timeout(const Duration(seconds: 20));
      final t = r.trim();
      if (t.isNotEmpty && t.length < text.length) return t;
    } catch (_) {}
    return fallbackShorten(text);
  }

  /// Processes a voice command through JARVIS intelligence.
  Future<void> processCommand(String command) async {
    _wakeUp();

    final trimmed = command.trim();
    if (trimmed.isEmpty) return;

    _lastUserSpeech = trimmed;
    Stage4Service.instance.recordCommand(trimmed);
    _phase = JarvisPhase.thinking;
    _statusMessage = 'İŞLENİYOR // KOMUT ANALİZ EDİLİYOR';
    notifyListeners();

    // Ses ipucu: yalnızca bu komutun ses seviyesi ve hızı (yazılı komutta nötr).
    CoreServices.instance.lastVoiceCue = _cueMeter.finish(trimmed.split(RegExp(r'\s+')).length);
    _cueMeter.reset();

    // 0a. Doğal konuşma kesintisi ve sohbet modu (Madde 104).
    if (await _handleConversationControl(trimmed)) return;

    // 0a2. Canlı iki yönlü tercüman (Madde 83, 96).
    if (await _handleTranslator(trimmed)) return;

    // Turkish-aware lowercase, folded to ASCII (ç→c, ı→i, ş→s, ğ→g, ö→o, ü→u)
    // so Turkish commands match whatever casing/diacritics the recognizer
    // returns. English matching is unaffected. Turkish keywords below are
    // therefore written without Turkish letters (e.g. 'feneri ac' = "feneri aç").
    final lower = _trFold(trimmed);
    final lowerBare = lower.replaceAll(RegExp(r'[.!?,;:]+$'), '').trim();

    // 0b. JARVIS CORE komutları: tüm görevleri durdur, görev durumu, hafıza.
    final coreReply = await JarvisCore.instance.run('core', () => CoreServices.instance.handleCommand(trimmed),
        timeout: const Duration(seconds: 30));
    if (coreReply != null && coreReply.trim().isNotEmpty) {
      _lastJarvisSpeech = coreReply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'JARVIS CORE';
      notifyListeners();
      await _voice.speak(coreReply);
      unawaited(CoreServices.instance.onTurn(trimmed, coreReply));
      await _startFollowUpListening();
      return;
    }

    // 0b2. Ekranda işaretleme (95) ve içe aktarılmış sohbet gözlemi (76).
    final markOrInsight = await _handleMarkOrInsight(trimmed);
    if (markOrInsight != null) {
      await _say(markOrInsight);
      unawaited(CoreServices.instance.onTurn(trimmed, markOrInsight));
      await _startFollowUpListening();
      return;
    }

    // 0c. Aşama 3: canlı kamera, mobilyacı ölçüleri, eşyaların yeri, pazarlık.
    if (CoreServices.instance.ready) {
      final r3 = await JarvisCore.instance.run('stage3', () => _stage3.handle(trimmed), timeout: const Duration(seconds: 60));
      if (r3 != null) {
        await _deliverStage3(trimmed, r3);
        return;
      }
    }

    // 0d. Aşama 4: uzman ekibi, fikirler, senaryo, zaman çizelgesi, kişisel
    // arama, karar denetimi, öngörü, gece bakımı, gündem.
    if (CoreServices.instance.ready) {
      final r4 = await JarvisCore.instance
          .run('stage4', () => Stage4Service.instance.router.handle(trimmed), timeout: const Duration(seconds: 120));
      if (r4 != null) {
        await _say(r4.speak);
        unawaited(CoreServices.instance.onTurn(trimmed, r4.speak));
        await _startFollowUpListening();
        return;
      }
    }

    // 0e. Aşama 5: mobilya tasarımı, iş defteri, FORGE, ilgili ekranlar.
    if (CoreServices.instance.ready) {
      final r5 = await JarvisCore.instance
          .run('stage5', () => Stage5Service.instance.handle(trimmed), timeout: const Duration(seconds: 120));
      if (r5 != null) {
        switch (r5.screen) {
          case Stage5Screen.furniture:
            _openNamed('furniture', (_) => const FurnitureScreen());
          case Stage5Screen.business:
            _openNamed('business', (_) => const BusinessScreen());
          case Stage5Screen.text:
            if (r5.detail != null) {
              _openNamed('stage5_text_${DateTime.now().millisecondsSinceEpoch}',
                  (_) => Stage5TextScreen(title: r5.title ?? 'JARVIS', text: r5.detail!));
            }
          case Stage5Screen.none:
            break;
        }
        await _say(r5.speak);
        unawaited(CoreServices.instance.onTurn(trimmed, r5.speak));
        await _startFollowUpListening();
        return;
      }
    }

    // 0f. Aşama 6: ATLAS (deprem, hava, döviz, haber, uzay, gemi, araştırma),
    // akıllı ev (Home Assistant), bilgisayar bağlantısı ve devamlılık.
    if (CoreServices.instance.ready) {
      final r6 = await JarvisCore.instance
          .run('stage6', () => Stage6Service.instance.handle(trimmed), timeout: const Duration(seconds: 90));
      if (r6 != null) {
        switch (r6.screen) {
          case Stage6Screen.devices:
            _openNamed('devices', (_) => const DevicesScreen());
          case Stage6Screen.pair:
            _openNamed('pc_pair', (_) => const PcPairScreen());
          case Stage6Screen.text:
            if (r6.detail != null) {
              _openNamed('stage6_text_${DateTime.now().millisecondsSinceEpoch}',
                  (_) => Stage5TextScreen(title: r6.title ?? 'JARVIS', text: r6.detail!));
            }
          case Stage6Screen.none:
            break;
        }
        await _say(r6.speak);
        unawaited(CoreServices.instance.onTurn(trimmed, r6.speak));
        await _startFollowUpListening();
        return;
      }
    }

    // 0g. Aşama 7: SENTINEL (bağlantı/mesaj güvenliği, cihaz riskleri), kimlik
    // koruması, internetsiz hesap ve yetenekler, pil koruması.
    if (CoreServices.instance.ready) {
      final r7 = await JarvisCore.instance
          .run('stage7', () => Stage7Service.instance.handle(trimmed), timeout: const Duration(seconds: 20));
      if (r7 != null) {
        switch (r7.screen) {
          case Stage7Screen.security:
          case Stage7Screen.identity:
            _openNamed('security_center', (_) => const SecurityCenterScreen());
          case Stage7Screen.none:
            break;
        }
        await _say(r7.speak);
        unawaited(CoreServices.instance.onTurn(trimmed, r7.speak));
        await _startFollowUpListening();
        return;
      }
    }

    // 1. Fast cancel / abort check
    if (lower == 'stop' ||
        lower == 'cancel' ||
        lower == 'abort' ||
        lower.contains('stop task') ||
        lower.contains('cancel task') ||
        const ['dur', 'durdur', 'iptal', 'iptal et', 'vazgec', 'gorevi durdur', 'gorevi iptal et']
            .contains(lowerBare) ||
        lower.contains('gorevi durdur') ||
        lower.contains('gorevi iptal')) {
      await abortTask();
      return;
    }

    // 1b. JARVIS CORE iletişim / LIVE / çağrı yeteneği. WhatsApp komutları,
    // onay bekleyen gönderimler, "Sus biraz", "Şu an ne görüyorsun?" burada.
    final commReply = await JarvisCore.instance.run(
        'comm', () => CommService.instance.handle(trimmed),
        timeout: const Duration(seconds: 90));
    if (commReply != null && commReply.trim().isNotEmpty) {
      _lastJarvisSpeech = commReply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'İLETİŞİM';
      notifyListeners();
      await _voice.speak(commReply);
      if (commReply.trim() == 'Pekâlâ.') {
        _standDown();
      } else {
        await _startFollowUpListening();
      }
      return;
    }

    // 1c. Kamera açıkken görüntüye işaret eden soru (Madde 41).
    if (LiveVisionService.instance.isOpen && CoreServices.instance.ready) {
      final rv = await JarvisCore.instance.run('stage3', () => _stage3.visualFallback(trimmed), timeout: const Duration(seconds: 60));
      if (rv != null) {
        await _deliverStage3(trimmed, rv);
        return;
      }
    }

    // 2. Stand down / Sleep commands
    if (lower == 'stand down' ||
        lower == 'go to sleep' ||
        lower == 'sleep' ||
        lower == 'goodnight' ||
        lower == 'thank you' ||
        lower == 'thanks' ||
        lower == 'no thanks' ||
        lower == 'no thank you' ||
        lower == 'that will be all' ||
        lower == "that's all" ||
        lower == 'that is all' ||
        lower == "i'm good" ||
        lower == 'im good' ||
        const [
          'tesekkurler', 'tesekkur ederim', 'cok tesekkurler', 'sagol', 'sag ol', 'sagolun', 'sag olun',
          'yeter', 'bu kadar', 'bu kadar yeter', 'hepsi bu', 'tamam bu kadar', 'gerek yok', 'yok sagol',
          'iyi geceler', 'uyu', 'uyku', 'beklemeye gec', 'sus', 'simdilik bu kadar',
        ].contains(lowerBare)) {
      _standDown();
      await _voice.stopListening();
      final reply = PersonalityService.instance.getStandDown();
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = _shouldListenContinuously
          ? 'BEKLEMEDE // "HEY JARVIS" DE'
          : 'HAZIR // KONUŞMAK İÇİN DOKUN';
      notifyListeners();
      await _voice.speak(reply);
      return;
    }

    // 2b. Autonomous Form Filling (USER.md + Long-Term Memory)
    if (lower.contains('fill this form') ||
        lower.contains('fill the form') ||
        lower.contains('fill form') ||
        lower.contains('fill out this form') ||
        lower.contains('autofill this form') ||
        lower.contains('autofill form') ||
        lower.contains('fill my details') ||
        lower.contains('fill my info') ||
        lower.contains('fill my information') ||
        lower.contains('formu doldur') ||
        lower.contains('formu otomatik doldur') ||
        lower.contains('bilgilerimi doldur') ||
        lower.contains('bilgilerimle doldur')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'FORM DOLDURMA // ALANLAR İNCELENİYOR';
      notifyListeners();

      final result = await FormFillingService.instance.fillActiveForm();
      _lastJarvisSpeech = result;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'FORM DOLDURMA TAMAMLANDI';
      notifyListeners();
      await _voice.speak(result);
      await _startFollowUpListening();
      return;
    }

    // 3. Hands-Free Always-On toggle commands
    // Turkish: "her zaman dinle", "sürekli dinle", "eller serbest" (+ "kapat" to turn off)
    final trAlwaysOnPhrase = lower.contains('her zaman dinle') ||
        lower.contains('surekli dinle') ||
        lower.contains('eller serbest') ||
        lower.contains('her zaman acik kal');
    final trOffWord = RegExp(r'\b(kapat|durdur|birak|iptal|devre disi|kes)').hasMatch(lower);
    if (lower == 'always on' ||
        lower == 'activate always on' ||
        lower == 'hands free' ||
        lower == 'continuous listening' ||
        lower == 'turn on always on' ||
        lower == 'enable always on' ||
        (trAlwaysOnPhrase && !trOffWord)) {
      await SettingsService.instance.setJarvisAlwaysOn(true);
      ensureAlwaysOnRunning();
      const reply = 'Sürekli dinleme devrede efendim.';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'SÜREKLİ DİNLEME AKTİF';
      notifyListeners();
      await _voice.speak(reply);
      return;
    }

    if (lower == 'turn off always on' ||
        lower == 'disable always on' ||
        lower == 'deactivate always on' ||
        lower == 'stop always on' ||
        (trAlwaysOnPhrase && trOffWord)) {
      await SettingsService.instance.setJarvisAlwaysOn(false);
      stopAlwaysOn();
      const reply = 'Sürekli dinleme kapatıldı efendim.';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'HAZIR // KONUŞMAK İÇİN DOKUN';
      notifyListeners();
      await _voice.speak(reply);
      return;
    }

    // 3b. Hermes Self-Evolution triggers
    if (lower == 'self evolve' ||
        lower == 'evolve context' ||
        lower == 'run self evolution' ||
        lower == 'hermes evolution' ||
        lower == 'evolve yourself' ||
        lower == 'update your protocols' ||
        lower == 'evolve memory' ||
        lower.contains('kendini gelistir') ||
        lower.contains('kendini guncelle') ||
        lower.contains('hafizani guncelle') ||
        lower.contains('hafizayi guncelle') ||
        lower.contains('protokollerini guncelle') ||
        lower.contains('hermes evrim') ||
        lower.contains('evrim dongusu')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'HERMES BAĞLAMI SENTEZLENİYOR';
      notifyListeners();
      await HermesEvolutionService.instance.evolveContext();
      final factsCount = ConversationalMemoryService.instance.facts.length;
      final workflowCount = WorkflowService.instance.workflows.length;
      final reply =
          'Hermes kendini geliştirme döngüsü tamamlandı efendim. SOUL.md, USER.md ve AGENT.md genelinde $factsCount hafıza bilgisi ve $workflowCount aktif protokol sentezlendi.';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'KENDİNİ GELİŞTİRME TAMAMLANDI';
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // 3c. Interactive Multi-Task Decoupler Dialog
    if (lower == 'open brain dump' ||
        lower == 'show brain dump' ||
        lower == 'open multitask' ||
        lower == 'show multitask' ||
        lower == 'multitask dialog' ||
        lower == 'decoupler dialog' ||
        lower.contains('beyin dokumunu ac') ||
        lower.contains('coklu gorevi ac') ||
        lower.contains('coklu gorev penceresi') ||
        lower.contains('coklu gorev ekranini ac')) {
      _showModalSafely(const BrainDumpDialog());
      const reply = 'Çoklu Görev Ayrıştırıcı ekranı açıldı efendim. Birden fazla isteğinizi söyleyebilirsiniz.';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'ÇOKLU GÖREV AYRIŞTIRICI AKTİF';
      notifyListeners();
      await _voice.speak(reply);
      return;
    }

    // 3d. Autonomous Macro Recorder fast triggers
    if (lower.startsWith('stop recording') ||
        lower.startsWith('save macro') ||
        lower.startsWith('finish recording') ||
        lower.startsWith('makroyu kaydet') ||
        lower.startsWith('kaydi durdur') ||
        lower.startsWith('kaydi bitir') ||
        lower.startsWith('makroyu bitir') ||
        RegExp(r'^(jarvis )?(ogrenmeyi bitir|ogrendin mi|tamam ogren|ogrenmeyi kaydet)').hasMatch(lowerBare)) {
      if (MacroRecorderService.instance.isRecording) {
        _phase = JarvisPhase.thinking;
        _statusMessage = 'MAKRO KAYDEDİLİYOR // AGENT.MD';
        notifyListeners();
        final skill = await MacroRecorderService.instance.stopRecording();
        final reply = skill != null
            ? '"${skill.goal}" görevini ${skill.steps.length} adım olarak kaydettim. Sonra "${skill.goal} makrosunu çalıştır" diyebilirsin; adımları Ayarlar\'daki makrolar bölümünden düzenleyebilirsin.'
            : 'Kayıt durdu ama hiç adım yakalayamadım, boş şablon kaydetmedim. Erişilebilirlik hizmeti açık mı kontrol et.';
        _lastJarvisSpeech = reply;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'MAKRO KAYDEDİLDİ';
        notifyListeners();
        await _voice.speak(reply);
        await _startFollowUpListening();
        return;
      }
    }

    final teach = RegExp(r'^(jarvis )?bunu ogren( (.+))?$').firstMatch(lowerBare);
    if (lower.startsWith('record macro ') ||
        teach != null ||
        lower.startsWith('start recording ') ||
        lower.startsWith('teach jarvis ') ||
        lower.startsWith('makro kaydet ') ||
        lower.startsWith('makro kaydi baslat ') ||
        lower.startsWith('kayda basla ')) {
      var macroGoal = trimmed
          .replaceFirst(
              RegExp(
                  r'^((jarvis[,\s]+)?bunu\s+[öo][ğg]ren|record\s+macro|start\s+recording|teach\s+jarvis|makro\s+kaydet|makro\s+kayd[ıi]\s+ba[şs]lat|kayda\s+ba[şs]la)[\s:,]*',
                  caseSensitive: false),
              '')
          .replaceAll(RegExp(r'[.!?]+$'), '')
          .trim();
      if (macroGoal.isEmpty) {
        final d = DateTime.now();
        macroGoal = 'Öğrenilen görev ${d.day}.${d.month} ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
      }
      final started = await MacroRecorderService.instance.startRecording(macroGoal);
      if (!started) {
        await _say('Kaydı başlatamadım. Adımları izleyebilmem için Ayarlar\'dan JARVIS erişilebilirlik hizmetini açman gerekiyor.');
        await _startFollowUpListening();
        return;
      }
      final reply = '"$macroGoal" için öğrenmeye başladım. Adımları ekranda yap, bitince "öğrenmeyi bitir" de. Şifre alanlarını kaydetmem.';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'MAKRO KAYDI: ${_trUpper(macroGoal)}';
      notifyListeners();
      await _voice.speak(reply);
      if (_shouldListenContinuously) _standDown();
      return;
    }

    final trRunMacro = lower.startsWith('makro calistir ') ||
        lower.startsWith('makroyu calistir ') ||
        lower.startsWith('makro oynat ') ||
        (lower.contains(' makrosunu ') && RegExp(r'(calistir|oynat)$').hasMatch(lowerBare));
    if (lower.startsWith('run macro ') || lower.startsWith('replay macro ') || trRunMacro) {
      final macroName = trimmed
          .replaceFirst(
              RegExp(r'^(run\s+macro|replay\s+macro|makro(yu)?\s+[çc]al[ıi][şs]t[ıi]r|makro\s+oynat)\s+',
                  caseSensitive: false),
              '')
          .replaceFirst(
              RegExp(r'\s+makrosunu\s+([çc]al[ıi][şs]t[ıi]r|oynat)[\s.!?]*$', caseSensitive: false), '')
          .trim();
      final match = await SkillMemoryService.instance.findMatch(macroName);
      if (match != null) {
        final reply = '"${match.goal}" makrosu çalıştırılıyor efendim.';
        _lastJarvisSpeech = reply;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'MAKRO OYNATILIYOR: ${_trUpper(match.goal)}';
        notifyListeners();
        await _voice.speak(reply);
        await MacroRecorderService.instance.replaySkill(match);
      } else {
        final reply = '"$macroName" ile eşleşen kayıtlı bir makro bulamadım efendim.';
        _lastJarvisSpeech = reply;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(reply);
      }
      await _startFollowUpListening();
      return;
    }

    // 3c. Jarvis Eye Optical Perception fast trigger
    if (lower.contains('look at this') ||
        lower.contains('what is this') ||
        lower.contains('scan this') ||
        lower.contains('inspect this') ||
        lower.contains('jarvis eye') ||
        lower.contains('what do you see') ||
        lower.contains('suna bak') ||
        RegExp(r'^(bu ne|bu nedir)$').hasMatch(lowerBare) ||
        lower.contains('bunu tara') ||
        lower.contains('bunu incele') ||
        lower.contains('ne goruyorsun') ||
        lower.contains('jarvis goz')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'OPTİK SENSÖRLER AKTİF // TARANIYOR';
      notifyListeners();

      const ack = 'Optik sensörler devrede efendim. Şimdi inceliyorum.';
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(ack);

      final result = await VisionPerceptionService.instance.inspectOpticalSnapshot(customPrompt: trimmed);
      _lastJarvisSpeech = result.spokenSummary;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'OPTİK TARAMA TAMAMLANDI';
      notifyListeners();
      await _voice.speak(result.spokenSummary);
      await _startFollowUpListening();
      return;
    }

    // 3d. Smart Home & IoT Automation fast trigger
    if (lower.contains('smart light') ||
        lower.contains('smart home') ||
        lower.contains('living room light') ||
        lower.contains('turn on the light') ||
        lower.contains('turn off the light') ||
        lower.contains('dim the light') ||
        lower.contains('turn on light') ||
        lower.contains('turn off light') ||
        lower.contains('desk lamp') ||
        lower.contains('akilli lamba') ||
        lower.contains('akilli ev') ||
        lower.contains('salon isig') ||
        RegExp(r'\b(isiklari|isigi|lambayi|lambalari)\s+(ac|kapat|kis|yak|sondur)').hasMatch(lower) ||
        lower.contains('masa lambasi')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'AKILLI EV // KOMUT GÖNDERİLİYOR';
      notifyListeners();

      final reply = await SmartHomeService.instance.handleVoiceCommand(trimmed);
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'AKILLI EV AKTİF';
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // 3e. Proactive Commute & Traffic fast trigger
    if (lower.contains('how is traffic') ||
        lower.contains('commute to') ||
        lower.contains('traffic to') ||
        lower.contains('when should i leave') ||
        lower == 'traffic' ||
        lower == 'commute' ||
        lower.contains('trafik nasil') ||
        lower.contains('trafik durumu') ||
        lower.contains('yol durumu') ||
        lower.contains('ne zaman cikmaliyim') ||
        lowerBare == 'trafik') {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'İŞLENİYOR // YOL VE TRAFİK BİLGİSİ';
      notifyListeners();

      String? dest;
      if (lower.contains(' to ')) {
        dest = trimmed.split(RegExp(r'\s+to\s+', caseSensitive: false)).last.trim();
      } else {
        // Turkish: "Kadıköy'e trafik nasıl", "işe yol durumu"
        final trDest = RegExp(r"^(.+?)['’]?(?:y?[ae])\s+(?:trafik|yol|gidi[şs]|ne\s+zaman)", caseSensitive: false)
            .firstMatch(trimmed);
        if (trDest != null) dest = trDest.group(1)!.trim();
      }

      final commute = await CommuteTrafficService.instance.checkCommute(destination: dest);
      _lastJarvisSpeech = commute.spokenSummary;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'YOL DURUMU RAPORU';
      notifyListeners();
      await _voice.speak(commute.spokenSummary);
      await _startFollowUpListening();
      return;
    }

    // 3e-1. Superpower: Screen & Article Summarization
    if (lower.contains('summarize this screen') ||
        lower.contains('summarize this article') ||
        lower.contains('summarize screen') ||
        lower.contains('summarize article') ||
        lower.contains('what is on my screen') ||
        lower.contains('summarize page') ||
        lower.contains('summarize the page') ||
        lower.contains('read this article') ||
        lower.contains('article summary') ||
        lower.contains('ekrani ozetle') ||
        lower.contains('makaleyi ozetle') ||
        lower.contains('sayfayi ozetle') ||
        lower.contains('yaziyi ozetle') ||
        lower.contains('ekranimda ne var') ||
        lower.contains('bu makaleyi oku') ||
        lower.contains('makale ozeti')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'İŞLENİYOR // MAKALE ÖZETLENİYOR';
      notifyListeners();

      final ack = 'Ekrandaki makaleyi inceliyorum efendim. Bir saniye.';
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(ack);

      _phase = JarvisPhase.thinking;
      _statusMessage = 'YÖNETİCİ ÖZETİ HAZIRLANIYOR';
      notifyListeners();

      final summary = await JarvisToolsService.instance.summarizeForegroundScreen();
      _lastJarvisSpeech = summary;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'MAKALE ÖZETİ HAZIR';
      notifyListeners();
      await _voice.speak(summary);
      await _startFollowUpListening();
      return;
    }

    // 3e-2. Sentry Protocol & Sentry Mode (100% Equivalent Tactical Anti-Theft Watchdog)
    final isSentryCommand = lower.contains('sentry') ||
        lower.contains('centry') ||
        lower.contains('century protocol') ||
        lower.contains('century mode') ||
        lower.contains('guard my phone') ||
        lower.contains('watch my phone') ||
        lower.contains('anti theft') ||
        lower.contains('anti-theft') ||
        lower.contains('watchdog protocol') ||
        lower.contains('watchdog mode') ||
        lower.contains('nobetci') ||
        lower.contains('bekci modu') ||
        lower.contains('telefonumu koru') ||
        lower.contains('telefonumu izle') ||
        lower.contains('hirsizlik') ||
        (SentryService.instance.isArmed &&
            (lower.contains('deactivat') ||
             lower.contains('disarm') ||
             lower.contains('stand down') ||
             lower.contains('stop sentry') ||
             lower.contains('protocol') ||
             lower.contains('protocal') ||
             lower.contains('devre disi')));

    if (isSentryCommand) {
      _phase = JarvisPhase.thinking;
      notifyListeners();

      final isDisarm = lower.contains('deactivat') ||
          lower.contains('de-activate') ||
          lower.contains('de activate') ||
          lower.contains('d-activate') ||
          lower.contains('d activate') ||
          lower.contains('the activate') ||
          lower.contains('disarm') ||
          lower.contains('turn off') ||
          lower.contains('switch off') ||
          lower.contains('shut down') ||
          lower.contains('stand down') ||
          lower.contains('disable') ||
          lower.contains('stop') ||
          lower.contains('cancel') ||
          lower.contains('exit') ||
          lower.contains('unarm') ||
          lower.contains('de-arm') ||
          lower.contains('de arm') ||
          RegExp(r'\b(kapat|durdur|devre disi|iptal|birak)').hasMatch(lower) ||
          (SentryService.instance.isArmed &&
              !lower.contains('activat') &&
              !lower.contains('arm') &&
              !lower.contains('engage') &&
              !lower.contains('enable') &&
              !lower.contains('turn on') &&
              !RegExp(r'\b(ac|baslat|devreye al|aktif et|aktiflestir|kur)\b').hasMatch(lower));

      if (isDisarm) {
        _statusMessage = 'NÖBETÇİ PROTOKOLÜ // DEVRE DIŞI BIRAKILIYOR';
        notifyListeners();
        await SentryService.instance.disarmSentry();
      } else {
        _statusMessage = 'NÖBETÇİ PROTOKOLÜ // BEKÇİ DEVREYE ALINIYOR';
        notifyListeners();
        await SentryService.instance.armSentry();
      }
      _phase = JarvisPhase.idle;
      notifyListeners();
      if (_shouldListenContinuously) _standDown();
      return;
    }

    // 3e-2b. Creator & Builder Identity (Built by Rıza)
    if (lower.contains('who built you') ||
        lower.contains('who created you') ||
        lower.contains('who made you') ||
        lower.contains('who is your creator') ||
        lower.contains('who is your developer') ||
        lower.contains('who is your builder') ||
        lower.contains('who developed you') ||
        lower.contains('who designed you') ||
        lower.contains('who programmed you') ||
        lower.contains('who build you') ||
        lower.contains('who design you') ||
        lower.contains('who coded you') ||
        lower.contains('who write you') ||
        RegExp(r'seni kim(ler)? (yapti|yaratti|gelistirdi|tasarladi|kodladi|programladi|olusturdu|yazdi|uretti)').hasMatch(lower) ||
        RegExp(r'kim (yapti|yaratti|gelistirdi|tasarladi|kodladi) seni').hasMatch(lower) ||
        lower.contains('kimin eserisin') ||
        lower.contains('yaraticin kim') ||
        lower.contains('gelistiricin kim') ||
        lower.contains('yapimcin kim') ||
        lower.contains('seni yapan kim')) {
      _phase = JarvisPhase.thinking;
      notifyListeners();

      final reply = PersonalityService.instance.getCreatorAnswer();
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'YAPIMCI // RIZA';
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 1: 🖐️ Iron Man Zero-Touch Air Gestures
    // -----------------------------------------------------------------
    if (lower.contains('air gesture') ||
        lower.contains('air gestures') ||
        lower.contains('zero touch') ||
        lower.contains('touchless') ||
        lower.contains('hand wave gesture') ||
        lower.contains('hava hareket') ||
        lower.contains('dokunmasiz') ||
        lower.contains('el sallama')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'HAVA HAREKETLERİ SENSÖRLERİ';
      notifyListeners();
      final isOff = lower.contains('off') ||
          lower.contains('disable') ||
          lower.contains('deactivat') ||
          lower.contains('stop') ||
          RegExp(r'\b(kapat|durdur|devre disi)').hasMatch(lower);
      String reply;
      if (isOff) {
        await AirGestureService.instance.stop();
        reply = 'Iron Man dokunmasız hava hareketi sensörleri kapatıldı efendim.';
      } else {
        final armed = await AirGestureService.instance.start();
        reply = !armed
            ? 'Bu telefonda yakınlık sensörüne ulaşamadım, hava hareketleri çalışmıyor.'
            : 'Dokunmasız hava hareketleri devrede efendim. Müziği geçmek için elinizi sallayın, duraklatmak için avucunuzu ekranın üstünde tutun, anında ekran görüntüsü için iki kez sallayın.';
      }
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 2: ⚡ Arc Reactor Charging Telemetry
    // -----------------------------------------------------------------
    if (lower.contains('charging telemetry') ||
        lower.contains('arc reactor status') ||
        lower.contains('arc reactor telemetry') ||
        lower.contains('charge speed') ||
        lower.contains('charging speed') ||
        lower.contains('charging wattage') ||
        lower.contains('sarj hizi') ||
        lower.contains('sarj bilgisi') ||
        lower.contains('sarj telemetri') ||
        lower.contains('ark reaktoru') ||
        lower.contains('kac watt')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'ARK REAKTÖRÜ ŞARJ BİLGİSİ';
      notifyListeners();
      ChargingTelemetryService.instance.showCinematicHud.value = true;
      final reply = await ChargingTelemetryService.instance.getSpokenTelemetry();
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 3: 🌐 Polyglot Diplomat (Live Two-Way Voice Translator)
    // -----------------------------------------------------------------
    // Turkish: "<metin> İngilizceye çevir", "<metin> Almancaya tercüme et"
    final trTranslate = RegExp(
      r"^(.+?)\s+([^\s]+?)['’]?(y?[ae])\s+(?:[çc]evir|terc[üu]me\s+et)(?:\s+(?:m[ıi]s[ıi]n|l[üu]tfen))?[\s.!?]*$",
      caseSensitive: false,
    ).firstMatch(trimmed);
    final isTrTranslate = trTranslate != null &&
        RegExp(r'(ca|ce|ça|çe)$', caseSensitive: false).hasMatch(trTranslate.group(2)!);
    if ((lower.startsWith('translate ') && lower.contains(' to ')) || isTrTranslate) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'POLYGLOT DİPLOMAT // ÇEVRİLİYOR';
      notifyListeners();
      final String phrase;
      final String target;
      if (isTrTranslate) {
        phrase = trTranslate!.group(1)!.trim();
        target = trTranslate.group(2)!.trim();
      } else {
        phrase = trimmed
            .replaceFirst(RegExp(r'^translate\s+', caseSensitive: false), '')
            .split(RegExp(r'\s+to\s+', caseSensitive: false))
            .first
            .trim();
        target = trimmed
            .split(RegExp(r'\s+to\s+', caseSensitive: false))
            .last
            .trim();
      }
      final res = await PolyglotDiplomatService.instance
          .translate(text: phrase, toLang: target);
      final reply = 'Çeviri ($target) efendim: $res';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    if (lower.contains('polyglot') ||
        lower.contains('live translator') ||
        lower.contains('voice translator') ||
        lower.startsWith('translate between') ||
        lower.contains('diplomat translator') ||
        lower.contains('canli cevirmen') ||
        lower.contains('sesli cevirmen') ||
        lower.contains('cevirmen modu') ||
        lower.contains('canli ceviri') ||
        lower.contains('tercuman')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'POLYGLOT DİPLOMAT // ÇEVİRMEN';
      notifyListeners();
      _showModalSafely(const PolyglotDiplomatDialog());
      const reply =
          'Polyglot Diplomat aktif efendim. Gerçek zamanlı, iki yönlü sesli çeviriye hazırım.';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Gizlilik perdesi (eski "Code Black"; artık sahte arıza ekranı yok)
    // -----------------------------------------------------------------
    if (lower.contains('code black') ||
        lower.contains('deceptive lockout') ||
        lower.contains('kernel panic screen') ||
        lower.contains('emergency lockdown') ||
        lower.contains('kod siyah') ||
        lower.contains('acil kilit')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'GİZLİLİK PERDESİ';
      notifyListeners();
      await CodeBlackService.instance.arm();
      _phase = JarvisPhase.idle;
      notifyListeners();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 5: 👁️ Holographic Floating Co-Pilot
    // -----------------------------------------------------------------
    if (lower.contains('floating copilot') ||
        lower.contains('floating assistant') ||
        lower.contains('screen copilot') ||
        lower.contains('screen assistant') ||
        lower.contains('yuzen asistan') ||
        lower.contains('yuzen yardimci') ||
        lower.contains('ekran asistani') ||
        lower.contains('ekran yardimcisi')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'HOLOGRAFİK YÜZEN YARDIMCI PİLOT';
      notifyListeners();
      final isOff = lower.contains('hide') ||
          lower.contains('close') ||
          lower.contains('stop') ||
          lower.contains('dismiss') ||
          RegExp(r'\b(gizle|kapat|durdur|kaldir)').hasMatch(lower);
      String reply;
      if (isOff) {
        await FloatingCopilotService.instance.hideOverlay();
        reply = 'Yüzen yardımcı pilot kapatıldı efendim.';
      } else {
        await FloatingCopilotService.instance.activateOverlay();
        reply =
            'Holografik yüzen yardımcı pilot aktif efendim. Açık uygulamaların üzerinde bekliyor, ekrandaki içeriğe göre yardımcı oluyorum.';
      }
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 6: 📡 Overhead Airspace & Satellite Radar
    // -----------------------------------------------------------------
    if (lower.contains('flying above me') ||
        lower.contains('what is flying') ||
        lower.contains('scan airspace') ||
        lower.contains('overhead flights') ||
        lower.contains('airspace radar') ||
        lower.contains('where is the iss') ||
        lower.contains('satellite pass') ||
        lower.contains('ustumde ne uc') ||
        lower.contains('ustumden ne gec') ||
        lower.contains('hava sahasini tara') ||
        lower.contains('hava sahasi radar') ||
        lower.contains('ucak radar') ||
        lower.contains('uzay istasyonu nerede') ||
        lower.contains('iss nerede') ||
        lower.contains('uydu gecis')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'HAVA SAHASI VE UYDU RADAR TARAMASI';
      notifyListeners();
      _showModalSafely(const AirspaceRadarDialog());
      final reply = await AirspaceRadarService.instance.getSpokenAirspaceReport();
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 7: 🧠 "Chaotic Brain Dump" Multi-Task Decoupler
    // -----------------------------------------------------------------
    if (MultiTaskDecouplerService.instance.isMultiTaskDump(trimmed)) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'ÇOKLU GÖREV AYRIŞTIRILIYOR';
      notifyListeners();
      const ack =
          'İsteklerinizi ayrı görevlere bölüyorum efendim. Şimdi hepsini uyguluyorum.';
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      final ackFuture = _voice.speak(ack);
      final dumpFuture = MultiTaskDecouplerService.instance.processBrainDump(trimmed);
      await ackFuture;
      final summary = await dumpFuture;
      _lastJarvisSpeech = summary;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'ÇOKLU GÖREV TAMAMLANDI';
      notifyListeners();
      await _voice.speak(summary);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 8: 👁️ Real-Time Optical HUD Solver
    // -----------------------------------------------------------------
    if (lower.contains('solve this') ||
        lower.contains('solve equation') ||
        lower.contains('optical solver') ||
        lower.contains('inspect error') ||
        lower.contains('split bill') ||
        lower.contains('split this bill') ||
        lower.contains('solve math') ||
        lower.contains('analyze circuit') ||
        lower.contains('bunu coz') ||
        lower.contains('denklemi coz') ||
        lower.contains('soruyu coz') ||
        lower.contains('hesabi bol') ||
        lower.contains('hesabi paylas') ||
        lower.contains('optik cozucu') ||
        lower.contains('devreyi analiz')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'GERÇEK ZAMANLI OPTİK ÇÖZÜCÜ';
      notifyListeners();
      _showModalSafely(const OpticalSolverDialog());
      const ack = 'Hedef vizörde efendim. Şimdi çözüyorum.';
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      final ackFuture = _voice.speak(ack);
      final solveFuture = OpticalSolverService.instance.pointAndSolve(customQuery: trimmed);
      await ackFuture;
      final res = await solveFuture;
      _lastJarvisSpeech = res.spokenSummary;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'HEDEF ÇÖZÜLDÜ';
      notifyListeners();
      await _voice.speak(res.spokenSummary);
      await _startFollowUpListening();
      return;
    }

    // -----------------------------------------------------------------
    // Superpower 9: 🛡️ Network Cyber Security Audit & Wi-Fi Scanner
    // -----------------------------------------------------------------
    if (lower.contains('audit network') ||
        lower.contains('audit my network') ||
        lower.contains('scan wifi') ||
        lower.contains('who is on my wifi') ||
        lower.contains('network devices') ||
        lower.contains('network security') ||
        lower.contains('port scan') ||
        lower.contains('agi denetle') ||
        lower.contains('agimi denetle') ||
        lower.contains('wifi tara') ||
        lower.contains('wi-fi tara') ||
        (lower.contains('wifi') && lower.contains('kim var')) ||
        lower.contains('ag guvenligi') ||
        lower.contains('ag cihazlari') ||
        lower.contains('port tara')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'TAKTİK AĞ GÜVENLİK DENETİMİ';
      notifyListeners();
      _showModalSafely(const NetworkAuditDialog());
      const ack =
          'Yerel ağınızda taktik siber güvenlik denetimini başlatıyorum efendim.';
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      final ackFuture = _voice.speak(ack);
      final auditFuture = NetworkAuditService.instance.getSpokenAuditReport();
      await ackFuture;
      final report = await auditFuture;
      _lastJarvisSpeech = report;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'AĞ DENETİMİ TAMAMLANDI';
      notifyListeners();
      await _voice.speak(report);
      await _startFollowUpListening();
      return;
    }

    // 3e-3. Superpower: Direct Hardware Specs & Telemetry (No UI Taps / No Settings)
    if (lower.contains('system specs') ||
        lower.contains('phone specs') ||
        lower.contains('hardware specs') ||
        lower.contains('device specs') ||
        lower.contains('how much ram') ||
        lower.contains('ram info') ||
        lower.contains('storage space') ||
        lower.contains('rom space') ||
        lower.contains('how much free space') ||
        lower.contains('how much space is free') ||
        lower.contains('phone specifications') ||
        lower.contains('android version') ||
        RegExp(r'\b(sistem|telefon|donanim|cihaz) ozellik').hasMatch(lower) ||
        lower.contains('ne kadar ram') ||
        lower.contains('ram bilgisi') ||
        lower.contains('depolama alani') ||
        lower.contains('ne kadar bos alan') ||
        lower.contains('ne kadar yer var') ||
        lower.contains('bos yer') ||
        lower.contains('android surumu')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'DONANIM BİLGİSİ // DOĞRUDAN';
      notifyListeners();

      final specs = await SystemDiagnosticsService.instance.getDiagnosticsSpoken();
      _lastJarvisSpeech = specs;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'DONANIM BİLGİSİ HAZIR';
      notifyListeners();
      await _voice.speak(specs);
      await _startFollowUpListening();
      return;
    }

    // 3e-4. Superpower: Top Installed Applications (No UI Taps)
    if (lower.contains('installed apps') ||
        lower.contains('list apps') ||
        lower.contains('what apps are installed') ||
        lower.contains('list my apps') ||
        lower.contains('top installed apps') ||
        lower.contains('top 10 apps') ||
        lower.contains('yuklu uygulama') ||
        lower.contains('uygulamalari listele') ||
        lower.contains('uygulamalarimi listele') ||
        lower.contains('hangi uygulamalar yuklu')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'TARANIYOR // YÜKLÜ UYGULAMALAR';
      notifyListeners();

      final appsSpoken = await AppUsageService.instance.getInstalledAppsSpoken();
      _lastJarvisSpeech = appsSpoken;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'UYGULAMALAR LİSTELENDİ';
      notifyListeners();
      await _voice.speak(appsSpoken);
      await _startFollowUpListening();
      return;
    }

    // 3e-5. Superpower: App Usage & Screen Time Statistics (No UI Taps)
    if (lower.contains('most used apps') ||
        lower.contains('apps i used the most') ||
        lower.contains('apps i use the most') ||
        lower.contains('which apps i used') ||
        lower.contains('screen time') ||
        lower.contains('app usage') ||
        lower.contains('top used apps') ||
        lower.contains('en cok kullandigim') ||
        lower.contains('ekran suresi') ||
        lower.contains('uygulama kullanimi')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'KULLANIM BİLGİSİ // İSTATİSTİK';
      notifyListeners();

      final usageSpoken = await AppUsageService.instance.getTopUsedAppsSpoken();
      _lastJarvisSpeech = usageSpoken;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'KULLANIM İSTATİSTİKLERİ HAZIR';
      notifyListeners();
      await _voice.speak(usageSpoken);
      await _startFollowUpListening();
      return;
    }

    // 3e-6. Superpower: Environmental Ears & Sound Radar
    if (lower.contains('what song is playing') ||
        lower.contains('identify this song') ||
        lower.contains('name this song') ||
        lower.contains('what music is this') ||
        lower.contains('scan ambient sound') ||
        lower.contains('sound radar') ||
        lower.contains('listen to the room') ||
        lower.contains('what do you hear') ||
        lower.contains('hangi sarki caliyor') ||
        lower.contains('bu sarki ne') ||
        lower.contains('bu hangi sarki') ||
        lower.contains('bu sarkiyi tani') ||
        lower.contains('bu ne muzik') ||
        lower.contains('bu hangi muzik') ||
        lower.contains('ortam sesini tara') ||
        lower.contains('ses radar') ||
        lower.contains('odayi dinle') ||
        lower.contains('ne duyuyorsun')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'AKUSTİK SENSÖRLER AKTİF';
      notifyListeners();

      final isMusic = lower.contains('song') ||
          lower.contains('music') ||
          lower.contains('sarki') ||
          lower.contains('muzik');
      final result = isMusic
          ? await SoundRadarService.instance.identifyMusic()
          : await SoundRadarService.instance.scanAmbientEnvironment();

      _lastJarvisSpeech = result;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'AKUSTİK TARAMA TAMAMLANDI';
      notifyListeners();
      await _voice.speak(result);
      await _startFollowUpListening();
      return;
    }

    // 3e-7. Superpower: Direct Phone Storage File CRUD (No UI Taps / No Settings)
    final isStorageList = lower.contains('list files') ||
        lower.contains('files in download') ||
        lower.contains('dosyalari listele') ||
        lower.contains('indirilenlerdeki dosyalar') ||
        lower.contains('indirilenler klasorunde');
    final isTrSong = RegExp(r'\bsarki').hasMatch(lower);
    final isStorageCreate = ((lower.contains('create') || lower.contains('write') || lower.contains('make')) &&
            (lower.contains('file') || lower.contains('song') || lower.contains('download') || lower.contains('notes.txt'))) ||
        (RegExp(r'\b(olustur|yarat|yaz)\b').hasMatch(lower) &&
            (lower.contains('dosya') || isTrSong || lower.contains('notes.txt')));

    if (isStorageList) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'DEPOLAMA // KLASÖR SORGULANIYOR';
      notifyListeners();

      final res = await PhoneStorageService.instance.listFiles(folder: 'Download');
      final files = (res['files'] as List?)?.map((e) => e.toString()).take(5).join(', ') ?? '';
      final reply = files.isNotEmpty
          ? 'İndirilenler klasörünüzdeki dosyalardan bazıları: $files, efendim.'
          : 'İndirilenler klasörünüz şu an boş efendim.';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'DEPOLAMA LİSTELENDİ';
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    if (isStorageCreate) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'DEPOLAMA // DOĞRUDAN UYGULANIYOR';
      notifyListeners();

      var fileName = 'note.txt';
      if (lower.contains('song') || isTrSong) {
        fileName = 'song.txt';
      } else if (lower.contains('.txt') || lower.contains('.json') || lower.contains('.md')) {
        final match = RegExp(r'([a-zA-Z0-9_\-]+\.[a-zA-Z0-9]+)').firstMatch(trimmed);
        if (match != null) fileName = match.group(1)!;
      }

      String content;
      if (lower.contains('song') || isTrSong) {
        content = '''Başlık: Elektrik Ufuklar (Stark Sürümü)
1. Kıta:
Titanyum gövdede neon nabızlar atar,
Gece yarısı oyununda sessiz gözcüler yatar.
Gümüş devrelerden, ışık nehirlerinden geçer,
J.A.R.V.I.S. uyanır, geceye hükmeder.

Nakarat:
Ark reaktörü parlak yanar,
Uçuşta sinyallere yol bulur.
Ölümlü kodun sınırlarının ötesinde,
Sonsuz yolun hâkimi olur.
''';
      } else {
        content = 'J.A.R.V.I.S. tarafından oluşturuldu: ${DateTime.now().toIso8601String()}\nİstek: $trimmed\nDurum: Tamamlandı.';
      }

      final res = await PhoneStorageService.instance.createFile(
        fileName: fileName,
        content: content,
        folder: 'Download',
      );

      final reply = res['success'] == true
          ? '"$fileName" dosyasını doğrudan İndirilenler klasörünüzde oluşturup içeriğini yazdım efendim. Sistem ayarlarına ya da dosya yöneticisine girmeden hallettim.'
          : 'Depolama işleminde bir hata oluştu: ${res['message'] ?? 'İzin ya da okuma/yazma hatası'}, efendim.';

      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'DOSYA OLUŞTURULDU';
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // 3f. Fast App Installation / Play Store Download ("install instagram", "download whatsapp", "get spotify app")
    // Turkish: "Instagram'ı yükle", "WhatsApp uygulamasını indir", "Play Store'dan Spotify indir"
    final trInstall = RegExp(
      r"^(.+?)\s+(?:uygulamas[ıi]n[ıi]\s+)?(?:y[üu]kle|indir)(?:\s+(?:m[ıi]s[ıi]n|l[üu]tfen))?[\s.!?]*$",
      caseSensitive: false,
    ).firstMatch(trimmed);
    String? trInstallApp;
    if (trInstall != null) {
      final cleaned = trInstall
          .group(1)!
          .replaceFirst(
              RegExp(r"^(?:google\s+)?play(?:\s+store|\s+ma[ğg]aza)?['’]?(?:dan|den)\s+", caseSensitive: false), '')
          .trim();
      final name = _trTarget(cleaned);
      final f = _trFold(name);
      const blocked = ['ses', 'parlak', 'dosya', 'sarki', 'muzik', 'video', 'film', 'resim', 'foto', 'belge', 'pdf'];
      if (name.isNotEmpty && name.length < 30 && !blocked.any(f.startsWith)) {
        trInstallApp = name;
      }
    }
    final isInstall = lower.startsWith('install ') ||
        lower.startsWith('download ') ||
        (lower.startsWith('get ') && (lower.contains('app') || lower.contains('application'))) ||
        trInstallApp != null;
    if (isInstall) {
      final appName = trInstallApp ??
          trimmed
              .replaceFirst(RegExp(r'^(install|download|get)\s+', caseSensitive: false), '')
              .replaceAll(RegExp(r'\s+app$', caseSensitive: false), '')
              .trim();
      final targetApp = appName.isNotEmpty ? appName : 'uygulama';
      final ack = PersonalityService.instance.getInstallAck(targetApp);
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'YÜKLENİYOR: ${_trUpper(targetApp)}';
      notifyListeners();
      await _voice.speak(ack);

      // Open Play Store directly to the app search/details
      try {
        final marketUri = Uri.parse('market://search?q=${Uri.encodeComponent(targetApp)}&c=apps');
        final webUri = Uri.parse('https://play.google.com/store/search?q=${Uri.encodeComponent(targetApp)}&c=apps');
        final ok = await launchUrl(marketUri, mode: LaunchMode.externalApplication).catchError((_) async {
          return await launchUrl(webUri, mode: LaunchMode.externalApplication);
        });
        if (!ok) {
          await AppLauncherService.instance.launch('com.android.vending');
        }
      } catch (e) {
        debugPrint('[JarvisService] Play Store direct launch error: $e');
        await AppLauncherService.instance.launch('com.android.vending');
      }

      // Hand off to autonomous task executor to tap "Install" on the screen!
      _phase = JarvisPhase.executing;
      notifyListeners();
      final status = await _executor.executeTask('install $targetApp on Play Store');
      _phase = JarvisPhase.speaking;
      if (status == TaskStatus.success) {
        final doneSpeech = '$targetApp uygulamasının yüklemesini başlattım. Kullanmaya hazır olduğunuzda haber verin.';
        _lastJarvisSpeech = doneSpeech;
        _statusMessage = 'YÜKLEME BAŞLATILDI';
        notifyListeners();
        await _voice.speak(doneSpeech);
      } else {
        final standDownSpeech = 'Play Store\'da $targetApp açık. Yükle\'ye dokunun ya da yardıma ihtiyacınız olursa söyleyin.';
        _lastJarvisSpeech = standDownSpeech;
        _statusMessage = 'PLAY STORE HAZIR';
        notifyListeners();
        await _voice.speak(standDownSpeech);
      }
      await _startFollowUpListening();
      return;
    }

    // 3g. Fast Direct App Opening ("open youtube", "open whatsapp", "open camera", "open settings")
    // Turkish (verb-last): "WhatsApp'ı aç", "kamerayı aç", "ayarları açar mısın", "Spotify'ı başlat"
    String? trOpenApp;
    final trOpen = RegExp(
      r"^(.+?)\s+(?:uygulamas[ıi]n[ıi]\s+|uygulamay[ıi]\s+)?(?:a[çc]|a[çc]ar\s+m[ıi]s[ıi]n|a[çc]sana|a[çc][ıi]n|ba[şs]lat|[çc]al[ıi][şs]t[ıi]r)(?:\s+(?:l[üu]tfen))?[\s.!?]*$",
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (trOpen != null &&
        !lower.contains("youtube'da") &&
        !lower.contains("youtube'de") &&
        !lower.contains('youtubeda') &&
        !lower.contains("spotify'da") &&
        !lower.contains(' ve ')) {
      // Only cut at the apostrophe here; AppLauncherService retries without
      // the accusative suffix ("kamerayı" → "kamera") itself.
      final name = _trTarget(trOpen.group(1)!, stripSuffix: false);
      final f = _trFold(_trTarget(name));
      // Device controls and modes handled further below must not be treated as apps.
      const notApps = [
        'ses', 'fener', 'el fener', 'flas', 'isik', 'isig', 'lamba', 'parlakl', 'her zaman', 'surekli',
        'eller serbest', 'muzik', 'muzig', 'sarki', 'wifi', 'wi-fi', 'bluetooth', 'konum', 'internet', 'mobil veri',
        'ucak modu', 'rahatsiz etme', 'ekran', 'kapi', 'klima', 'perde', 'televizyon', 'tv', 'formu',
        'nobetci', 'bekci', 'gece', 'uyku', 'sinema', 'odak', 'ders', 'sessiz', 'alarm', 'hava hareket',
        'yuzen', 'beyin', 'coklu', 'hatirlat',
      ];
      final isDeviceControl = notApps.any(f.startsWith) ||
          f.contains(' modu') ||
          f.contains('modunu') ||
          f.contains('protokol');
      if (!isDeviceControl && name.isNotEmpty && name.length < 30) trOpenApp = name;
    }
    if ((lower.startsWith('open ') &&
            !lower.contains('play store and') &&
            !lower.contains(' and install') &&
            !lower.contains(' and play') &&
            !lower.contains(' and send')) ||
        trOpenApp != null) {
      final appQuery = trOpenApp ?? trimmed.replaceFirst(RegExp(r'^open\s+', caseSensitive: false), '').trim();
      final appName = appQuery.replaceAll(RegExp(r'\s+app$', caseSensitive: false), '').trim();
      if (appName.isNotEmpty && appName.length < 30) {
        final launched = await AppLauncherService.instance.launch(appName);
        if (launched != null) {
          // For Turkish commands prefer the real app label (e.g. "Kamera")
          // over the spoken form ("kamerayı").
          final ackName = trOpenApp == null
              ? appName
              : (RegExp(r'[A-ZÇĞİÖŞÜ]').hasMatch(launched) ? launched : _trTarget(appName));
          final ack = PersonalityService.instance.getAppAck(ackName);
          _lastJarvisSpeech = ack;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'AÇILIYOR: ${_trUpper(ackName)}';
          notifyListeners();
          await _voice.speak(ack);
          await _startFollowUpListening();
          return;
        }
      }
    }

    // 4. Fast Play Song / Play Music Action (Google Home / Assistant style)
    final isPlaySong = lower.startsWith('play ') ||
        lower == 'play a song' ||
        lower == 'play song' ||
        lower == 'play music' ||
        lower.contains('play a song') ||
        lower.contains('play song') ||
        lower.contains('play some music') ||
        lower.contains('play songs') ||
        lower.contains('on youtube') ||
        lower.contains('in youtube') ||
        (lower.contains('play') && (lower.contains('music') || lower.contains('song'))) ||
        // Turkish: "Tarkan çal", "bir şarkı aç", "müzik çal", "YouTube'da ... aç", "... oynat"
        RegExp(r'\b(cal|calsana|calar misin|oynat|dinlet)$').hasMatch(lowerBare) ||
        RegExp(r"youtube'?(da|de)\b").hasMatch(lower) ||
        RegExp(r"spotify'?(da|de)\b").hasMatch(lower) ||
        ((lower.contains('sarki') || lower.contains('muzik')) && RegExp(r'\b(ac|cal|oynat|dinlet)\b').hasMatch(lower));

    if (isPlaySong) {
      String songQuery = trimmed;
      songQuery = songQuery
          .replaceAll(RegExp(r'\b(on|in)\s+youtube\b', caseSensitive: false), '')
          .replaceFirst(RegExp(r'^(play\s+the\s+song|play\s+a\s+song|play\s+song|play\s+music|play)\s+', caseSensitive: false), '')
          // Turkish cleanup: platform words, trailing verb, filler words
          .replaceAll(RegExp(r"(youtube|spotify)['’]?(da|de|dan|den)?(?=\s|$)", caseSensitive: false), ' ')
          .replaceFirst(
              RegExp(
                  r"\s*(?:[çc]al|[çc]alsana|[çc]alar\s+m[ıi]s[ıi]n|oynat|a[çc]|a[çc]ar\s+m[ıi]s[ıi]n|dinlet)(?:\s+l[üu]tfen)?[\s.!?]*$",
                  caseSensitive: false),
              '')
          .replaceAll(
              RegExp(
                  r"(?:^|\s)(?:bana|bir|biraz|şarkısını|şarkısı|şarkıyı|şarkılar|şarkı|sarki|müziğini|müziği|müzikler|müzik|muzik)(?=\s|$)",
                  caseSensitive: false),
              ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      final sqLower = songQuery.toLowerCase();
      if (sqLower.isEmpty ||
          sqLower == 'a song' ||
          sqLower == 'song' ||
          sqLower == 'music' ||
          sqLower == 'some music' ||
          sqLower == 'songs' ||
          sqLower == 'the song' ||
          sqLower == 'the music') {
        songQuery = 'popüler şarkılar';
      }

      final ack = PersonalityService.instance.getMusicAck(songQuery);
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'ÇALINIYOR: ${_trUpper(songQuery)}';
      notifyListeners();

      // Suppress background speech recognition so it yields audio focus to YouTube/Spotify
      await _voice.notifyMediaPlaybackStarted(duration: const Duration(seconds: 60));

      await _voice.speak(ack);

      // Attempt 1: Fetch exact top YouTube video ID so it starts playing immediately!
      final videoId = await _resolveTopYouTubeVideoId(songQuery);
      if (videoId != null && videoId.isNotEmpty) {
        final videoUri = Uri.parse('https://www.youtube.com/watch?v=$videoId');
        try {
          await launchUrl(videoUri, mode: LaunchMode.externalApplication);
        } catch (_) {
          await launchUrl(videoUri);
        }
      } else {
        // Attempt 2 Fallback: Open search and auto-click the first video result
        final uri = Uri.parse(
          'https://www.youtube.com/results?search_query=${Uri.encodeComponent(songQuery)}',
        );
        try {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } catch (e) {
          debugPrint('[JarvisService] Play song launch error: $e');
          await AppLauncherService.instance.launch('com.google.android.youtube');
        }
        await Future.delayed(const Duration(milliseconds: 1400));
        try {
          final nodes = await _automation.dumpScreen();
          for (final n in nodes) {
            if (n.isClickable && n.centerY > 350 && n.centerY < 1500) {
              await _automation.clickNode(n);
              break;
            }
          }
        } catch (_) {}
      }
      await _voice.notifyMediaPlaybackStarted(duration: const Duration(seconds: 60));
      if (_shouldListenContinuously) _standDown();
      return;
    }

    // 4b. High-Priority Knowledge, Concept & Educational Question Filter (No accidental workflow collision)
    final isKnowledgeQuestion = RegExp(
      r'^(what\s+is|what\s+are|what\x27s|who\s+is|who\s+was|who\s+were|why\s+is|why\s+do|why\s+does|why\s+are|how\s+does|how\s+do|how\s+can|how\s+to|explain|tell\s+me\s+about|describe|define|can\s+you\s+explain|what\s+do\s+you\s+know\s+about)\b',
      caseSensitive: false,
    ).hasMatch(trimmed) &&
    !lower.contains('what time') &&
    !lower.contains('saat kac') &&
    !lower.contains('what day') &&
    !lower.contains('what date') &&
    !lower.contains('what song') &&
    !lower.contains('what is on my screen') &&
    !lower.contains('what is this') &&
    !lower.contains('what do you see') &&
    !lower.contains('battery');

    // Turkish knowledge questions: "... nedir", "... kimdir", "... ne demek",
    // "... nasıl çalışır", "... hakkında bilgi ver", "... anlat", "neden ...".
    final isTrKnowledgeQuestion = (RegExp(
              r'\b(nedir|kimdir|ne demek|ne demektir|nasil calisir|nasil yapilir|hakkinda bilgi ver|hakkinda ne biliyorsun|anlat|anlatir misin|acikla|aciklar misin)$',
            ).hasMatch(lowerBare) ||
            RegExp(r'^(neden|niye|nicin|nasil olur da) ').hasMatch(lowerBare)) &&
        !lower.contains('saat') &&
        !lower.contains('tarih') &&
        !lower.contains('sarki') &&
        !lower.contains('ekranimda') &&
        !lower.contains('pil') &&
        !lower.contains('sarj') &&
        !lower.contains('haber') &&
        !lower.contains('hava durumu') &&
        !RegExp(r'^(bu ne|bu nedir)$').hasMatch(lowerBare);

    if (isKnowledgeQuestion || isTrKnowledgeQuestion) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'SORU İŞLENİYOR // SİNİR ÇEKİRDEĞİ';
      notifyListeners();

      final topic = trimmed
          .replaceAll(
            RegExp(
              r'^(what\s+is|what\s+are|what\x27s|who\s+is|who\s+was|who\s+were|why\s+is|why\s+do|why\s+does|why\s+are|how\s+does|how\s+do|how\s+can|how\s+to|explain|tell\s+me\s+about|describe|define|can\s+you\s+explain|what\s+do\s+you\s+know\s+about)\s+',
              caseSensitive: false,
            ),
            '',
          )
          .replaceAll(RegExp(r'[?.,!]+$'), '')
          .replaceFirst(
            RegExp(
              r"\s*(?:nedir|kimdir|ne\s+demek(?:tir)?|nas[ıi]l\s+[çc]al[ıi][şs][ıi]r|nas[ıi]l\s+yap[ıi]l[ıi]r|hakk[ıi]nda\s+(?:bilgi\s+ver|ne\s+biliyorsun)|anlat(?:[ıi]r\s+m[ıi]s[ıi]n)?|a[çc][ıi]kla(?:r\s+m[ıi]s[ıi]n)?)$",
              caseSensitive: false,
            ),
            '',
          )
          .replaceFirst(RegExp(r'^bana\s+', caseSensitive: false), '')
          .trim();

      // 1. Instantly speak a warm, personalized acknowledgment
      final ack = PersonalityService.instance.getQuestionAck(trimmed);
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();

      // Concurrently speak acknowledgment and fetch multi-source web/encyclopedic records
      final speakAckFuture = _voice.speak(ack);
      final searchFuture = JarvisToolsService.instance.searchWeb(topic.isNotEmpty ? topic : trimmed);
      final searchResult = await searchFuture;

      _phase = JarvisPhase.thinking;
      _statusMessage = 'AÇIKLAMA HAZIRLANIYOR';
      notifyListeners();

      final answerFuture = searchResult.trim().isNotEmpty
          ? _ai.answerWithToolResult(
              userQuestion: trimmed,
              toolResult: searchResult,
              history: _dialogHistory,
            )
          : _ai.chat(
              message: trimmed,
              history: _dialogHistory,
            );

      await speakAckFuture;
      final answer = await answerFuture;

      _lastJarvisSpeech = answer;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'AÇIKLAMA TAMAMLANDI';
      notifyListeners();
      await _voice.speak(answer);

      // Record in conversational history and memory
      _dialogHistory.add({'role': 'user', 'content': trimmed});
      _dialogHistory.add({'role': 'assistant', 'content': answer});
      if (_dialogHistory.length > 10) _dialogHistory.removeRange(0, 2);
      unawaited(ConversationalMemoryService.instance.recordTurn(trimmed, answer));
      unawaited(CoreServices.instance.onTurn(trimmed, answer));

      // Immediate hands-free follow-up continuous listening
      await _startFollowUpListening();
      return;
    }

    // 5. Fast Self-Evolving Workflow Engine match (Hermes Agent Pattern)
    if (SettingsService.instance.jarvisWorkflowsEnabled) {
      final matchedWf = WorkflowService.instance.findMatch(trimmed);
      if (matchedWf != null) {
        _phase = JarvisPhase.thinking;
        _statusMessage = 'İŞLENİYOR // BAŞLATILIYOR: ${_trUpper(matchedWf.name)}';
        notifyListeners();

        // 1. Execute hardware changes (volume, brightness, torch)
        await WorkflowService.instance.executeWorkflow(matchedWf);

        // 2. Deliver completion with caring follow-up
        _phase = JarvisPhase.speaking;
        _lastJarvisSpeech = matchedWf.spokenConfirmation;
        _statusMessage = '${_trUpper(matchedWf.name)} AKTİF';
        notifyListeners();
        await _voice.speak(matchedWf.spokenConfirmation);
        await _startFollowUpListening();
        return;
      }
    }

    // 5. Fast system diagnostic check
    if (lower == 'status' ||
        lower == 'system status' ||
        lower == 'diagnostics' ||
        lower == 'systems check' ||
        const ['durum', 'sistem durumu', 'sistem kontrolu', 'sistemleri kontrol et', 'teshis', 'tani']
            .contains(lowerBare)) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'İŞLENİYOR // SİSTEM TARAMASI';
      notifyListeners();

      final summary = await JarvisToolsService.instance.getSystemDiagnostics();
      final delivery = '$summary Size başka nasıl yardımcı olabilirim efendim?';
      _lastJarvisSpeech = delivery;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'SİSTEMLER NORMAL';
      notifyListeners();
      await _voice.speak(delivery);
      await _startFollowUpListening();
      return;
    }

    // 6. Fast Battery Check
    if (lower == 'battery' ||
        lower == 'battery level' ||
        lower == 'battery percentage' ||
        lower.contains('how much battery') ||
        lower.contains('battery status') ||
        const ['pil', 'sarj', 'pil seviyesi', 'pil durumu', 'sarj durumu', 'sarj seviyesi'].contains(lowerBare) ||
        RegExp(r'\b(sarjim|pilim|sarj|pil) (kac|ne kadar|yuzde kac)').hasMatch(lower) ||
        lower.contains('ne kadar sarj') ||
        lower.contains('kac sarj')) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'İŞLENİYOR // PİL DURUMU';
      notifyListeners();

      final battery = await JarvisToolsService.instance.getBatteryStatus();
      final level = battery['level'] as int;
      final isCharging = battery['isCharging'] as bool;
      final reply = level >= 0
          ? 'Piliniz şu an yüzde $level, ${isCharging ? 'şarj oluyor' : 'normal şekilde kullanılıyor'} efendim. İşleriniz için yeterli gücümüz var. Başka bir şeye ihtiyacınız var mı efendim?'
          : 'Pil bilgisine şu an ulaşılamıyor efendim. Sizin için kontrol edebileceğim başka bir şey var mı?';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // 7. Fast Torch / Flashlight Check
    // Turkish: "feneri aç", "el fenerini aç/kapat", "flaşı yak", "feneri söndür"
    final trTorch = RegExp(r'\b(fener|el fener|flas)').hasMatch(lower);
    final trTorchOff = trTorch && RegExp(r'\b(kapat|kapa|sondur)').hasMatch(lower);
    final trTorchOn = trTorch && !trTorchOff && RegExp(r'\b(ac|acar misin|acsana|yak|yakar misin|calistir)\b').hasMatch(lower);
    if (lower.contains('flashlight on') ||
        lower.contains('torch on') ||
        lower.contains('turn on flashlight') ||
        lower.contains('turn on the torch') ||
        trTorchOn) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'İŞLENİYOR // FENER AÇILIYOR';
      notifyListeners();

      await JarvisToolsService.instance.setTorch(true);
      const delivery = 'El feneri açık efendim. Kapatmamı istediğinizde söyleyin.';
      _lastJarvisSpeech = delivery;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'FENER AÇIK';
      notifyListeners();
      await _voice.speak(delivery);
      await _startFollowUpListening();
      return;
    }
    if (lower.contains('flashlight off') ||
        lower.contains('torch off') ||
        lower.contains('turn off flashlight') ||
        lower.contains('turn off the torch') ||
        trTorchOff) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'İŞLENİYOR // FENER KAPATILIYOR';
      notifyListeners();

      await JarvisToolsService.instance.setTorch(false);
      const delivery = 'El feneri kapatıldı efendim. Sizin için yapabileceğim başka bir şey var mı?';
      _lastJarvisSpeech = delivery;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'FENER KAPALI';
      notifyListeners();
      await _voice.speak(delivery);
      await _startFollowUpListening();
      return;
    }

    // 8. Fast Date / Time Check
    if (lower.contains('what time is it') ||
        lower == 'time' ||
        lower == 'current time' ||
        lower.contains('what is the date') ||
        lower == 'date' ||
        lower.contains('what day is it') ||
        RegExp(r'\bsaat (kac|ne)\b').hasMatch(lower) ||
        const ['saat', 'tarih', 'bugunun tarihi'].contains(lowerBare) ||
        lower.contains('bugun gunlerden ne') ||
        lower.contains('hangi gundeyiz') ||
        lower.contains('bugun ayin kaci') ||
        lower.contains('tarih ne') ||
        lower.contains('bugun ne gunu')) {
      final dt = JarvisToolsService.instance.getCurrentDateTime();
      final reply = 'Şu an $dt efendim. Size başka nasıl yardımcı olabilirim?';
      _lastJarvisSpeech = reply;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'TARİH VE SAAT';
      notifyListeners();
      await _voice.speak(reply);
      await _startFollowUpListening();
      return;
    }

    // 9. Fast Direct System Control Filters
    // Turkish: "sesi aç/artır/yükselt", "sesi kıs/azalt", "sessize al", "ekran görüntüsü al"
    if (lower.contains('volume up') ||
        lower.contains('louder') ||
        lower.contains('increase volume') ||
        RegExp(r'\bses(i|ini)?\s+(biraz\s+)?(ac|artir|arttir|yukselt|yukari)').hasMatch(lower) ||
        lower.contains('daha yuksek ses') ||
        lower.contains('ses seviyesini artir')) {
      await _handleSystemCommand('volume_up', PersonalityService.instance.getSystemAck('volume_up'));
      return;
    }
    if (lower.contains('volume down') ||
        lower.contains('quieter') ||
        lower.contains('lower volume') ||
        RegExp(r'\bses(i|ini)?\s+(biraz\s+)?(kis|azalt|dusur|alcalt|asagi)').hasMatch(lower) ||
        lower.contains('daha sessiz') ||
        lower.contains('ses seviyesini azalt')) {
      await _handleSystemCommand('volume_down', PersonalityService.instance.getSystemAck('volume_down'));
      return;
    }
    final trUnmute = lower.contains('sessizden cik') ||
        lower.contains('sessiz modu kapat') ||
        lower.contains('sessizi kapat') ||
        lower.contains('sesi geri ac') ||
        lower.contains('sesi geri getir');
    if (!trUnmute &&
        (lower == 'mute' ||
            lower == 'silence' ||
            lower.contains('mute sound') ||
            lower.contains('sessize al') ||
            (lower.contains('sessiz mod') && RegExp(r'\b(ac|etkinlestir|gec)\b').hasMatch(lower)) ||
            RegExp(r'\bses(i|ini)?\s+(kapat|kes)').hasMatch(lower) ||
            const ['sessiz', 'sessiz mod', 'sustur', 'sessize'].contains(lowerBare))) {
      await _handleSystemCommand('mute', PersonalityService.instance.getSystemAck('mute'));
      return;
    }
    if (lower == 'unmute' || lower.contains('unmute sound') || trUnmute) {
      await _handleSystemCommand('unmute', PersonalityService.instance.getSystemAck('unmute'));
      return;
    }
    if (lower.contains('screenshot') ||
        lower.contains('screen shot') ||
        lower.contains('capture screen') ||
        lower.contains('ekran goruntusu') ||
        lower.contains('ekran resmi') ||
        lower.contains('ekrani kaydet') ||
        lowerBare == 'ss al') {
      await _handleSystemCommand('screenshot', PersonalityService.instance.getSystemAck('screenshot'));
      return;
    }
    // Turkish brightness: "parlaklığı artır / azalt"
    if (RegExp(r'\bparlakli\w*\s+(biraz\s+)?(artir|arttir|yukselt|ac)\b').hasMatch(lower) ||
        lower.contains('ekrani aydinlat')) {
      await _handleSystemCommand('brightness_up', 'Parlaklığı artırıyorum efendim.');
      return;
    }
    if (RegExp(r'\bparlakli\w*\s+(biraz\s+)?(azalt|kis|dusur)\b').hasMatch(lower) ||
        lower.contains('ekrani karart')) {
      await _handleSystemCommand('brightness_down', 'Parlaklığı azaltıyorum efendim.');
      return;
    }
    if (lower == 'home' ||
        lower == 'go home' ||
        lower == 'home screen' ||
        const ['ana ekran', 'ana ekrana don', 'ana ekrana git', 'ana sayfaya don', 'ana menu'].contains(lowerBare)) {
      await _handleSystemCommand('home', PersonalityService.instance.getSystemAck('home'));
      return;
    }
    if (lower == 'back' || lower == 'go back' || const ['geri', 'geri don', 'geri git'].contains(lowerBare)) {
      await _handleSystemCommand('back', PersonalityService.instance.getSystemAck('back'));
      return;
    }

    // 10. Fast Contact Call Filter
    // Turkish (verb-last): "annemi ara", "Ahmet'i ara", "babamı arar mısın"
    String? trCallName;
    final trCall = RegExp(
      r"^(.+?)\s+(?:telefonla\s+)?(?:ara|arar\s+m[ıi]s[ıi]n|arasana|ara\s+l[üu]tfen)[\s.!?]*$",
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (trCall != null && !lower.contains('ekran')) {
      final raw = trCall.group(1)!.trim();
      final f = _trFold(raw);
      // "internette X ara" / "Google'da X ara" are web searches, not calls.
      final looksLikeSearch = RegExp(r"\b(internet|google|web|youtube|wikipedia|vikipedi)").hasMatch(f) ||
          RegExp(r"['’](da|de|ta|te)\b").hasMatch(f) ||
          raw.split(RegExp(r'\s+')).length > 3;
      if (!looksLikeSearch) trCallName = _trTarget(raw);
    }
    if ((lower.startsWith('call ') && !lower.contains('screen')) || (trCallName != null && trCallName.isNotEmpty)) {
      final name = trCallName ?? trimmed.substring(5).trim();
      if (name.isNotEmpty) {
        final ack = '$name kişisini arıyorum efendim, bir saniye.';
        _phase = JarvisPhase.speaking;
        _lastJarvisSpeech = ack;
        _statusMessage = 'ARANIYOR // ${_trUpper(name)}';
        notifyListeners();
        await _voice.speak(ack);

        final reply = await JarvisToolsService.instance.callContact(name);
        _lastJarvisSpeech = reply;
        notifyListeners();
        await _voice.speak(reply);
        if (_shouldListenContinuously) _standDown();
        return;
      }
    }

    // 11. Fast Live Breaking News Filter
    final isNews = lower.contains('news') ||
        lower.contains('headline') ||
        lower.contains('what happened today') ||
        lower.contains('breaking news') ||
        lower.contains('give me news') ||
        lower.contains('current news') ||
        lower.contains('what is the news') ||
        lower.contains('what is happening in the world') ||
        lower.contains('latest news') ||
        lower.contains('haber') ||
        lower.contains('manset') ||
        lower.contains('basliklar') ||
        lower.contains('bugun ne oldu') ||
        lower.contains('son dakika') ||
        lower.contains('dunyada neler oluyor') ||
        lower.contains('gundemde ne var');

    if (isNews) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'HABER BAŞLIKLARI TOPLANIYOR';
      notifyListeners();

      // Extract topic if specified (Turkish words map to the English topic keys)
      String? topic;
      const trTopics = {
        'teknoloji': 'technology',
        'yapay zeka': 'ai',
        'spor': 'sports',
        'futbol': 'football',
        'kriket': 'cricket',
        'ekonomi': 'business',
        'is dunyasi': 'business',
        'finans': 'business',
        'kripto': 'crypto',
        'dunya': 'world',
        'bilim': 'science',
        'siyaset': 'politics',
        'politika': 'politics',
        'uzay': 'space',
      };
      for (final entry in trTopics.entries) {
        if (lower.contains(entry.key)) {
          topic = entry.value;
          break;
        }
      }
      if (topic == null) for (final kw in [
        'tech',
        'technology',
        'sports',
        'cricket',
        'football',
        'business',
        'crypto',
        'world',
        'science',
        'politics',
        'ai',
        'space',
      ]) {
        if (lower.contains(kw)) {
          topic = kw;
          break;
        }
      }

      // 1. Instantly speak a warm, personalized, non-repetitive British acknowledgment!
      final ack = PersonalityService.instance.getNewsAck(topic);
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();

      // Concurrently speak acknowledgment and fetch live multi-feed news in background
      final speakAckFuture = _voice.speak(ack);
      final newsDataFuture = JarvisToolsService.instance.getLiveNews(topic);

      final newsData = await newsDataFuture;

      _phase = JarvisPhase.thinking;
      _statusMessage = 'HABER ÖZETİ HAZIRLANIYOR';
      notifyListeners();

      final answerFuture = _ai.answerWithToolResult(
        userQuestion: trimmed,
        toolResult: newsData,
        history: _dialogHistory,
      );

      // Ensure initial acknowledgment finishes speaking before delivering final briefing
      await speakAckFuture;
      final answer = await answerFuture;

      // 2. Spoken reply to question
      _lastJarvisSpeech = answer;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'HABER ÖZETİ YAYINDA';
      notifyListeners();
      await _voice.speak(answer);

      await _startFollowUpListening();
      return;
    }

    // 11b. Fast Live Web Search & Real-Time Information Filter
    // Turkish: "internette X ara", "Google'da X ara", "X'i araştır", "webde X ara"
    final isTrWebSearch = RegExp(r'\b(arastir|arastirir misin)$').hasMatch(lowerBare) ||
        (RegExp(r'\b(ara|arar misin|bul|bulur musun)$').hasMatch(lowerBare) &&
            RegExp(r"\b(internet|google|web)").hasMatch(lower)) ||
        lower.startsWith('internette ara') ||
        lower.startsWith('webde ara');
    final isWebSearch = isTrWebSearch ||
        lower.startsWith('search ') ||
        lower.startsWith('search for ') ||
        lower.startsWith('look up ') ||
        lower.startsWith('google ') ||
        lower.startsWith('find out ') ||
        lower.startsWith('tell me about ') ||
        lower.startsWith('check online ') ||
        lower.startsWith('who is ') ||
        lower.startsWith('what is ') ||
        lower.startsWith('where is ') ||
        lower.startsWith('how much is ') ||
        lower.contains('search the web') ||
        lower.contains('search online');

    if (isWebSearch) {
      _phase = JarvisPhase.thinking;
      _statusMessage = 'WEB ARAMASI BAŞLATILIYOR';
      notifyListeners();

      final query = trimmed
          .replaceAll(
            RegExp(
              r'^(search\s+for|search\s+the\s+web\s+for|search\s+online\s+for|search|look\s+up|google|find\s+out|tell\s+me\s+about|check\s+online\s+for)\s+',
              caseSensitive: false,
            ),
            '',
          )
          // Turkish cleanup: "internette", "Google'da", "webde" and the trailing verb
          .replaceAll(RegExp(r"(?:^|\s)(?:internette|internetten|google['’]?(?:da|dan)|web['’]?(?:de|den))(?=\s|$)", caseSensitive: false), ' ')
          .replaceFirst(
              RegExp(r"\s*(?:ara|arar\s+m[ıi]s[ıi]n|ara[şs]t[ıi]r|ara[şs]t[ıi]r[ıi]r\s+m[ıi]s[ıi]n|bul|bulur\s+musun)[\s.!?]*$",
                  caseSensitive: false),
              '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      // 1. Instantly speak dynamic, personalized acknowledgment
      final ack = PersonalityService.instance.getWebSearchAck(query);
      _lastJarvisSpeech = ack;
      _phase = JarvisPhase.speaking;
      notifyListeners();

      // Concurrently speak acknowledgment and execute multi-source search in background
      final speakAckFuture = _voice.speak(ack);
      final searchFuture = JarvisToolsService.instance.searchWeb(query.isNotEmpty ? query : trimmed);

      final searchResult = await searchFuture;

      _phase = JarvisPhase.thinking;
      _statusMessage = 'WEB SONUÇLARI DERLENİYOR';
      notifyListeners();

      final answerFuture = _ai.answerWithToolResult(
        userQuestion: trimmed,
        toolResult: searchResult,
        history: _dialogHistory,
      );

      await speakAckFuture;
      final answer = await answerFuture;

      _lastJarvisSpeech = answer;
      _phase = JarvisPhase.speaking;
      _statusMessage = 'WEB SONUÇLARI HAZIR';
      notifyListeners();
      await _voice.speak(answer);

      await _startFollowUpListening();
      return;
    }

    // 12. Full AI Intent Interpretation via AiService
    // Turkish reminders, to-dos and notes ("saat beşte hatırlat", "yapılacaklara
    // yumurta ekle", "not al ...") are routed directly without a model call.
    final trFastType = _trFastIntentType(lower, lowerBare);
    JarvisIntent intent;
    if (trFastType != null) {
      intent = JarvisIntent(type: trFastType, spoken: 'Tamam efendim.');
    } else {
      try {
        intent = await _ai.interpretJarvisCommand(
          speech: trimmed,
          history: _dialogHistory,
        );
      } catch (_) {
        intent = JarvisIntent.fallback(trimmed);
      }
    }

    // Save short-term dialog context
    _dialogHistory.add({'role': 'user', 'content': trimmed});
    _dialogHistory.add({'role': 'assistant', 'content': intent.spoken});
    if (_dialogHistory.length > 10) {
      _dialogHistory.removeRange(0, 2);
    }

    switch (intent.type) {
      case JarvisIntentType.news:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'HABER BAŞLIKLARI TOPLANIYOR';
        notifyListeners();

        final ack = PersonalityService.instance.getNewsAck(intent.toolArg);
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        notifyListeners();

        final speakAckFuture = _voice.speak(ack);
        final newsFuture = JarvisToolsService.instance.getLiveNews(intent.toolArg);
        final newsData = await newsFuture;

        _phase = JarvisPhase.thinking;
        _statusMessage = 'HABER ÖZETİ HAZIRLANIYOR';
        notifyListeners();

        final answerFuture = _ai.answerWithToolResult(
          userQuestion: trimmed,
          toolResult: newsData,
          history: _dialogHistory,
        );

        await speakAckFuture;
        final answer = await answerFuture;

        _lastJarvisSpeech = answer;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'HABER ÖZETİ YAYINDA';
        notifyListeners();
        await _voice.speak(answer);
        break;

      case JarvisIntentType.workflow:
        final rawArg = _trFold(intent.toolArg ?? trimmed);
        // Check for Sentry Protocol / Sentry Mode within workflow intent
        if (rawArg.contains('sentry') ||
            rawArg.contains('watchdog') ||
            rawArg.contains('nobetci') ||
            rawArg.contains('bekci')) {
          final isDisarm = rawArg.contains('disarm') ||
              rawArg.contains('deactivat') ||
              rawArg.contains('stop') ||
              rawArg.contains('cancel') ||
              rawArg.contains('stand down') ||
              RegExp(r'\b(kapat|durdur|devre disi|iptal)').hasMatch(rawArg);
          if (isDisarm) {
            _statusMessage = 'NÖBETÇİ PROTOKOLÜ // DEVRE DIŞI BIRAKILIYOR';
            notifyListeners();
            await SentryService.instance.disarmSentry();
          } else {
            _statusMessage = 'NÖBETÇİ PROTOKOLÜ // BEKÇİ DEVREYE ALINIYOR';
            notifyListeners();
            await SentryService.instance.armSentry();
          }
          break;
        }

        final ack = intent.spoken.isNotEmpty
            ? intent.spoken
            : 'Hemen efendim. Ayarlarınızı şimdi düzenliyorum.';
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'İŞ AKIŞI PROTOKOLÜ AYARLANIYOR';
        notifyListeners();

        // 1. Speak courteous acknowledgment completely
        await _voice.speak(ack);

        // 2. Execute workflow
        _phase = JarvisPhase.executing;
        notifyListeners();

        final match = WorkflowService.instance.findMatch(intent.toolArg ?? trimmed) ??
            WorkflowService.instance.findMatch(trimmed);

        if (match != null) {
          await WorkflowService.instance.executeWorkflow(match);
          _lastJarvisSpeech = match.spokenConfirmation;
          _phase = JarvisPhase.speaking;
          _statusMessage = '${_trUpper(match.name)} AKTİF';
          notifyListeners();
          await _voice.speak(match.spokenConfirmation);
        } else {
          const fallback = 'Tüm ayarlar sizin için düzenlendi efendim. Başka bir şeye ihtiyacınız olursa söyleyin.';
          _lastJarvisSpeech = fallback;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'PROTOKOL AKTİF';
          notifyListeners();
          await _voice.speak(fallback);
        }
        break;

      case JarvisIntentType.webSearch:
        final query = intent.toolArg ?? trimmed;
        final ack = PersonalityService.instance.getWebSearchAck(query);
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'CANLI WEB KAYITLARI ARANIYOR';
        notifyListeners();

        final speakAckFuture = _voice.speak(ack);
        final searchFuture = JarvisToolsService.instance.searchWeb(query);
        final searchResult = await searchFuture;

        _phase = JarvisPhase.thinking;
        _statusMessage = 'WEB SONUÇLARI DERLENİYOR';
        notifyListeners();

        final answerFuture = _ai.answerWithToolResult(
          userQuestion: trimmed,
          toolResult: searchResult,
          history: _dialogHistory,
        );

        await speakAckFuture;
        final answer = await answerFuture;

        _lastJarvisSpeech = answer;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'WEB SONUÇLARI HAZIR';
        notifyListeners();
        await _voice.speak(answer);
        break;

      case JarvisIntentType.weather:
        final loc = intent.toolArg ?? '';
        final ack = PersonalityService.instance.getWeatherAck(loc);
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'HAVA DURUMU BİLGİSİ';
        notifyListeners();

        final speakAckFuture = _voice.speak(ack);
        final weatherFuture = JarvisToolsService.instance.getWeather(loc);
        final weatherResult = await weatherFuture;

        _phase = JarvisPhase.thinking;
        _statusMessage = 'HAVA DURUMU RAPORU HAZIRLANIYOR';
        notifyListeners();

        final answerFuture = _ai.answerWithToolResult(
          userQuestion: trimmed,
          toolResult: weatherResult,
          history: _dialogHistory,
        );

        await speakAckFuture;
        final answer = await answerFuture;

        _lastJarvisSpeech = answer;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'HAVA DURUMU RAPORU TAMAMLANDI';
        notifyListeners();
        await _voice.speak(answer);
        break;

      case JarvisIntentType.battery:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'İŞLENİYOR // PİL DURUMU';
        notifyListeners();

        final battery =
            await JarvisToolsService.instance.getBatteryStatus();
        final level = battery['level'] as int;
        final isCharging = battery['isCharging'] as bool;
        final battReply = level >= 0
            ? 'Piliniz şu an yüzde $level, ${isCharging ? 'şarj oluyor' : 'normal şekilde kullanılıyor'} efendim. Bol miktarda gücümüz var. Başka bir şeye ihtiyacınız var mı efendim?'
            : 'Pil seviyesi bilgisine şu an ulaşılamıyor efendim. Kontrol edebileceğim başka bir şey var mı?';

        _lastJarvisSpeech = battReply;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(battReply);
        break;

      case JarvisIntentType.datetime:
        _phase = JarvisPhase.speaking;
        _statusMessage = 'TARİH VE SAAT';
        notifyListeners();

        final dt = JarvisToolsService.instance.getCurrentDateTime();
        final reply = 'Şu an $dt efendim. Bugün size başka nasıl hizmet edebilirim?';
        _lastJarvisSpeech = reply;
        notifyListeners();
        await _voice.speak(reply);
        break;

      case JarvisIntentType.torch:
        final on = intent.toolArg == 'on';
        _phase = JarvisPhase.thinking;
        _statusMessage = on ? 'İŞLENİYOR // FENER AÇILIYOR' : 'İŞLENİYOR // FENER KAPATILIYOR';
        notifyListeners();

        await JarvisToolsService.instance.setTorch(on);
        final reply = on
            ? 'El feneri açık efendim. Kapatmamı istediğinizde söyleyin.'
            : 'El feneri kapatıldı efendim. Sizin için yapabileceğim başka bir şey var mı?';
        _lastJarvisSpeech = reply;
        _phase = JarvisPhase.speaking;
        _statusMessage = on ? 'FENER AÇIK' : 'FENER KAPALI';
        notifyListeners();
        await _voice.speak(reply);
        break;

      case JarvisIntentType.routine:
        final isMorning = (intent.toolArg ?? '').toLowerCase() == 'morning' ||
            lower.contains('morning') ||
            lower.contains('sabah') ||
            lower.contains('gunaydin');
        _phase = JarvisPhase.thinking;
        _statusMessage = isMorning ? 'İŞLENİYOR // SABAH ÖZETİ' : 'İŞLENİYOR // GECE PROTOKOLÜ';
        notifyListeners();

        final briefing = isMorning
            ? await RoutineAutomationService.instance.executeMorningRoutine()
            : await RoutineAutomationService.instance.executeEveningRoutine();

        _lastJarvisSpeech = briefing;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(briefing);
        break;

      case JarvisIntentType.finance:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'İŞLENİYOR // FİNANS BİLGİSİ';
        notifyListeners();

        final quote = await FinanceTrackingService.instance.getQuoteForQuery(trimmed);
        _lastJarvisSpeech = quote;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(quote);
        break;

      case JarvisIntentType.sports:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'İŞLENİYOR // SPOR FİKSTÜRÜ';
        notifyListeners();

        final update = await SportsService.instance.getSportsUpdate(trimmed);
        _lastJarvisSpeech = update;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(update);
        break;

      case JarvisIntentType.todo:
        final lowerTodo = trimmed.toLowerCase();
        // Turkish: "yapılacaklara yumurta ekle", "yapılacaklar listeme süt ekle", "görev ekle: fatura öde"
        final isTrAdd = RegExp(r'\bekle').hasMatch(lower);
        if (lowerTodo.startsWith('add ') ||
            lowerTodo.contains('add task') ||
            lowerTodo.contains('add to') ||
            isTrAdd) {
          var taskText = trimmed
              .replaceFirst(RegExp(r'^(add\s+to\s+(my\s+)?(todo|to-do)(\s+list)?|add\s+task|add)\s+', caseSensitive: false), '')
              .trim();
          if (isTrAdd) {
            taskText = taskText
                .replaceAll(
                  RegExp(
                    r"(?:^|\s)(?:yap[ıi]lacaklar(?:[ıi]ma|[ıi]m[ae]|a|[ıi]n[ae]|\s+listeme|\s+listesine)?|listeme|listesine|listeye|g[öo]revlere|g[öo]revlerime|g[öo]rev(?:\s+olarak)?|ekle(?:r\s+m[ıi]s[ıi]n|yin|sene)?|l[üu]tfen|olarak)(?=\s|$|[:.,!?])",
                    caseSensitive: false,
                  ),
                  ' ',
                )
                .replaceAll(RegExp(r'^[\s:,.-]+|[\s:,.!?-]+$'), '')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim();
          }
          if (taskText.isEmpty) taskText = 'Görevi gözden geçir';
          await TodoService.instance.addTask(taskText);
          final reply = '"$taskText" yapılacaklar listenize eklendi efendim. Başka bir şey var mı?';
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'GÖREV KAYDEDİLDİ';
          notifyListeners();
          await _voice.speak(reply);
        } else {
          final reply = TodoService.instance.getPendingTasksSpoken();
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'YAPILACAKLAR LİSTESİ';
          notifyListeners();
          await _voice.speak(reply);
        }
        break;

      case JarvisIntentType.notes:
        final lowerNote = trimmed.toLowerCase();
        // Turkish: "not al: ...", "şunu not et ...", "bir not yaz ...", "... diye not al"
        final isTrNote = RegExp(r'^(sunu |bir )?not (al|et|yaz|tut)\b').hasMatch(lower) ||
            RegExp(r'\bnot (al|et|yaz|tut)$').hasMatch(lowerBare);
        if (lowerNote.startsWith('take a note') ||
            lowerNote.startsWith('note down') ||
            lowerNote.startsWith('write a note') ||
            isTrNote) {
          var noteContent = trimmed
              .replaceFirst(RegExp(r'^(take\s+a\s+note(\s+that)?|note\s+down|write\s+a\s+note(\s+that)?)\s*[:\s]*', caseSensitive: false), '')
              .trim();
          if (isTrNote) {
            noteContent = noteContent
                .replaceFirst(
                    RegExp(r'^(?:[şs]unu\s+|bir\s+)?not\s+(?:al|et|yaz|tut)(?:\s+ki)?\s*[:,]?\s*', caseSensitive: false), '')
                .replaceFirst(
                    RegExp(r'\s*(?:diye\s+)?(?:bir\s+)?not\s+(?:al|et|yaz|tut)[\s.!?]*$', caseSensitive: false), '')
                .replaceFirst(RegExp(r'^[şs]unu\s+', caseSensitive: false), '')
                .trim();
          }
          if (noteContent.isEmpty) noteContent = 'Kişisel Not';
          await NotesKnowledgeService.instance.addNote(
            title: 'Sesli Not ${DateTime.now().day}.${DateTime.now().month}',
            content: noteContent,
          );
          final reply = 'Not kişisel bilgi bankanıza kaydedildi efendim: "$noteContent".';
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'NOT KAYDEDİLDİ';
          notifyListeners();
          await _voice.speak(reply);
        } else {
          final reply = NotesKnowledgeService.instance.searchNotesSpoken(trimmed);
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'NOTLAR GETİRİLİYOR';
          notifyListeners();
          await _voice.speak(reply);
        }
        break;

      case JarvisIntentType.calendar:
        final lowerCal = trimmed.toLowerCase();
        // Turkish: "saat beşte toplantıyı hatırlat", "bana 10 dakika sonra ilacı hatırlat"
        final isTrReminder = lower.contains('hatirlat') &&
            !RegExp(r'(hatirlaticilarim|hatirlatmalarim|hatirlaticilari|goster|listele|neler var|ne var)').hasMatch(lower);
        if (lowerCal.startsWith('remind me to ') || lowerCal.startsWith('set a reminder for ') || isTrReminder) {
          var reminderText = trimmed
              .replaceFirst(RegExp(r'^(remind\s+me\s+to|set\s+a\s+reminder\s+for)\s+', caseSensitive: false), '')
              .trim();
          DateTime when = DateTime.now().add(const Duration(hours: 1));
          if (isTrReminder) {
            when = _parseTurkishTime(lower) ?? when;
            reminderText = reminderText
                .replaceFirst(
                    RegExp(r'^(?:bana\s+)?(?:hat[ıi]rlat[ıi]c[ıi]\s+(?:kur|ekle|olu[şs]tur)\s*[:,]?\s*)', caseSensitive: false), '')
                .replaceFirst(
                    RegExp(r'\s*(?:bunu\s+)?hat[ıi]rlat(?:[ıi]r\s+m[ıi]s[ıi]n|sana|\s+l[üu]tfen)?[\s.!?]*$', caseSensitive: false), '')
                .replaceAll(RegExp(r'(?:^|\s)bana(?=\s|$)', caseSensitive: false), ' ')
                .replaceAll(
                    RegExp(r"(?:^|\s)saat\s+(?:on\s+)?[^\s]+(?:\s+bu[çc]uk(?:ta)?)?(?=\s|$)", caseSensitive: false), ' ')
                .replaceAll(
                    RegExp(r"(?:^|\s)(?:\d+|bir|iki|üç|uc|dört|dort|beş|bes|on|on\s+beş|yirmi|otuz|yarım|yarim)\s+(?:dakika|saat)\s+sonra(?=\s|$)",
                        caseSensitive: false),
                    ' ')
                .replaceAll(
                    RegExp(r"(?:^|\s)(?:akşam|aksam|sabah|gece|öğlen|öğleden\s+sonra)\s+[^\s]+?(?:de|da|te|ta)(?=\s|$)",
                        caseSensitive: false),
                    ' ')
                .replaceAll(RegExp(r'(?:^|\s)yar[ıi]n(?=\s|$)', caseSensitive: false), ' ')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim();
            if (reminderText.isEmpty) reminderText = 'Hatırlatma';
          }
          await CalendarReminderService.instance.addItem(
            title: reminderText,
            dateTime: when,
            isReminder: true,
          );
          final hh = when.hour.toString().padLeft(2, '0');
          final mm = when.minute.toString().padLeft(2, '0');
          final now = DateTime.now();
          final dayWord = (when.day != now.day || when.month != now.month) ? 'yarın ' : '';
          final reply = '"$reminderText" hatırlatıcısını ${dayWord}saat $hh:$mm için kurdum efendim.';
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'HATIRLATICI KURULDU';
          notifyListeners();
          await _voice.speak(reply);
        } else {
          final reply = CalendarReminderService.instance.getTodayBriefingSpoken();
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'TAKVİM PROGRAMI';
          notifyListeners();
          await _voice.speak(reply);
        }
        break;

      case JarvisIntentType.email:
        final lowerEmail = trimmed.toLowerCase();
        final isInboxCheck = lowerEmail.contains('read') ||
            lowerEmail.contains('check') ||
            lowerEmail.contains('inbox') ||
            lowerEmail.contains('what are') ||
            lowerEmail.contains('new') ||
            lowerEmail.contains('recent') ||
            RegExp(r'\b(oku|okur musun|yeni|neler var|var mi)\b|\bkontrol|gelen kutu|son (e-?posta|mail)').hasMatch(lower);

        String emailReply;
        if (isInboxCheck) {
          emailReply = await InboxService.instance.getEmailSummary();
        } else {
          final triage = await EmailTriageService.instance.triageEmail(trimmed);
          emailReply = '${triage.summary} Öncelik: ${_priorityLabel(triage.priority.name)}. Sizin için bir yanıt taslağı açmamı ister misiniz efendim?';
        }

        _lastJarvisSpeech = emailReply;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'E-POSTA KUTUSU İŞLENDİ';
        notifyListeners();
        await _voice.speak(emailReply);
        break;

      case JarvisIntentType.message:
        final lowerMsg = trimmed.toLowerCase();
        final isSmsCheck = lowerMsg.contains('read') ||
            lowerMsg.contains('check') ||
            lowerMsg.contains('inbox') ||
            lowerMsg.contains('what are') ||
            lowerMsg.contains('recent message') ||
            lowerMsg.contains('new message') ||
            lowerMsg.contains('read my sms') ||
            RegExp(r'\b(oku|okur musun|neler var)\b|\bkontrol|gelen kutu|yeni mesaj|son mesaj').hasMatch(lower);

        if (isSmsCheck) {
          final smsReply = await InboxService.instance.getSmsSummary();
          _lastJarvisSpeech = smsReply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'SMS KUTUSU İŞLENDİ';
          notifyListeners();
          await _voice.speak(smsReply);
        } else {
          // Eski hata: alıcı boş bırakılıyor ve cevap beklenmeden WhatsApp
          // açılıyordu. Artık taslak hazırlanır, alıcı sorulur ve gönderim
          // yalnızca açık onayla, doğrulanmış sohbette yapılır.
          final draftText = await MessageDraftingService.instance.draftMessageContent(prompt: trimmed);
          final viaComm = await JarvisCore.instance.run(
              'comm', () => CommService.instance.askRecipientFor(draftText));
          final reply = viaComm ??
              'Şu taslağı hazırladım: "$draftText". Kime göndermemi istediğini söylersen sohbeti açıp göstereyim.';
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          _statusMessage = 'MESAJ TASLAĞI HAZIR';
          notifyListeners();
          await _voice.speak(reply);
          await _startFollowUpListening();
        }
        break;

      case JarvisIntentType.vision:
        final isScreen = trimmed.toLowerCase().contains('screen') || lower.contains('ekran');
        final ack = isScreen
            ? 'Ekrandaki öğeleri tarıyorum efendim.'
            : 'Jarvis Göz optik sensörleri devrede efendim. Şimdi inceliyorum.';
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'OPTİK SENSÖRLER AKTİF';
        notifyListeners();
        await _voice.speak(ack);

        final analysis = isScreen
            ? await ProactiveAgentService.instance.analyzeCurrentScreen(userQuestion: trimmed)
            : (await VisionPerceptionService.instance.inspectOpticalSnapshot(customPrompt: trimmed)).spokenSummary;

        _lastJarvisSpeech = analysis;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'OPTİK TARAMA TAMAMLANDI';
        notifyListeners();
        await _voice.speak(analysis);
        break;

      case JarvisIntentType.smartHome:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'AKILLI EV // KOMUT GÖNDERİLİYOR';
        notifyListeners();

        final reply = await SmartHomeService.instance.handleVoiceCommand(trimmed);
        _lastJarvisSpeech = reply;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'AKILLI EV AKTİF';
        notifyListeners();
        await _voice.speak(reply);
        break;

      case JarvisIntentType.commute:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'İŞLENİYOR // YOL VE TRAFİK BİLGİSİ';
        notifyListeners();

        final commute = await CommuteTrafficService.instance.checkCommute(destination: intent.toolArg);
        _lastJarvisSpeech = commute.spokenSummary;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'YOL DURUMU RAPORU';
        notifyListeners();
        await _voice.speak(commute.spokenSummary);
        break;

      case JarvisIntentType.macro:
        final lowerMacro = trimmed.toLowerCase();
        if (lowerMacro.startsWith('stop recording') ||
            lowerMacro.startsWith('save macro') ||
            lower.startsWith('makroyu kaydet') ||
            lower.startsWith('kaydi durdur') ||
            lower.startsWith('kaydi bitir')) {
          final skill = await MacroRecorderService.instance.stopRecording();
          final reply = skill != null
              ? '"${skill.goal}" görevini ${skill.steps.length} adım olarak kaydettim.'
              : 'Kayıt durdu ama hiç adım yakalayamadım, boş şablon kaydetmedim.';
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          notifyListeners();
          await _voice.speak(reply);
        } else if (lowerMacro.startsWith('run macro') ||
            lowerMacro.startsWith('replay macro') ||
            lower.startsWith('makro calistir') ||
            lower.startsWith('makroyu calistir') ||
            lower.startsWith('makro oynat') ||
            (lower.contains(' makrosunu ') && RegExp(r'(calistir|oynat)$').hasMatch(lowerBare))) {
          final macroName = trimmed
              .replaceFirst(
                  RegExp(r'^((run|replay)\s+macro|makro(yu)?\s+[çc]al[ıi][şs]t[ıi]r|makro\s+oynat)\s+', caseSensitive: false),
                  '')
              .replaceFirst(
                  RegExp(r'\s+makrosunu\s+([çc]al[ıi][şs]t[ıi]r|oynat)[\s.!?]*$', caseSensitive: false), '')
              .trim();
          final match = await SkillMemoryService.instance.findMatch(macroName);
          if (match != null) {
            final reply = '"${match.goal}" makrosu yeniden oynatılıyor efendim.';
            _lastJarvisSpeech = reply;
            _phase = JarvisPhase.speaking;
            notifyListeners();
            await _voice.speak(reply);
            await MacroRecorderService.instance.replaySkill(match);
          } else {
            final reply = '"$macroName" ile eşleşen bir makro bulunamadı efendim.';
            _lastJarvisSpeech = reply;
            _phase = JarvisPhase.speaking;
            notifyListeners();
            await _voice.speak(reply);
          }
        } else {
          final goal = intent.toolArg ?? 'Özel Görev';
          final started = await MacroRecorderService.instance.startRecording(goal);
          final reply = started
              ? '"$goal" için kayıt başladı. Adımları yap, sonra "öğrenmeyi bitir" de.'
              : 'Kaydı başlatamadım; JARVIS erişilebilirlik hizmetinin açık olması gerekiyor.';
          _lastJarvisSpeech = reply;
          _phase = JarvisPhase.speaking;
          notifyListeners();
          await _voice.speak(reply);
        }
        break;

      case JarvisIntentType.airGestures:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'HAVA HAREKETLERİ SENSÖRLERİ';
        notifyListeners();
        final raw = _trFold(intent.toolArg ?? trimmed);
        final isOff = raw.contains('off') ||
            raw.contains('disable') ||
            raw.contains('deactivat') ||
            raw.contains('stop') ||
            RegExp(r'\b(kapat|durdur|devre disi)').hasMatch(raw);
        String gestureReply;
        if (isOff) {
          await AirGestureService.instance.stop();
          gestureReply = 'Iron Man dokunmasız hava hareketi sensörleri kapatıldı efendim.';
        } else {
          final armed = await AirGestureService.instance.start();
          gestureReply = !armed
              ? 'Bu telefonda yakınlık sensörüne ulaşamadım, hava hareketleri çalışmıyor.'
              : 'Dokunmasız hava hareketleri devrede efendim. Parça geçmek için ekranın üstünde elinizi sallayın, duraklatmak için avucunuzu tutun, anında ekran görüntüsü için iki kez sallayın.';
        }
        _lastJarvisSpeech = gestureReply;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(gestureReply);
        break;

      case JarvisIntentType.chargingTelemetry:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'ARK REAKTÖRÜ ŞARJ BİLGİSİ';
        notifyListeners();
        ChargingTelemetryService.instance.showCinematicHud.value = true;
        final chargingReport = await ChargingTelemetryService.instance.getSpokenTelemetry();
        _lastJarvisSpeech = chargingReport;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(chargingReport);
        break;

      case JarvisIntentType.polyglotDiplomat:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'POLYGLOT DİPLOMAT // ÇEVİRİ';
        notifyListeners();
        _showModalSafely(const PolyglotDiplomatDialog());
        const transAck =
            'Polyglot Diplomat başlatıldı efendim. Gerçek zamanlı çeviriye hazırım.';
        _lastJarvisSpeech = transAck;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(transAck);
        break;

      case JarvisIntentType.codeBlack:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'GİZLİLİK PERDESİ';
        notifyListeners();
        await CodeBlackService.instance.arm();
        _phase = JarvisPhase.idle;
        notifyListeners();
        break;

      case JarvisIntentType.floatingCopilot:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'HOLOGRAFİK YÜZEN YARDIMCI PİLOT';
        notifyListeners();
        final rawCopilot = _trFold(intent.toolArg ?? trimmed);
        final isHide = rawCopilot.contains('hide') ||
            rawCopilot.contains('close') ||
            rawCopilot.contains('stop') ||
            rawCopilot.contains('dismiss') ||
            RegExp(r'\b(gizle|kapat|durdur|kaldir)').hasMatch(rawCopilot);
        String copilotReply;
        if (isHide) {
          await FloatingCopilotService.instance.hideOverlay();
          copilotReply = 'Yüzen yardımcı pilot kapatıldı efendim.';
        } else {
          await FloatingCopilotService.instance.activateOverlay();
          copilotReply =
              'Holografik yüzen yardımcı pilot aktif efendim. Açık uygulamaların üzerinde durup ekrandaki içeriğe göre canlı destek veriyorum.';
        }
        _lastJarvisSpeech = copilotReply;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(copilotReply);
        break;

      case JarvisIntentType.airspaceRadar:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'HAVA SAHASI VE UYDU RADARI';
        notifyListeners();
        _showModalSafely(const AirspaceRadarDialog());
        final radarReport = await AirspaceRadarService.instance.getSpokenAirspaceReport();
        _lastJarvisSpeech = radarReport;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(radarReport);
        break;

      case JarvisIntentType.multiTaskDump:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'ÇOKLU GÖREV AYRIŞTIRICI';
        notifyListeners();
        final decoupledReport = await MultiTaskDecouplerService.instance.processBrainDump(trimmed);
        _lastJarvisSpeech = decoupledReport;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(decoupledReport);
        break;

      case JarvisIntentType.opticalSolver:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'GERÇEK ZAMANLI OPTİK ÇÖZÜCÜ';
        notifyListeners();
        _showModalSafely(const OpticalSolverDialog());
        final solveResult =
            await OpticalSolverService.instance.pointAndSolve(customQuery: trimmed);
        _lastJarvisSpeech = solveResult.spokenSummary;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(solveResult.spokenSummary);
        break;

      case JarvisIntentType.networkAudit:
        _phase = JarvisPhase.thinking;
        _statusMessage = 'AĞ GÜVENLİK DENETİMİ';
        notifyListeners();
        _showModalSafely(const NetworkAuditDialog());
        final netReport = await NetworkAuditService.instance.getSpokenAuditReport();
        _lastJarvisSpeech = netReport;
        _phase = JarvisPhase.speaking;
        notifyListeners();
        await _voice.speak(netReport);
        break;

      case JarvisIntentType.multistep:
        final ack = 'Sizin için çok adımlı uygulama protokolünü başlatıyorum efendim.';
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'ÇOK ADIMLI PROTOKOL';
        notifyListeners();
        await _voice.speak(ack);

        final steps = await ProactiveAgentService.instance.planMultiStepGoal(trimmed);
        final planSpoken = 'Bu hedefi ${steps.length} ardışık adıma böldüm efendim: ${steps.join("; ")}. Şimdi ilk adıma başlıyorum.';
        _lastJarvisSpeech = planSpoken;
        notifyListeners();
        await _voice.speak(planSpoken);
        break;

      case JarvisIntentType.system:
        await _handleSystemCommand(intent.systemCommand ?? '', intent.spoken);
        break;

      case JarvisIntentType.action:
        final goal = intent.actionGoal ?? trimmed;

        // Foundation: Permission system check before risky actions
        if (SettingsService.instance.confirmRiskyActions) {
          final assessment = SecurityAlertService.instance.evaluateActionRisk(goal);
          if (assessment.requiresConfirmation) {
            final confirmPrompt = 'Efendim, bu işlem yüksek riskli adımlar içeriyor: ${assessment.reason}. Uygulamayı onaylıyor musunuz?';
            _lastJarvisSpeech = confirmPrompt;
            _phase = JarvisPhase.speaking;
            _statusMessage = 'ONAY GEREKLİ // YÜKSEK RİSK';
            notifyListeners();
            await _voice.speak(confirmPrompt);
            await SecurityAlertService.instance.dispatchSecurityAlert('High-risk operation prompted: $goal');
            return;
          }
        }

        _currentTaskGoal = goal;
        final ack = intent.spoken.isNotEmpty
            ? intent.spoken
            : 'Hemen efendim. Bunu cihazınızda şimdi hallediyorum.';
        _lastJarvisSpeech = ack;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'PROTOKOL BAŞLADI // ${_trUpper(goal)}';
        notifyListeners();

        // 1. Speak acknowledgment completely
        await _voice.speak(ack);

        // 2. Execute automation task on device
        _phase = JarvisPhase.executing;
        notifyListeners();
        final status = await _executor.executeTask(goal);

        // 3. Deliver completion with caring follow-up
        _phase = JarvisPhase.speaking;
        if (status == TaskStatus.success) {
          const successSpeech = 'Bu görevi sizin için tamamladım efendim. Başka bir şeye ihtiyacınız var mı?';
          _lastJarvisSpeech = successSpeech;
          _statusMessage = 'PROTOKOL BİTTİ // BAŞARILI';
          notifyListeners();
          await _voice.speak(successSpeech);
        } else if (status == TaskStatus.cancelled) {
          const cancelledSpeech = 'Görev iptal edildi efendim. Bunun yerine ne yapmamı istersiniz?';
          _lastJarvisSpeech = cancelledSpeech;
          _statusMessage = 'PROTOKOL İPTAL EDİLDİ';
          notifyListeners();
          await _voice.speak(cancelledSpeech);
        } else {
          const failedSpeech =
              'Ekranda bu görevle ilgili bir engelle karşılaştım efendim. Tekrar denememi ister misiniz?';
          _lastJarvisSpeech = failedSpeech;
          _statusMessage = 'PROTOKOL BAŞARISIZ';
          notifyListeners();
          await _voice.speak(failedSpeech);
        }
        break;

      case JarvisIntentType.chat:
        String chatAnswer = intent.spoken;
        if (chatAnswer.trim().isEmpty ||
            chatAnswer.length < 25 ||
            chatAnswer.toLowerCase().contains('at your service') ||
            chatAnswer.toLowerCase().contains('what would you like me to do') ||
            _trFold(chatAnswer).contains('hizmetinizdeyim') ||
            _trFold(chatAnswer).contains('emrinizdeyim') ||
            _trFold(chatAnswer).contains('ne yapmami istersiniz') ||
            _trFold(chatAnswer).contains('ne yapmami istersin')) {
          _phase = JarvisPhase.thinking;
          _statusMessage = 'İŞLENİYOR // SİNİR ÇEKİRDEĞİ';
          notifyListeners();
          chatAnswer = await _ai.chat(message: trimmed, history: _dialogHistory);
        }
        _lastJarvisSpeech = chatAnswer;
        _phase = JarvisPhase.speaking;
        _statusMessage = 'SESLİ YANIT TAMAMLANDI';
        notifyListeners();
        await _voice.speak(chatAnswer);
        break;
    }

    // Persist conversation turn and auto-extract user preferences/facts across sessions
    unawaited(ConversationalMemoryService.instance.recordTurn(trimmed, _lastJarvisSpeech));
    unawaited(CoreServices.instance.onTurn(trimmed, _lastJarvisSpeech));

    // Follow-up hands-free continuous listening
    await _startFollowUpListening();
  }

  Future<void> _handleSystemCommand(String cmd, String spoken) async {
    final speech = spoken.isNotEmpty ? spoken : PersonalityService.instance.getGeneralAck();
    _lastJarvisSpeech = speech;
    _phase = JarvisPhase.speaking;
    _statusMessage = 'SİSTEM KOMUTU // ${_systemCommandLabel(cmd)}';
    notifyListeners();

    await _voice.speak(speech);

    switch (cmd) {
      case 'volume_up':
        await _system.volumeUp();
        break;
      case 'volume_down':
        await _system.volumeDown();
        break;
      case 'mute':
        await _system.setMuted(true);
        break;
      case 'unmute':
        await _system.setMuted(false);
        break;
      case 'brightness_up':
        final current = await _system.getBrightness() ?? 0.5;
        await _system.setBrightness((current + 0.2).clamp(0.0, 1.0));
        break;
      case 'brightness_down':
        final current = await _system.getBrightness() ?? 0.5;
        await _system.setBrightness((current - 0.2).clamp(0.0, 1.0));
        break;
      case 'screenshot':
        await _automation.takeScreenshotBase64();
        break;
      case 'home':
        await _automation.pressHome();
        break;
      case 'back':
        await _automation.pressBack();
        break;
    }

    if (_shouldListenContinuously) {
      _standDown();
    }
  }

  // ------------------------------------------------------------------
  // Turkish language helpers
  // ------------------------------------------------------------------

  /// Turkish-aware lowercase folded to ASCII, used for command matching:
  /// 'İ' → 'i', 'I' → 'ı' before lowercasing (Dart would map 'I' → 'i' and
  /// 'İ' → 'i̇'), U+0307 stripped, then ı/ç/ğ/ö/ş/ü folded to i/c/g/o/s/u so
  /// that `\b` and plain ASCII keywords work for Turkish speech.
  static String _trFold(String input) {
    return input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('\u0307', '')
        .replaceAll('ı', 'i')
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .replaceAll('â', 'a')
        .replaceAll('î', 'i')
        .replaceAll('û', 'u');
  }

  /// Turkish-aware uppercase for HUD status lines (i → İ, ı → I).
  static String _trUpper(String input) =>
      input.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

  /// Extracts the object of a Turkish verb-last command:
  /// "WhatsApp'ı" → "WhatsApp", "annemi" → "annem", "kamerayı" → "kamera",
  /// "ayarlar uygulamasını" → "ayarlar". With [stripSuffix] false only the
  /// apostrophe suffix and filler words are removed.
  static String _trTarget(String raw, {bool stripSuffix = true}) {
    final t = raw
        .trim()
        .replaceAll(RegExp(r'[.!?,;:]+$'), '')
        .replaceFirst(RegExp(r'^(?:l[üu]tfen|bana|[şs]imdi|hemen)\s+', caseSensitive: false), '')
        .replaceFirst(
            RegExp(r'\s+(?:uygulamas[ıi]n[ıi]|uygulamas[ıi]|uygulamay[ıi]|uygulama|app)$', caseSensitive: false), '')
        .trim();
    final apos = t.indexOf(RegExp(r"['’]"));
    if (apos > 0) return t.substring(0, apos).trim();
    if (!stripSuffix || t.isEmpty) return t;
    final words = t.split(RegExp(r'\s+'));
    final last = words.last;
    const vowels = 'aeıioöuüAEIİOÖUÜ';
    String? stripped;
    if (last.length >= 5 &&
        RegExp(r'(yı|yi|yu|yü)$').hasMatch(last) &&
        vowels.contains(last[last.length - 3])) {
      stripped = last.substring(0, last.length - 2);
    } else if (last.length >= 4 &&
        RegExp(r'(ı|i|u|ü)$').hasMatch(last) &&
        !vowels.contains(last[last.length - 2])) {
      stripped = last.substring(0, last.length - 1);
    }
    if (stripped != null) words[words.length - 1] = stripped;
    return words.join(' ').trim();
  }

  /// Parses a Turkish time phrase from ASCII-folded text:
  /// "saat 5'te", "saat 17:30'da", "saat beşte", "akşam yedide",
  /// "yarın saat dokuzda", "10 dakika sonra", "yarım saat sonra".
  /// Returns null when no time is found.
  static DateTime? _parseTurkishTime(String f) {
    final now = DateTime.now();
    const nums = {
      'bir': 1, 'iki': 2, 'uc': 3, 'dort': 4, 'bes': 5, 'alti': 6, 'yedi': 7, 'sekiz': 8,
      'dokuz': 9, 'on': 10, 'on bir': 11, 'onbir': 11, 'on iki': 12, 'oniki': 12,
      'on bes': 15, 'on alti': 16, 'on yedi': 17, 'on sekiz': 18, 'on dokuz': 19, 'yirmi': 20,
      'yirmi bir': 21, 'yirmi iki': 22, 'yirmi uc': 23, 'otuz': 30, 'kirk': 40, 'kirk bes': 45, 'elli': 50,
    };

    final rel = RegExp(
      r'\b(\d+|on bir|on iki|on bes|kirk bes|bir|iki|uc|dort|bes|alti|yedi|sekiz|dokuz|on|yirmi|otuz|kirk|elli|yarim)\s+(dakika|saat)\s+sonra',
    ).firstMatch(f);
    if (rel != null) {
      final word = rel.group(1)!;
      if (word == 'yarim') return now.add(const Duration(minutes: 30));
      final n = int.tryParse(word) ?? nums[word];
      if (n != null && n > 0) {
        return rel.group(2) == 'dakika' ? now.add(Duration(minutes: n)) : now.add(Duration(hours: n));
      }
    }

    int? hour;
    var minute = 0;
    final digits = RegExp(r'\bsaat\s+(\d{1,2})(?:[:.](\d{2}))?').firstMatch(f);
    if (digits != null) {
      hour = int.tryParse(digits.group(1)!);
      if (digits.group(2) != null) minute = int.tryParse(digits.group(2)!) ?? 0;
    } else {
      final words = RegExp(
        r'\b(?:saat|aksam|sabah|gece)\s+(yirmi bir|yirmi iki|yirmi uc|yirmi|on bir|on iki|on bes|on alti|on yedi|on sekiz|on dokuz|onbir|oniki|bir|iki|uc|dort|bes|alti|yedi|sekiz|dokuz|on)(?:de|da|te|ta|e|a|ye|ya)?\b',
      ).firstMatch(f);
      if (words != null) hour = nums[words.group(1)!];
    }
    if (hour == null || hour > 23 || minute > 59) return null;
    if (f.contains('bucuk')) minute = 30;

    final pm = f.contains('aksam') || f.contains('ogleden sonra') || (f.contains('gece') && hour >= 7);
    final am = f.contains('sabah');
    if (pm && hour < 12) hour += 12;
    var t = DateTime(now.year, now.month, now.day, hour, minute);
    if (f.contains('yarin')) {
      t = t.add(const Duration(days: 1));
    } else if (!t.isAfter(now)) {
      if (!pm && !am && hour < 12) {
        final later = t.add(const Duration(hours: 12));
        if (later.isAfter(now)) return later;
      }
      t = t.add(const Duration(days: 1));
    }
    return t;
  }

  /// Fast intent routing for Turkish reminder / to-do / note commands
  /// (input is ASCII-folded, see [_trFold]). Returns null for anything else.
  static JarvisIntentType? _trFastIntentType(String lower, String lowerBare) {
    if (lower.contains('hatirlat')) return JarvisIntentType.calendar;
    if (lower.contains('yapilacak') ||
        (RegExp(r'\bgorev').hasMatch(lower) && RegExp(r'\bekle').hasMatch(lower))) {
      return JarvisIntentType.todo;
    }
    if (RegExp(r'^(sunu |bir )?not (al|et|yaz|tut)\b').hasMatch(lower) ||
        RegExp(r'\bnot (al|et|yaz|tut)$').hasMatch(lowerBare) ||
        RegExp(r'\bnotlarim').hasMatch(lower)) {
      return JarvisIntentType.notes;
    }
    return null;
  }

  /// Turkish label for an e-mail priority enum name.
  static String _priorityLabel(String name) {
    switch (name.toLowerCase()) {
      case 'urgent':
        return 'acil';
      case 'critical':
        return 'kritik';
      case 'high':
        return 'yüksek';
      case 'medium':
        return 'orta';
      case 'low':
        return 'düşük';
      case 'normal':
        return 'normal';
      default:
        return name;
    }
  }

  /// Turkish HUD label for an internal system command id.
  static String _systemCommandLabel(String cmd) {
    switch (cmd) {
      case 'volume_up':
        return 'SES ARTIR';
      case 'volume_down':
        return 'SES AZALT';
      case 'mute':
        return 'SESSİZ';
      case 'unmute':
        return 'SES AÇ';
      case 'brightness_up':
        return 'PARLAKLIK ARTIR';
      case 'brightness_down':
        return 'PARLAKLIK AZALT';
      case 'screenshot':
        return 'EKRAN GÖRÜNTÜSÜ';
      case 'home':
        return 'ANA EKRAN';
      case 'back':
        return 'GERİ';
      default:
        return _trUpper(cmd);
    }
  }

  /// Resolves the exact top YouTube video ID for instant playback without search friction.
  Future<String?> _resolveTopYouTubeVideoId(String query) async {
    try {
      final url = Uri.parse(
        'https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}',
      );
      final resp = await http.get(url, headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      }).timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        final match =
            RegExp(r'watch\?v=([a-zA-Z0-9_-]{11})').firstMatch(resp.body);
        if (match != null) {
          return match.group(1);
        }
      }
    } catch (e) {
      debugPrint('[JarvisService] YouTube top video lookup error: $e');
    }
    return null;
  }
}
