import 'activity_log.dart';
import 'stability.dart';

/// Madde 73 — EVOLUTION. Gerçek kayıtlardan performans değerlendirmesi ve
/// öneri listesi üretir. Kaynak kodunu değiştirmez, kendini güncellemez,
/// güvenlik sınırlarına ve izinlere dokunmaz: öneriler kullanıcıya gider.
class EvolutionFinding {
  final String kind; // correction | error | ai | task | missing
  final String text; // kullanıcıya söylenecek kısa gözlem
  final int count;
  const EvolutionFinding(this.kind, this.text, this.count);
}

class EvolutionReport {
  final int commands;
  final int corrections;
  final List<EvolutionFinding> findings;
  final DateTime from;
  const EvolutionReport(this.commands, this.corrections, this.findings, this.from);

  String spoken() {
    if (commands == 0) return 'Son iki haftada değerlendirecek kadar komut yok.';
    final b = StringBuffer('Son iki haftada $commands komut aldım');
    b.write(corrections == 0 ? ', beni hiç düzeltmedin. ' : ', $corrections kez düzelttin. ');
    if (findings.isEmpty) {
      b.write('Tekrarlayan bir sorun görmedim.');
    } else {
      b.write('Dikkatimi çekenler: ');
      b.write(findings.take(3).map((f) => f.text).join(' '));
    }
    return b.toString().trim();
  }
}

/// Bir düzeltmeden hemen önceki komutu bulur (JARVIS neyi yanlış yaptı).
String? _commandBefore(List<ActivityEvent> evs, int i) {
  for (var j = i - 1; j >= 0 && j >= i - 3; j--) {
    if (evs[j].kind == ActivityKind.command) return evs[j].text;
  }
  return null;
}

EvolutionReport evaluate(ActivityLog log, ErrorJournal errors, {required DateTime now, List<String> failedTasks = const []}) {
  final from = now.subtract(const Duration(days: 14));
  final evs = log.since(from).toList();
  final commands = evs.where((e) => e.kind == ActivityKind.command).length;
  final corrections = <String, int>{};
  var corrCount = 0;
  for (var i = 0; i < evs.length; i++) {
    if (evs[i].kind != ActivityKind.correction) continue;
    corrCount++;
    final c = _commandBefore(evs, i);
    if (c != null && c.isNotEmpty) corrections[c] = (corrections[c] ?? 0) + 1;
  }
  final findings = <EvolutionFinding>[];
  final sortedCorr = corrections.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  for (final e in sortedCorr.where((e) => e.value >= 2).take(3)) {
    findings.add(EvolutionFinding('correction', '"${e.key}" komutunda ${e.value} kez düzeltildim.', e.value));
  }
  // Aynı modülde tekrar eden hatalar (ErrorJournal zaten türüne göre sayar).
  final errs = errors.records.where((r) => !r.at.isBefore(from) && r.count >= 2).toList()
    ..sort((a, b) => b.count.compareTo(a.count));
  for (final r in errs.take(3)) {
    findings.add(EvolutionFinding('error', '${r.module} bölümünde ${r.count} kez ${r.type} hatası oldu.', r.count));
  }
  final failedTaskCounts = <String, int>{};
  for (final t in failedTasks) {
    failedTaskCounts[t] = (failedTaskCounts[t] ?? 0) + 1;
  }
  for (final e in failedTaskCounts.entries.where((e) => e.value >= 2).take(2)) {
    findings.add(EvolutionFinding('task', '"${e.key}" görevi ${e.value} kez başarısız oldu.', e.value));
  }
  findings.sort((a, b) => b.count.compareTo(a.count));
  return EvolutionReport(commands, corrCount, findings, from);
}

/// Bulgulardan kullanıcıya önerilecek iyileştirmeler. Uygulamak kullanıcının
/// kararıdır; JARVIS kendi kodunu ya da iznini değiştirmez.
List<String> suggestionsFrom(EvolutionReport r) {
  final out = <String>[];
  for (final f in r.findings) {
    switch (f.kind) {
      case 'correction':
        out.add('${f.text} Bu komutu nasıl anlamamı istediğini bir kez söylersen hafızama kaydederim.');
      case 'error':
        out.add('${f.text} Geliştirici raporuna eklenmeli.');
      case 'task':
        out.add('${f.text} Bu görevi "bunu öğren" ile bir kez gösterirsen adımları kaydederim.');
    }
  }
  return out;
}

/// Sürüm geçmişi: uygulama her açıldığında sürüm değiştiyse eklenir.
List<Map<String, dynamic>> recordVersion(List<Map<String, dynamic>> history, String version, DateTime at) {
  if (history.isNotEmpty && history.last['v'] == version) return history;
  return [
    ...history,
    {'v': version, 't': at.millisecondsSinceEpoch}
  ];
}
