import 'activity_log.dart';

/// Madde 105 — zaman çizelgesi, Madde 89 — TIME MACHINE. Etkinlik günlüğü,
/// hafıza kayıtları ve bitmiş görevlerden gerçek özet çıkarır.
enum TimelineRange { day, week, month, year }

const timelineRangeLabels = {
  TimelineRange.day: 'bugün',
  TimelineRange.week: 'bu hafta',
  TimelineRange.month: 'bu ay',
  TimelineRange.year: 'bu yıl',
};

DateTime rangeStart(TimelineRange r, DateTime now) => switch (r) {
      TimelineRange.day => DateTime(now.year, now.month, now.day),
      TimelineRange.week => DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1)),
      TimelineRange.month => DateTime(now.year, now.month),
      TimelineRange.year => DateTime(now.year),
    };

/// Dış kaynaklardan gelen tarihli kayıt (hafıza kararı, görev, fikir...).
class TimelineEntry {
  final DateTime at;
  final String category; // karar | görev | proje | not | fikir | hatırlatma
  final String text;
  const TimelineEntry(this.at, this.category, this.text);
}

class TimelineSummary {
  final TimelineRange range;
  final int commands;
  final int tasksDone;
  final int tasksFailed;
  final Map<String, List<String>> byCategory;
  const TimelineSummary(this.range, this.commands, this.tasksDone, this.tasksFailed, this.byCategory);

  bool get empty => commands == 0 && tasksDone == 0 && tasksFailed == 0 && byCategory.isEmpty;

  String spoken() {
    final label = timelineRangeLabels[range]!;
    if (empty) return '${label[0].toUpperCase()}${label.substring(1)} kayıtlı bir şey yok.';
    final b = StringBuffer('${label[0].toUpperCase()}${label.substring(1)}: $commands komut');
    if (tasksDone > 0) b.write(', $tasksDone görev bitti');
    if (tasksFailed > 0) b.write(', $tasksFailed görev başarısız');
    b.write('. ');
    for (final c in byCategory.entries) {
      b.write('${c.key[0].toUpperCase()}${c.key.substring(1)} (${c.value.length}): ${c.value.take(3).join('; ')}. ');
    }
    return b.toString().trim();
  }
}

TimelineSummary summarize(TimelineRange r, ActivityLog log, List<TimelineEntry> entries, {required DateTime now}) {
  final from = rangeStart(r, now);
  final evs = log.since(from).toList();
  final cats = <String, List<String>>{};
  for (final e in entries.where((e) => !e.at.isBefore(from) && !e.at.isAfter(now))) {
    (cats[e.category] ??= []).add(e.text);
  }
  return TimelineSummary(
    r,
    evs.where((e) => e.kind == ActivityKind.command).length,
    evs.where((e) => e.kind == ActivityKind.taskDone).length,
    evs.where((e) => e.kind == ActivityKind.taskFailed).length,
    cats,
  );
}

TimelineRange? parseTimelineRange(String folded) {
  if (RegExp(r'\b(bugun|bu gun)\b').hasMatch(folded)) return TimelineRange.day;
  if (folded.contains('bu hafta') || folded.contains('haftalik')) return TimelineRange.week;
  if (folded.contains('bu ay') || folded.contains('aylik ozet')) return TimelineRange.month;
  if (folded.contains('bu yil') || folded.contains('yillik')) return TimelineRange.year;
  return null;
}

/// TIME MACHINE: bu haftayı geçen haftayla gerçek sayılarla karşılaştırır.
String compareWeeks(ActivityLog log, List<TimelineEntry> entries, {required DateTime now}) {
  final thisStart = rangeStart(TimelineRange.week, now);
  final lastStart = thisStart.subtract(const Duration(days: 7));
  int count(Iterable<ActivityEvent> e, ActivityKind k) => e.where((x) => x.kind == k).length;
  final cur = log.since(thisStart).toList();
  final prev = log.since(lastStart).where((e) => e.at.isBefore(thisStart)).toList();
  final curDec = entries.where((e) => e.category == 'karar' && !e.at.isBefore(thisStart)).length;
  final prevDec = entries.where((e) => e.category == 'karar' && !e.at.isBefore(lastStart) && e.at.isBefore(thisStart)).length;
  if (cur.isEmpty && prev.isEmpty && curDec == 0 && prevDec == 0) return 'Karşılaştıracak kadar kayıt yok.';
  return 'Bu hafta ${count(cur, ActivityKind.command)} komut, ${count(cur, ActivityKind.taskDone)} biten görev, $curDec karar. '
      'Geçen hafta ${count(prev, ActivityKind.command)} komut, ${count(prev, ActivityKind.taskDone)} biten görev, $prevDec karar.';
}
