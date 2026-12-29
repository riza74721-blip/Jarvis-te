import 'dart:convert';

import 'deep_memory.dart' show MemoryPersistence;

/// MISSION CONTROL (Madde 92): aynı anda birden fazla görevi izler.
/// İlerleme yalnızca gerçekten ölçülebiliyorsa (adım sayısı biliniyorsa)
/// gösterilir; uydurma yüzde yoktur.
enum MissionStatus { queued, running, paused, interrupted, done, failed, cancelled }

const missionStatusLabels = {
  MissionStatus.queued: 'Sırada',
  MissionStatus.running: 'Çalışıyor',
  MissionStatus.paused: 'Duraklatıldı',
  MissionStatus.interrupted: 'Yarıda kaldı (uygulama kapandı)',
  MissionStatus.done: 'Bitti',
  MissionStatus.failed: 'Hata',
  MissionStatus.cancelled: 'İptal edildi',
};

enum MissionPriority { low, normal, high }

const missionPriorityLabels = {
  MissionPriority.low: 'Düşük',
  MissionPriority.normal: 'Normal',
  MissionPriority.high: 'Yüksek',
};

class Mission {
  final String id;
  final String title;
  final String module; // hangi yetenek (whatsapp, task_executor, ...)
  MissionPriority priority;
  MissionStatus status;
  final DateTime createdAt;
  DateTime? startedAt;
  DateTime? endedAt;
  int stepsDone;
  int? stepsTotal; // bilinmiyorsa null
  final Set<String> resources;
  int aiCalls;
  int tokens;
  final List<String> errors; // kısa hata özetleri; özel içerik yazılmaz
  String? result;

  Mission({
    required this.id,
    required this.title,
    required this.module,
    this.priority = MissionPriority.normal,
    this.status = MissionStatus.queued,
    DateTime? createdAt,
    this.startedAt,
    this.endedAt,
    this.stepsDone = 0,
    this.stepsTotal,
    Set<String>? resources,
    this.aiCalls = 0,
    this.tokens = 0,
    List<String>? errors,
    this.result,
  })  : createdAt = createdAt ?? DateTime.now(),
        resources = resources ?? {},
        errors = errors ?? [];

  bool get isActive => status == MissionStatus.running || status == MissionStatus.queued || status == MissionStatus.paused;

  /// Gerçek ilerleme metni. Toplam adım bilinmiyorsa yüzde verilmez.
  String get progressText {
    if (stepsTotal != null && stepsTotal! > 0) return '$stepsDone / $stepsTotal adım';
    if (stepsDone > 0) return '$stepsDone adım tamamlandı (toplam bilinmiyor)';
    return 'İlerleme ölçülmüyor';
  }

  Duration? get elapsed {
    if (startedAt == null) return null;
    return (endedAt ?? DateTime.now()).difference(startedAt!);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'module': module,
        'priority': priority.name,
        'status': status.name,
        'created': createdAt.toIso8601String(),
        if (startedAt != null) 'started': startedAt!.toIso8601String(),
        if (endedAt != null) 'ended': endedAt!.toIso8601String(),
        'done': stepsDone,
        if (stepsTotal != null) 'total': stepsTotal,
        'res': resources.toList(),
        'ai': aiCalls,
        'tok': tokens,
        'err': errors,
        if (result != null) 'result': result,
      };

  static Mission fromJson(Map<String, dynamic> j) => Mission(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        module: '${j['module'] ?? ''}',
        priority: MissionPriority.values.firstWhere((p) => p.name == j['priority'], orElse: () => MissionPriority.normal),
        status: MissionStatus.values.firstWhere((s) => s.name == j['status'], orElse: () => MissionStatus.interrupted),
        createdAt: DateTime.tryParse('${j['created']}'),
        startedAt: DateTime.tryParse('${j['started']}'),
        endedAt: DateTime.tryParse('${j['ended']}'),
        stepsDone: (j['done'] as num?)?.toInt() ?? 0,
        stepsTotal: (j['total'] as num?)?.toInt(),
        resources: ((j['res'] as List?) ?? const []).map((e) => '$e').toSet(),
        aiCalls: (j['ai'] as num?)?.toInt() ?? 0,
        tokens: (j['tok'] as num?)?.toInt() ?? 0,
        errors: ((j['err'] as List?) ?? const []).map((e) => '$e').toList(),
        result: j['result'] as String?,
      );
}

/// Bir görevin nasıl duraklatılıp devam ettirileceğini bilen modül.
class MissionHandler {
  final void Function(Mission m)? onPause;
  final void Function(Mission m)? onResume;
  final void Function(Mission m)? onCancel;
  const MissionHandler({this.onPause, this.onResume, this.onCancel});
}

class MissionControl {
  final MemoryPersistence persistence;
  final DateTime Function() now;
  final List<Mission> _missions = [];
  final Map<String, MissionHandler> _handlers = {}; // görev id → yönetici
  final List<void Function()> _listeners = [];
  bool _loaded = false;
  int _seq = 0;
  static const maxKept = 200;

  MissionControl({required this.persistence, DateTime Function()? now}) : now = now ?? DateTime.now;

  List<Mission> get missions => List.unmodifiable(_missions);
  List<Mission> get active => _missions.where((m) => m.isActive).toList();

  void addListener(void Function() l) => _listeners.add(l);
  void removeListener(void Function() l) => _listeners.remove(l);
  void _notify() {
    for (final l in List.of(_listeners)) {
      try {
        l();
      } catch (_) {}
    }
  }

  /// Uygulama açılırken: kaydedilmiş görevleri yükler. Kapanırken çalışan
  /// görevler "yarıda kaldı" olarak işaretlenir (yalan "çalışıyor" yok).
  Future<void> load() async {
    if (_loaded) return;
    final raw = await persistence.load();
    if (raw is Map) {
      for (final j in (raw['m'] as List? ?? const [])) {
        if (j is Map) {
          final m = Mission.fromJson(Map<String, dynamic>.from(j));
          if (m.status == MissionStatus.running || m.status == MissionStatus.queued) {
            m.status = MissionStatus.interrupted;
          }
          _missions.add(m);
        }
      }
    }
    _loaded = true;
    await _save();
  }

  Future<void> _save() async {
    if (_missions.length > maxKept) {
      final finished = _missions.where((m) => !m.isActive && m.status != MissionStatus.interrupted).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      for (final m in finished.take(_missions.length - maxKept)) {
        _missions.remove(m);
      }
    }
    await persistence.save({'v': 1, 'm': _missions.map((e) => e.toJson()).toList()});
    _notify();
  }

  Mission? byId(String id) {
    for (final m in _missions) {
      if (m.id == id) return m;
    }
    return null;
  }

  Future<Mission> start(String title, String module,
      {MissionPriority priority = MissionPriority.normal, int? stepsTotal, MissionHandler? handler}) async {
    await load();
    final m = Mission(
      id: 'g${now().microsecondsSinceEpoch}${_seq++}',
      title: title.length > 120 ? '${title.substring(0, 120)}…' : title,
      module: module,
      priority: priority,
      status: MissionStatus.running,
      createdAt: now(),
      startedAt: now(),
      stepsTotal: stepsTotal,
    );
    m.resources.add(module);
    _missions.insert(0, m);
    if (handler != null) _handlers[m.id] = handler;
    await _save();
    return m;
  }

  Future<void> step(String id, {int? done, int? total, String? resource}) async {
    final m = byId(id);
    if (m == null) return;
    m.stepsDone = done ?? m.stepsDone + 1;
    if (total != null) m.stepsTotal = total;
    if (resource != null) m.resources.add(resource);
    await _save();
  }

  Future<void> addUsage(String id, {int calls = 1, int tokens = 0}) async {
    final m = byId(id);
    if (m == null) return;
    m.aiCalls += calls;
    m.tokens += tokens;
    await _save();
  }

  Future<void> error(String id, String message) async {
    final m = byId(id);
    if (m == null) return;
    final short = message.replaceAll(RegExp(r'\s+'), ' ');
    m.errors.add(short.length > 160 ? '${short.substring(0, 160)}…' : short);
    if (m.errors.length > 20) m.errors.removeAt(0);
    await _save();
  }

  Future<void> finish(String id, {String? result, bool success = true}) async {
    final m = byId(id);
    if (m == null) return;
    if (m.status == MissionStatus.cancelled) return;
    m.status = success ? MissionStatus.done : MissionStatus.failed;
    m.endedAt = now();
    if (result != null) m.result = result.length > 300 ? '${result.substring(0, 300)}…' : result;
    _handlers.remove(id);
    await _save();
  }

  /// Duraklatma yalnızca görevin yöneticisi destekliyorsa gerçekten yapılır.
  Future<bool> pause(String id) async {
    final m = byId(id);
    final h = _handlers[id];
    if (m == null || m.status != MissionStatus.running || h?.onPause == null) return false;
    h!.onPause!(m);
    m.status = MissionStatus.paused;
    await _save();
    return true;
  }

  Future<bool> resume(String id) async {
    final m = byId(id);
    final h = _handlers[id];
    if (m == null || h?.onResume == null) return false;
    if (m.status != MissionStatus.paused && m.status != MissionStatus.interrupted) return false;
    h!.onResume!(m);
    m.status = MissionStatus.running;
    await _save();
    return true;
  }

  /// Uygulama yeniden açıldığında devam ettirilebilecek görevler için yönetici bağlar.
  void attachHandler(String id, MissionHandler h) => _handlers[id] = h;

  bool canPause(String id) => _handlers[id]?.onPause != null;
  bool canResume(String id) => _handlers[id]?.onResume != null;

  Future<bool> cancel(String id) async {
    final m = byId(id);
    if (m == null || !m.isActive && m.status != MissionStatus.interrupted) return false;
    try {
      _handlers[id]?.onCancel?.call(m);
    } catch (_) {}
    m.status = MissionStatus.cancelled;
    m.endedAt = now();
    _handlers.remove(id);
    await _save();
    return true;
  }

  Future<int> cancelAll() async {
    var n = 0;
    for (final m in List.of(_missions)) {
      if (m.isActive && await cancel(m.id)) n++;
    }
    return n;
  }

  Future<void> clearFinished() async {
    _missions.removeWhere((m) => !m.isActive && m.status != MissionStatus.interrupted);
    await _save();
  }

  String spokenSummary() {
    final a = active;
    final inter = _missions.where((m) => m.status == MissionStatus.interrupted).length;
    if (a.isEmpty && inter == 0) return 'Şu an çalışan görev yok.';
    final parts = <String>[];
    for (final m in a.take(4)) {
      parts.add('${m.title}: ${missionStatusLabels[m.status]!.toLowerCase()}, ${m.progressText}');
    }
    if (inter > 0) parts.add('$inter görev uygulama kapandığı için yarıda kaldı');
    return parts.join('. ');
  }

  String debugJson() => jsonEncode(_missions.map((e) => e.toJson()).toList());
}
