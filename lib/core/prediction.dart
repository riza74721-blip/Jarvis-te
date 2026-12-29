import 'activity_log.dart';

/// Madde 75 — PREDICTION. Yalnızca kullanıcının açtığı ve cihazdaki etkinlik
/// günlüğünden çıkan alışkanlıklar. Sonuç her zaman "tahmin" olarak söylenir.
class HabitGuess {
  final String what; // normalize komut veya uygulama adı
  final ActivityKind kind;
  final int hour;
  final int days; // kaç farklı günde görüldü
  final bool weekdaysOnly;
  const HabitGuess(this.what, this.kind, this.hour, this.days, {this.weekdaysOnly = false});

  String spoken() {
    final when = '${hour.toString().padLeft(2, '0')}:00 civarı';
    final verb = kind == ActivityKind.appOpen ? '"$what" uygulamasını açıyorsun' : '"$what" diyorsun';
    return 'Son ${days} gündür ${weekdaysOnly ? 'hafta içi ' : ''}$when genelde $verb.';
  }
}

/// En az [minDays] farklı günde aynı saatte (±1) tekrar eden işleri bulur.
List<HabitGuess> findHabits(ActivityLog log, {required DateTime now, int minDays = 3, int lookbackDays = 21}) {
  final from = now.subtract(Duration(days: lookbackDays));
  final groups = <String, Map<int, Set<String>>>{}; // anahtar -> saat -> gün
  final kinds = <String, ActivityKind>{};
  for (final e in log.since(from)) {
    if (e.kind != ActivityKind.command && e.kind != ActivityKind.appOpen) continue;
    if (e.text.isEmpty) continue;
    final key = '${e.kind.name}|${e.text}';
    kinds[key] = e.kind;
    final day = '${e.at.year}-${e.at.month}-${e.at.day}';
    (groups[key] ??= {}).putIfAbsent(e.at.hour, () => <String>{}).add(day);
  }
  final out = <HabitGuess>[];
  for (final g in groups.entries) {
    int? bestHour;
    var bestDays = <String>{};
    for (final h in g.value.keys) {
      final days = <String>{...?g.value[h], ...?g.value[h - 1], ...?g.value[h + 1]};
      if (days.length > bestDays.length) {
        bestHour = h;
        bestDays = days;
      }
    }
    if (bestHour == null || bestDays.length < minDays) continue;
    final weekdays = bestDays.every((d) {
      final p = d.split('-').map(int.parse).toList();
      return DateTime(p[0], p[1], p[2]).weekday <= 5;
    });
    out.add(HabitGuess(g.key.split('|').sublist(1).join('|'), kinds[g.key]!, bestHour, bestDays.length,
        weekdaysOnly: weekdays && bestDays.length >= 4));
  }
  out.sort((a, b) => b.days.compareTo(a.days));
  return out;
}

/// Önümüzdeki saat için öneri: bu saatte genelde yapılan, bugün henüz yapılmamış iş.
HabitGuess? nextSuggestion(ActivityLog log, {required DateTime now}) {
  final today = DateTime(now.year, now.month, now.day);
  final doneToday = log.since(today).map((e) => '${e.kind.name}|${e.text}').toSet();
  for (final h in findHabits(log, now: now)) {
    if ((h.hour - now.hour).abs() > 1) continue;
    if (h.weekdaysOnly && now.weekday > 5) continue;
    if (doneToday.contains('${h.kind.name}|${h.what}')) continue;
    return h;
  }
  return null;
}

String predictionSummary(List<HabitGuess> habits, {required bool enabled}) {
  if (!enabled) return 'Alışkanlık tahmini kapalı. Ayarlar, JARVIS CORE bölümünden açabilirsin; açmadan alışkanlıklarını incelemem.';
  if (habits.isEmpty) return 'Henüz düzenli bir alışkanlık görmedim; en az üç farklı günde tekrar etmesi gerekiyor.';
  return 'Tahminim şu, kesin değil: ${habits.take(3).map((h) => h.spoken()).join(' ')}';
}
