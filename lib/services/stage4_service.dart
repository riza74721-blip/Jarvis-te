import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/activity_log.dart';
import '../core/business.dart' show businessAreas;
import '../core/core_services.dart';
import '../core/deep_memory.dart';
import '../core/dream.dart';
import '../core/evolution.dart';
import '../core/ideas.dart';
import '../core/initiative.dart';
import '../core/mission_control.dart';
import '../core/personal_search.dart';
import '../core/stability.dart';
import '../core/stage4_router.dart';
import '../core/timeline.dart';
import 'ai_service.dart';
import 'notes_knowledge_service.dart';
import 'stage5_service.dart';
import 'system_diagnostics_service.dart';
import 'todo_service.dart';

/// Aşama 4'ün gerçek bağlantıları. Durum tek bir şifreli dosyada tutulur.
class Stage4Service extends ChangeNotifier implements Stage4Port {
  Stage4Service._();
  static final Stage4Service instance = Stage4Service._();

  @override
  final ActivityLog log = ActivityLog();
  @override
  final IdeaBook ideas = IdeaBook();
  @override
  InitiativeState initiative = InitiativeState();
  @override
  DreamSettings dream = const DreamSettings();
  @override
  DreamReport? lastDream;
  DateTime? lastDreamRun;
  @override
  bool predictionEnabled = false;
  List<Map<String, dynamic>> versions = [];

  late final Stage4Router router = Stage4Router(this);
  bool _loaded = false;
  Timer? _saveTimer;
  Timer? _dreamTimer;
  final Set<String> _seenMissions = {};

  Future<void> init({required String appVersion}) async {
    if (_loaded) return;
    final core = CoreServices.instance;
    await core.init();
    try {
      final j = await core.stage4Store.load();
      if (j is Map) {
        log.loadJson(j['log']);
        ideas.loadJsonString(j['ideas'] as String?);
        initiative = InitiativeState.fromJson(j['init']);
        dream = DreamSettings.fromJson(j['dream']);
        lastDream = DreamReport.fromJson(j['lastDream']);
        final lr = j['lastDreamRun'];
        lastDreamRun = lr is num ? DateTime.fromMillisecondsSinceEpoch(lr.toInt()) : null;
        predictionEnabled = j['pred'] == true;
        versions = [for (final v in (j['versions'] as List? ?? const [])) if (v is Map) Map<String, dynamic>.from(v)];
      }
    } catch (e) {
      core.recordError('stage4.load', e);
    }
    versions = recordVersion(versions, appVersion, DateTime.now());
    _loaded = true;
    final started = DateTime.now();
    core.missions.addListener(() {
      for (final m in core.missions.missions) {
        if (m.module == 'specialists' || m.endedAt == null || m.endedAt!.isBefore(started)) continue;
        if (m.status != MissionStatus.done && m.status != MissionStatus.failed) continue;
        if (_seenMissions.add(m.id)) recordTask(m.title, ok: m.status == MissionStatus.done);
      }
    });
    await save();
    // Gece bakımı: uygulama açıkken 15 dakikada bir koşulları kontrol eder.
    _dreamTimer?.cancel();
    _dreamTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (CoreServices.instance.lowPower) return; // Aşama 7: pil koruması
      unawaited(maybeDream());
    });
  }

  // ------------------------------------------------------------ kayıt

  /// Her kullanıcı komutundan sonra çağrılır. Mesaj içeriği yazılmaz.
  void recordCommand(String text) {
    if (!_loaded) return;
    log.record(isCorrection(text) ? ActivityKind.correction : ActivityKind.command, text);
    _scheduleSave();
  }

  void recordAppOpen(String appName) {
    if (!_loaded || !predictionEnabled) return;
    log.record(ActivityKind.appOpen, appName);
    _scheduleSave();
  }

  void recordTask(String title, {required bool ok}) {
    if (!_loaded) return;
    log.record(ok ? ActivityKind.taskDone : ActivityKind.taskFailed, title);
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 4), () => unawaited(save()));
  }

  @override
  Future<void> save() async {
    if (!_loaded) return;
    try {
      await CoreServices.instance.stage4Store.save({
        'log': log.toJson(),
        'ideas': ideas.toJsonString(),
        'init': initiative.toJson(),
        'dream': dream.toJson(),
        if (lastDream != null) 'lastDream': lastDream!.toJson(),
        if (lastDreamRun != null) 'lastDreamRun': lastDreamRun!.millisecondsSinceEpoch,
        'pred': predictionEnabled,
        'versions': versions,
      });
    } catch (e) {
      CoreServices.instance.recordError('stage4.save', e);
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ Stage4Port

  @override
  ErrorJournal get errors => CoreServices.instance.errors;
  @override
  bool get quiet => CoreServices.instance.inQuietHours;
  @override
  bool get halted => CoreServices.instance.authority.halted;
  @override
  DateTime now() => DateTime.now();
  @override
  bool get aiAvailable => AiService.instance.canChat;

  @override
  Future<String?> ask(String prompt) async {
    try {
      final r = await AiService.instance.chatMessages([
        {'role': 'user', 'content': prompt}
      ]);
      CoreServices.instance.recordAiUsage('stage4');
      return r;
    } catch (e) {
      CoreServices.instance.recordAiUsage('stage4', failed: true);
      CoreServices.instance.recordError('stage4.ai', e);
      return null;
    }
  }

  @override
  Future<String> memoryContext(String query) async {
    try {
      final hits = await CoreServices.instance.memory.search(query, limit: 6);
      return hits.map((h) => '- ${memoryLayerLabels[h.item.layer] ?? h.item.layer.name}: ${h.item.text}').join('\n');
    } catch (_) {
      return '';
    }
  }

  @override
  Future<String> goalsContext() async {
    final m = CoreServices.instance.memory.items
        .where((i) => i.layer == MemoryLayer.project || i.layer == MemoryLayer.decision || i.layer == MemoryLayer.work)
        .take(12);
    return m.map((i) => '- ${memoryLayerLabels[i.layer]}: ${i.text}').join('\n');
  }

  @override
  Future<void> rememberDecision(String text) async {
    await CoreServices.instance.memory.add(text, layer: MemoryLayer.decision, source: 'karar komutu');
  }

  @override
  List<TimelineEntry> timelineEntries() {
    final out = <TimelineEntry>[];
    for (final i in CoreServices.instance.memory.items) {
      final cat = switch (i.layer) {
        MemoryLayer.decision => 'karar',
        MemoryLayer.project => 'proje',
        MemoryLayer.work => 'iş',
        _ => null,
      };
      if (cat != null) out.add(TimelineEntry(i.createdAt, cat, i.text));
    }
    for (final t in TodoService.instance.items) {
      if (t.isDone) out.add(TimelineEntry(t.createdAt, 'yapılacak', t.title));
    }
    for (final n in NotesKnowledgeService.instance.notes) {
      out.add(TimelineEntry(n.updatedAt, 'not', n.title));
    }
    final book = Stage5Service.instance.book;
    for (final e in book.ledger) {
      out.add(TimelineEntry(e.at, e.income ? 'gelir' : 'gider', e.note.isEmpty ? (businessAreas[e.area] ?? e.area) : e.note));
    }
    for (final c in book.customers) {
      out.add(TimelineEntry(c.created, 'müşteri', '${c.name}${c.need.isEmpty ? '' : ': ${c.need}'}'));
    }
    for (final i in ideas.ideas) {
      out.add(TimelineEntry(i.createdAt, 'fikir', i.text));
    }
    return out;
  }

  @override
  Iterable<SearchDoc> searchDocs() sync* {
    for (final i in CoreServices.instance.memory.items) {
      if (i.layer == MemoryLayer.instant) continue;
      yield SearchDoc('hafıza (${memoryLayerLabels[i.layer]})', i.updatedAt, i.text);
    }
    for (final n in NotesKnowledgeService.instance.notes) {
      yield SearchDoc('not', n.updatedAt, '${n.title}. ${n.content}');
    }
    for (final t in TodoService.instance.items) {
      yield SearchDoc(t.isDone ? 'biten iş' : 'yapılacak', t.createdAt, t.title);
    }
    for (final p in CoreServices.instance.places.items) {
      yield SearchDoc('eşya yeri', p.at, '${p.name}: ${p.location}');
    }
    for (final i in ideas.ideas) {
      yield SearchDoc('fikir', i.createdAt, i.text);
    }
    final book = Stage5Service.instance.book;
    for (final c in book.customers) {
      yield SearchDoc('müşteri', c.lastContact, '${c.name}, ${businessAreas[c.area]}. ${c.need}');
    }
    for (final s in book.stock) {
      yield SearchDoc('stok', null, s.name);
    }
    for (final p in book.prices) {
      yield SearchDoc('tedarikçi fiyatı', p.at, '${p.supplier}: ${p.item}');
    }
  }

  @override
  InitiativeInputs initiativeInputs() {
    final core = CoreServices.instance;
    final r = evaluate(log, core.errors, now: now(), failedTasks: failedTaskTitles());
    return InitiativeInputs(
      pendingItems: [
        for (final t in TodoService.instance.pendingItems) (t.title, t.createdAt),
        for (final m in core.memory.items.where((i) => i.layer == MemoryLayer.pending)) (m.text, m.createdAt),
      ],
      ideas: [for (final i in ideas.ideas) (i.text, i.createdAt, i.analysis != null)],
      repeatedFailures: [for (final f in r.findings.where((f) => f.kind != 'correction').take(1)) f.text],
      interruptedTasks: [
        for (final m in core.missions.missions.where((m) => m.status == MissionStatus.interrupted).take(2)) m.title
      ],
      hasGoals: core.memory.items.any((i) => i.layer == MemoryLayer.project),
    );
  }

  @override
  List<String> failedTaskTitles() => [
        for (final e in log.since(now().subtract(const Duration(days: 14))).where((e) => e.kind == ActivityKind.taskFailed))
          e.text
      ];

  @override
  Future<void> setPrediction(bool on) async {
    predictionEnabled = on;
    if (!on) {
      // Kapatınca uygulama açılış kayıtları silinir.
      final keep = log.events.where((e) => e.kind != ActivityKind.appOpen).toList();
      log.clear();
      for (final e in keep) {
        log.record(e.kind, e.text, module: e.module, at: e.at);
      }
    }
    await save();
  }

  @override
  Future<void> setDream(DreamSettings s) async {
    dream = s;
    await save();
  }

  @override
  Future<String> startMission(String title) async =>
      (await CoreServices.instance.missions.start(title, 'specialists')).id;

  @override
  Future<void> missionStep(String id, int done, int total, {int tokens = 0}) async {
    await CoreServices.instance.missions.step(id, done: done, total: total);
    await CoreServices.instance.missions.addUsage(id, tokens: tokens);
  }

  @override
  Future<void> finishMission(String id, {String? result, bool failed = false}) async {
    await CoreServices.instance.missions.finish(id, result: result, success: !failed);
    recordTask('Uzman ekibi', ok: !failed);
  }

  // ------------------------------------------------------------ DREAM

  /// Koşullar uygunsa cihaz içi gece bakımını yapar. Ücretli servis yok.
  Future<String?> maybeDream({bool force = false}) async {
    if (!_loaded) return null;
    final diag = await SystemDiagnosticsService.instance.getDiagnostics();
    final dev = DeviceState(
      charging: diag?['isCharging'] == true,
      battery: (diag?['batteryLevel'] as num?)?.toInt(),
      temperatureC: (diag?['batteryTempC'] as num?)?.toDouble(),
    );
    final block = force ? null : dreamBlocker(dream, dev, now(), lastRun: lastDreamRun, halted: halted);
    if (block != null) return block;
    final lines = <String>[];
    final core = CoreServices.instance;
    final before = core.memory.items.length;
    try {
      await core.memory.maintain();
      final after = core.memory.items.length;
      lines.add(after < before ? 'Hafızada ${before - after} eski veya tekrar eden kaydı toparladım.' : 'Hafıza düzenliydi.');
    } catch (e) {
      core.recordError('stage4.dream.memory', e);
    }
    final r = evaluate(log, core.errors, now: now(), failedTasks: failedTaskTitles());
    if (r.findings.isNotEmpty) lines.add('Tekrar eden sorun: ${r.findings.first.text}');
    final pending = TodoService.instance.pendingItems;
    final today = DateTime(now().year, now().month, now().day);
    final dueTomorrow = pending
        .where((t) => t.dueDate != null && t.dueDate!.isBefore(today.add(const Duration(days: 2))))
        .map((t) => t.title)
        .toList();
    if (dueTomorrow.isNotEmpty) lines.add('Yarına kadar: ${dueTomorrow.take(4).join(', ')}.');
    if (pending.isNotEmpty) lines.add('${pending.length} yapılacak iş bekliyor.');
    final undeveloped = ideas.ideas.where((i) => i.analysis == null).length;
    if (undeveloped > 0) lines.add('$undeveloped fikir henüz geliştirilmedi.');
    lastDream = DreamReport(now(), lines);
    lastDreamRun = now();
    await save();
    return null;
  }
}
