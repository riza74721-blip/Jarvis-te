/// Kararlılık: hata günlüğü ve yapay zekâ kullanım sayacı.
///
/// Hata günlüğüne özel içerik yazılmaz: yalnızca modül adı, hata türü ve
/// zaman. Kullanım sayacı gerçek çağrı sayısını ve sağlayıcının bildirdiği
/// token sayısını tutar; ücret tahmini yapmaz (fiyat sağlayıcı faturasındadır).
library;

class ErrorRecord {
  final String module;
  final String type;
  final DateTime at;
  int count;
  ErrorRecord(this.module, this.type, this.at, {this.count = 1});
  Map<String, dynamic> toJson() => {'m': module, 't': type, 'at': at.toIso8601String(), 'n': count};
  static ErrorRecord fromJson(Map<String, dynamic> j) =>
      ErrorRecord('${j['m']}', '${j['t']}', DateTime.tryParse('${j['at']}') ?? DateTime.now(), count: (j['n'] as num?)?.toInt() ?? 1);
}

class ErrorJournal {
  final List<ErrorRecord> records = [];
  static const maxRecords = 100;

  /// Hata türünü özel içerik taşımayacak şekilde kısaltır.
  static String typeOf(Object error) {
    final t = error.runtimeType.toString();
    return t.length > 60 ? t.substring(0, 60) : t;
  }

  void record(String module, Object error, {DateTime? at}) {
    final type = typeOf(error);
    final now = at ?? DateTime.now();
    for (final r in records) {
      if (r.module == module && r.type == type) {
        r.count++;
        records.remove(r);
        records.insert(0, ErrorRecord(r.module, r.type, now, count: r.count));
        return;
      }
    }
    records.insert(0, ErrorRecord(module, type, now));
    if (records.length > maxRecords) records.removeLast();
  }

  int total() => records.fold(0, (a, r) => a + r.count);

  List<Map<String, dynamic>> toJson() => records.map((e) => e.toJson()).toList();
  void loadJson(List? j) {
    records
      ..clear()
      ..addAll((j ?? const []).whereType<Map>().map((e) => ErrorRecord.fromJson(Map<String, dynamic>.from(e))));
  }
}

class UsageDay {
  final String day; // yyyy-mm-dd
  final Map<String, int> calls = {};
  final Map<String, int> tokens = {};
  final Map<String, int> failures = {};
  UsageDay(this.day);
  Map<String, dynamic> toJson() => {'d': day, 'c': calls, 't': tokens, 'f': failures};
  static UsageDay fromJson(Map<String, dynamic> j) {
    final u = UsageDay('${j['d']}');
    (j['c'] as Map? ?? {}).forEach((k, v) => u.calls['$k'] = (v as num).toInt());
    (j['t'] as Map? ?? {}).forEach((k, v) => u.tokens['$k'] = (v as num).toInt());
    (j['f'] as Map? ?? {}).forEach((k, v) => u.failures['$k'] = (v as num).toInt());
    return u;
  }
}

class UsageMeter {
  final List<UsageDay> days = [];
  static const keepDays = 31;

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  UsageDay _today(DateTime now) {
    final k = dayKey(now);
    if (days.isNotEmpty && days.first.day == k) return days.first;
    final u = UsageDay(k);
    days.insert(0, u);
    if (days.length > keepDays) days.removeLast();
    return u;
  }

  void record(String provider, {int tokens = 0, bool failed = false, DateTime? now}) {
    final u = _today(now ?? DateTime.now());
    if (failed) {
      u.failures[provider] = (u.failures[provider] ?? 0) + 1;
      return;
    }
    u.calls[provider] = (u.calls[provider] ?? 0) + 1;
    if (tokens > 0) u.tokens[provider] = (u.tokens[provider] ?? 0) + tokens;
  }

  int callsToday({DateTime? now}) {
    final k = dayKey(now ?? DateTime.now());
    if (days.isEmpty || days.first.day != k) return 0;
    return days.first.calls.values.fold(0, (a, b) => a + b);
  }

  int tokensToday({DateTime? now}) {
    final k = dayKey(now ?? DateTime.now());
    if (days.isEmpty || days.first.day != k) return 0;
    return days.first.tokens.values.fold(0, (a, b) => a + b);
  }

  int callsLastDays(int n) => days.take(n).fold(0, (a, d) => a + d.calls.values.fold(0, (x, y) => x + y));

  List<Map<String, dynamic>> toJson() => days.map((e) => e.toJson()).toList();
  void loadJson(List? j) {
    days
      ..clear()
      ..addAll((j ?? const []).whereType<Map>().map((e) => UsageDay.fromJson(Map<String, dynamic>.from(e))));
  }
}

/// Yapay zekâ cevabındaki "usage" alanından toplam token sayısını okur.
int tokensFromUsage(Object? decoded) {
  if (decoded is! Map) return 0;
  final u = decoded['usage'];
  if (u is! Map) return 0;
  final total = u['total_tokens'];
  if (total is num) return total.toInt();
  final p = u['prompt_tokens'], c = u['completion_tokens'];
  return ((p is num) ? p.toInt() : 0) + ((c is num) ? c.toInt() : 0);
}
