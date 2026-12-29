/// Madde 109 — INITIATIVE, Madde 110 — merak. Sabit cümle yok: her konu
/// gerçek bir kayda (bekleyen iş, geliştirilmemiş fikir, tekrarlanan hata,
/// yarım görev) dayanır. Sessiz saatlerde, "şimdi değil" dendikten sonra ve
/// görevler durdurulmuşken hiçbir şey söylenmez.
class InitiativeTopic {
  final String key; // aynı konuyu tekrar açmamak için
  final String text;
  final int weight;
  const InitiativeTopic(this.key, this.text, this.weight);
}

class InitiativeState {
  final Map<String, DateTime> raised; // konu -> son açılma
  DateTime? snoozedUntil;
  DateTime? lastCuriosity;
  DateTime? curiosityOffUntil;
  InitiativeState({Map<String, DateTime>? raised, this.snoozedUntil, this.lastCuriosity, this.curiosityOffUntil})
      : raised = raised ?? {};

  Map<String, dynamic> toJson() => {
        'r': raised.map((k, v) => MapEntry(k, v.millisecondsSinceEpoch)),
        if (snoozedUntil != null) 's': snoozedUntil!.millisecondsSinceEpoch,
        if (lastCuriosity != null) 'c': lastCuriosity!.millisecondsSinceEpoch,
        if (curiosityOffUntil != null) 'co': curiosityOffUntil!.millisecondsSinceEpoch,
      };
  static InitiativeState fromJson(Object? j) {
    if (j is! Map) return InitiativeState();
    DateTime? d(Object? v) => v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;
    return InitiativeState(
      raised: {
        for (final e in ((j['r'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': DateTime.fromMillisecondsSinceEpoch((e.value as num).toInt())
      },
      snoozedUntil: d(j['s']),
      lastCuriosity: d(j['c']),
      curiosityOffUntil: d(j['co']),
    );
  }
}

class InitiativeInputs {
  final List<(String, DateTime)> pendingItems; // (metin, oluşturulma)
  final List<(String, DateTime, bool)> ideas; // (metin, tarih, analiz edildi mi)
  final List<String> repeatedFailures; // evolution bulguları
  final List<String> interruptedTasks;
  final bool hasGoals; // hafızada hedef/proje var mı
  const InitiativeInputs({
    this.pendingItems = const [],
    this.ideas = const [],
    this.repeatedFailures = const [],
    this.interruptedTasks = const [],
    this.hasGoals = false,
  });
}

List<InitiativeTopic> initiativeTopics(InitiativeInputs i, DateTime now) {
  final out = <InitiativeTopic>[];
  for (final (text, at) in i.pendingItems) {
    final days = now.difference(at).inDays;
    if (days >= 3) out.add(InitiativeTopic('bekleyen:$text', '"$text" $days gündür bekliyor. Bitirdin mi, yoksa erteleyelim mi?', days));
  }
  for (final (text, at, analyzed) in i.ideas) {
    final days = now.difference(at).inDays;
    if (!analyzed && days >= 2) {
      out.add(InitiativeTopic('fikir:$text', '"$text" fikrini $days gün önce kaydettin, hiç geliştirmedik. İstersen "fikri geliştir" de.', days ~/ 2));
    }
  }
  for (final f in i.repeatedFailures) {
    out.add(InitiativeTopic('hata:$f', f, 5));
  }
  for (final t in i.interruptedTasks) {
    out.add(InitiativeTopic('gorev:$t', '"$t" görevi yarıda kaldı. Devam edeyim mi?', 6));
  }
  out.sort((a, b) => b.weight.compareTo(a.weight));
  return out;
}

/// Kendiliğinden konu açılabilir mi? Konu aynı gün iki kez açılmaz.
InitiativeTopic? pickInitiative(List<InitiativeTopic> topics, InitiativeState st, DateTime now,
    {required bool quiet, required bool halted}) {
  if (quiet || halted) return null;
  if (st.snoozedUntil != null && now.isBefore(st.snoozedUntil!)) return null;
  for (final t in topics) {
    final last = st.raised[t.key];
    if (last != null && now.difference(last) < const Duration(hours: 24)) continue;
    return t;
  }
  return null;
}

/// Merak sorusu: günde en fazla bir; reddedilirse 3 gün sorulmaz. Hafızada
/// hedef yoksa hedefi sorar; varsa soru sorulmaz (uydurma soru yok).
String? curiosityQuestion(InitiativeState st, DateTime now, {required bool hasGoals, required bool quiet}) {
  if (quiet || hasGoals) return null;
  if (st.curiosityOffUntil != null && now.isBefore(st.curiosityOffUntil!)) return null;
  if (st.lastCuriosity != null && now.difference(st.lastCuriosity!) < const Duration(hours: 24)) return null;
  return 'Bu aralar üzerinde en çok uğraştığın hedef ne? Bilirsem önerilerimi ona göre yaparım.';
}

/// "şimdi değil", "sonra konuşuruz" gibi cevaplar.
bool isNotNow(String folded) =>
    RegExp(r'^(simdi degil|sonra|sonra konusuruz|bosver|bos ver|istemiyorum|konusmak istemiyorum|sus)\b').hasMatch(folded);
