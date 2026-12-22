import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screen_automation_service.dart';
import 'sentry_service.dart';
import 'smart_home_service.dart';
import 'system_control_service.dart';

/// An autonomous workflow/protocol evolved by J.A.R.V.I.S. (Hermes Agent pattern).
/// Sets system settings, hardware parameters, and executes routines.
class JarvisWorkflow {
  final String id;
  final String name;
  final List<String> triggerKeywords;
  final String description;
  final double? volume; // 0.0 to 1.0, null if unchanged
  final double? brightness; // 0.0 to 1.0, null if unchanged
  final bool? torch; // true = on, false = off, null = unchanged
  final String spokenConfirmation;

  const JarvisWorkflow({
    required this.id,
    required this.name,
    required this.triggerKeywords,
    required this.description,
    this.volume,
    this.brightness,
    this.torch,
    required this.spokenConfirmation,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'triggerKeywords': triggerKeywords,
        'description': description,
        'volume': volume,
        'brightness': brightness,
        'torch': torch,
        'spokenConfirmation': spokenConfirmation,
      };

  factory JarvisWorkflow.fromJson(Map<String, dynamic> json) => JarvisWorkflow(
        id: json['id'] as String,
        name: json['name'] as String,
        triggerKeywords: (json['triggerKeywords'] as List?)
                ?.map((e) => e.toString().toLowerCase())
                .toList() ??
            [],
        description: json['description'] as String? ?? '',
        volume: (json['volume'] as num?)?.toDouble(),
        brightness: (json['brightness'] as num?)?.toDouble(),
        torch: json['torch'] as bool?,
        spokenConfirmation: json['spokenConfirmation'] as String? ?? '',
      );

  JarvisWorkflow copyWith({
    String? id,
    String? name,
    List<String>? triggerKeywords,
    String? description,
    double? volume,
    double? brightness,
    bool? torch,
    String? spokenConfirmation,
  }) {
    return JarvisWorkflow(
      id: id ?? this.id,
      name: name ?? this.name,
      triggerKeywords: triggerKeywords ?? this.triggerKeywords,
      description: description ?? this.description,
      volume: volume ?? this.volume,
      brightness: brightness ?? this.brightness,
      torch: torch ?? this.torch,
      spokenConfirmation: spokenConfirmation ?? this.spokenConfirmation,
    );
  }
}

/// Self-Evolving Workflow Engine (Hermes Pattern):
/// Autonomously manages and triggers multi-parameter device protocols
/// such as Study Mode, Night Mode, Focus Mode, and custom user routines.
class WorkflowService extends ChangeNotifier {
  WorkflowService._();
  static final WorkflowService instance = WorkflowService._();

  static const _storageKey = 'jarvis_workflows_v1';
  final List<JarvisWorkflow> _workflows = [];
  bool _initialized = false;

  List<JarvisWorkflow> get workflows => List.unmodifiable(_workflows);

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _workflows.clear();
          for (final item in decoded) {
            if (item is Map) {
              _workflows.add(
                JarvisWorkflow.fromJson(
                  item.map((k, v) => MapEntry('$k', v)),
                ),
              );
            }
          }
        }
      } catch (_) {}
    }

    if (_workflows.isEmpty || !_workflows.any((w) => w.id == 'sentry')) {
      _seedDefaults();
      await _persist();
    } else {
      // Sanitize any existing cached workflows to eliminate false-positive collision keywords
      var modified = false;
      // Upgrade cached built-in protocols to the Turkish texts and keywords
      // (keeps any user-learned keywords and custom workflows untouched).
      final defaults = {for (final d in _defaultWorkflows()) d.id: d};
      for (var i = 0; i < _workflows.length; i++) {
        final w = _workflows[i];
        final d = defaults[w.id];
        // Old English built-in texts all address the user as "sir".
        if (d != null && w.spokenConfirmation.contains(' sir')) {
          final mergedKeywords = <String>[
            ...w.triggerKeywords,
            ...d.triggerKeywords.where((k) => !w.triggerKeywords.contains(k)),
          ];
          _workflows[i] = w.copyWith(
            name: d.name,
            description: d.description,
            spokenConfirmation: d.spokenConfirmation,
            triggerKeywords: mergedKeywords,
          );
          modified = true;
        }
      }
      for (var i = 0; i < _workflows.length; i++) {
        final w = _workflows[i];
        if (w.id == 'study') {
          final cleaned = w.triggerKeywords
              .where((k) => k != 'learn' && k != 'read' && k != 'reading')
              .toList();
          if (cleaned.length != w.triggerKeywords.length) {
            _workflows[i] = w.copyWith(triggerKeywords: cleaned);
            modified = true;
          }
        }
      }
      if (modified) {
        await _persist();
      }
    }
  }

  void _seedDefaults() {
    _workflows.addAll(_defaultWorkflows());
  }

  /// Built-in protocols. English keywords are kept; Turkish keywords are
  /// matched ASCII-folded (see [_trFold]), so they may be written with
  /// Turkish letters.
  static List<JarvisWorkflow> _defaultWorkflows() {
    return const [
      JarvisWorkflow(
        id: 'study',
        name: 'Ders Çalışma Protokolü',
        triggerKeywords: [
          'study', 'studying', 'exam', 'exams', 'study mode', 'study protocol', 'study session', 'start studying',
          'ders çalış', 'ders çalışma', 'ders çalışacağım', 'ders modu', 'ders çalışma modu', 'sınav', 'sınavım',
          'sınava çalış', 'çalışma protokolü',
        ],
        description: 'Dikkat dağıtan sesleri kapatır ve okuma için ekran parlaklığını %45\'e ayarlar.',
        volume: 0.0,
        brightness: 0.45,
        torch: false,
        spokenConfirmation:
            'Ders Çalışma Protokolü şimdi aktif efendim. Ekran parlaklığı yüzde 45\'e ayarlandı ve dikkat dağıtan sesler kapatıldı, böylece tamamen odaklanabilirsiniz. Çalışmalarınızda başarılar efendim. Başka bir şeye ihtiyacınız olursa söyleyin.',
      ),
      JarvisWorkflow(
        id: 'night',
        name: 'Gece / Uyku Protokolü',
        triggerKeywords: [
          'sleep', 'sleeping', 'bedtime', 'goodnight', 'night mode', 'night protocol', 'sleep mode', 'sleep protocol', 'go to sleep',
          'uyku modu', 'gece modu', 'uyku protokolü', 'gece protokolü', 'uyuyacağım', 'uyumaya gidiyorum',
          'yatma vakti', 'yatıyorum',
        ],
        description: 'Ekranı en düşük parlaklığa indirir, sesi kapatır ve el fenerini söndürür.',
        volume: 0.0,
        brightness: 0.05,
        torch: false,
        spokenConfirmation:
            'Gece Protokolü devrede efendim. Ekran en düşük parlaklığa indirildi, ses kapatıldı ve el feneri söndürüldü. Huzurlu bir gece geçirin efendim. İyi uykular.',
      ),
      JarvisWorkflow(
        id: 'work',
        name: 'İş / Odak Protokolü',
        triggerKeywords: [
          'work mode', 'work protocol', 'focus mode', 'focus protocol', 'meeting mode', 'deep work',
          'iş modu', 'çalışma modu', 'odak modu', 'odaklanma modu', 'odak protokolü', 'toplantı modu',
          'derin çalışma',
        ],
        description: 'Medya uyarılarını susturur ve çalışma ortamı için ekran parlaklığını dengeler.',
        volume: 0.05,
        brightness: 0.65,
        spokenConfirmation:
            'Odak Protokolü aktif efendim. Uyarılar susturuldu ve ekran çalışma ortamınıza göre dengelendi. Başka bir şeye ihtiyacınız olursa söyleyin efendim.',
      ),
      JarvisWorkflow(
        id: 'cinema',
        name: 'Sinema Protokolü',
        triggerKeywords: [
          'cinema', 'cinema mode', 'cinema protocol', 'movie mode', 'theatre mode', 'theater mode',
          'sinema', 'sinema modu', 'sinema protokolü', 'film modu', 'film izleyeceğim', 'film izliyorum',
        ],
        description: 'Sesi %70\'e yükseltir ve sürükleyici bir izleme için ekranı karartır.',
        volume: 0.70,
        brightness: 0.20,
        spokenConfirmation:
            'Sinema Protokolü devrede efendim. Ekran karartıldı ve ses yüzde 70\'e yükseltildi. İyi seyirler efendim. Bir şeye ihtiyacınız olursa buradayım.',
      ),
      JarvisWorkflow(
        id: 'sentry',
        name: 'Nöbetçi Protokolü (Taktik Bekçi)',
        triggerKeywords: [
          'sentry',
          'sentry mode',
          'sentry protocol',
          'sentry protocal',
          'century protocol',
          'century mode',
          'centry protocol',
          'centry mode',
          'watchdog',
          'anti theft',
          'anti-theft',
          'guard my phone',
          'watch my phone',
          'nöbetçi',
          'nöbetçi modu',
          'nöbetçi protokolü',
          'bekçi modu',
          'hırsızlık koruması',
          'telefonumu koru',
          'telefonumu izle',
        ],
        description: 'Hareket sensörlerini ve ön kamera güvenlik bekçisini devreye alır.',
        spokenConfirmation:
            'Nöbetçi Protokolü aktif efendim. Hareket sensörleri devrede. Güvenlik çemberi oluşturuldu.',
      ),
    ];
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_workflows.map((w) => w.toJson()).toList()),
    );
    notifyListeners();
  }

  /// Evaluates user speech to find a matching evolved workflow.
  JarvisWorkflow? findMatch(String speech) {
    final trimmed = speech.trim();
    if (trimmed.isEmpty) return null;
    final lower = _trFold(trimmed);

    // Guard: Questions or educational inquiries MUST NEVER trigger a hardware workflow!
    final isQuestion = RegExp(
      r'^(what|who|where|when|why|how|explain|tell\s+me|search|lookup|define|is\s+it|can\s+you|could\s+you|do\s+you)\b',
      caseSensitive: false,
    ).hasMatch(lower) ||
        // Turkish questions (ASCII-folded): "ne", "neden", "nasıl", "kim", "nedir", "anlat"...
        RegExp(
          r'^(ne|neden|niye|nicin|nasil|kim|kimdir|nerede|nereye|ne zaman|hangi|anlat|acikla|ara|bul)\b',
        ).hasMatch(lower) ||
        RegExp(r'\b(nedir|ne demek|nasil yapilir|hakkinda)\b').hasMatch(lower);
    if (isQuestion) return null;

    for (final w in _workflows) {
      for (final kw in w.triggerKeywords) {
        final kwLower = _trFold(kw).trim();
        if (kwLower.isEmpty) continue;
        // Whole-word or whole-phrase boundary match
        final pattern = RegExp(r'\b' + RegExp.escape(kwLower) + r'\b', caseSensitive: false);
        if (pattern.hasMatch(lower)) {
          return w;
        }
      }
    }
    return null;
  }

  /// Executes a matched workflow on device hardware.
  Future<bool> executeWorkflow(JarvisWorkflow workflow) async {
    final system = SystemControlService.instance;

    // 1. Audio volume
    if (workflow.volume != null) {
      if (workflow.volume! <= 0.0) {
        await system.setMuted(true);
      } else {
        await system.setMuted(false);
        await system.setVolume(workflow.volume!);
      }
    }

    // 2. Screen brightness
    if (workflow.brightness != null) {
      await system.setBrightness(workflow.brightness!);
    }

    // 3. Torch
    if (workflow.torch != null) {
      try {
        await ScreenAutomationService.instance.isServiceEnabled();
      } catch (_) {}
    }

    // 4. Smart Home & IoT Automation Integration
    try {
      if (workflow.id == 'sentry') {
        await SentryService.instance.armSentry();
      } else if (workflow.id == 'night') {
        await SmartHomeService.instance.turnOff();
      } else if (workflow.id == 'cinema') {
        await SmartHomeService.instance.turnOn(brightnessPct: 15);
      } else if (workflow.id == 'study') {
        await SmartHomeService.instance.turnOn(brightnessPct: 80);
      }
    } catch (_) {}

    return true;
  }

  /// Turkish-aware lowercase + ASCII fold for keyword matching
  /// (İ/I/ı → i, ç → c, ğ → g, ö → o, ş → s, ü → u; strips U+0307).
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

  /// Self-evolves: adds a newly learned user workflow.
  Future<void> learnWorkflow(JarvisWorkflow newWorkflow) async {
    _workflows.removeWhere((w) => w.id == newWorkflow.id);
    _workflows.add(newWorkflow);
    await _persist();
  }
}

