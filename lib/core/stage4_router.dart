import '../comm/turkish_text.dart';
import 'activity_log.dart';
import 'decisions.dart';
import 'dream.dart';
import 'evolution.dart';
import 'ideas.dart';
import 'initiative.dart';
import 'personal_search.dart';
import 'prediction.dart';
import 'scenario.dart';
import 'specialists.dart';
import 'stability.dart';
import 'timeline.dart';

/// Aşama 4'ün dış dünyaya açılan yüzü; gerçeği Stage4Service, testlerde sahtesi.
abstract class Stage4Port {
  ActivityLog get log;
  IdeaBook get ideas;
  ErrorJournal get errors;
  InitiativeState get initiative;
  DreamSettings get dream;
  DreamReport? get lastDream;
  bool get predictionEnabled;
  bool get quiet;
  bool get halted;
  DateTime now();

  /// Yapay zekâya tek istem gönderir; anahtar yoksa / hata olursa null.
  Future<String?> ask(String prompt);
  bool get aiAvailable;

  /// Hafızadan ilgili bağlam (karar, hedef, proje); boşsa ''.
  Future<String> memoryContext(String query);
  Future<String> goalsContext();
  Future<void> rememberDecision(String text);
  List<TimelineEntry> timelineEntries();
  Iterable<SearchDoc> searchDocs();
  InitiativeInputs initiativeInputs();
  List<String> failedTaskTitles();

  Future<void> save();
  Future<void> setPrediction(bool on);
  Future<void> setDream(DreamSettings s);

  /// Uzman görevini MISSION CONTROL'e yazar ve sonucu kaydeder.
  Future<String> startMission(String title);
  Future<void> missionStep(String id, int done, int total, {int tokens});
  Future<void> finishMission(String id, {String? result, bool failed});
}

class Stage4Reply {
  final String speak;
  final bool expectAnswer; // takip dinlemesi
  const Stage4Reply(this.speak, {this.expectAnswer = false});
}

String _strip(String s) => s.replaceAll(RegExp(r'[.!?]+$'), '').trim();

class Stage4Router {
  final Stage4Port p;
  Stage4Router(this.p);

  /// Son kendiliğinden açılan konu (şimdi değil cevabı için).
  String? lastRaisedKey;
  bool lastWasCuriosity = false;

  Future<Stage4Reply?> handle(String raw) async {
    final text = raw.trim();
    final f = trFold(text).replaceAll(RegExp(r'[.!?,;]+$'), '').trim();
    final body = f.replaceFirst(RegExp(r'^(hey |merhaba )?(jarvis|cervis|carvis)[ ,]+'), '');

    // Kendiliğinden açılan konuya "şimdi değil".
    if ((lastRaisedKey != null || lastWasCuriosity) && isNotNow(body)) {
      final st = p.initiative;
      if (lastWasCuriosity) {
        st.curiosityOffUntil = p.now().add(const Duration(days: 3));
      } else {
        st.snoozedUntil = p.now().add(const Duration(hours: 6));
      }
      lastRaisedKey = null;
      lastWasCuriosity = false;
      await p.save();
      return const Stage4Reply('Tamam, şimdilik açmıyorum.');
    }
    lastRaisedKey = null;
    lastWasCuriosity = false;

    // EVOLUTION
    if (RegExp(r'^(kendini|performansini) (degerlendir|analiz et)|^nerede hata yapiyorsun|^neyi yanlis yapiyorsun|^gelisim raporu')
        .hasMatch(body)) {
      final r = evaluate(p.log, p.errors, now: p.now(), failedTasks: p.failedTaskTitles());
      final sug = suggestionsFrom(r);
      return Stage4Reply('${r.spoken()}${sug.isEmpty ? '' : ' Önerim: ${sug.first}'} '
          'Kendi kodumu ve izinlerimi değiştirmem; öneriler sana gelir.');
    }

    // PREDICTION ayarı ve sorgusu
    final predToggle = RegExp(r'^aliskanlik (tahminini|takibini) (ac|kapat)').firstMatch(body);
    if (predToggle != null) {
      final on = predToggle.group(2) == 'ac';
      await p.setPrediction(on);
      return Stage4Reply(on
          ? 'Alışkanlık tahminini açtım. Yalnızca cihazdaki komut ve uygulama kayıtlarına bakarım, buluta göndermem.'
          : 'Alışkanlık tahminini kapattım.');
    }
    if (RegExp(r'^(aliskanliklarim|aliskanliklarim neler|tahminin ne|beni tahmin et|rutinlerim neler)').hasMatch(body)) {
      return Stage4Reply(predictionSummary(findHabits(p.log, now: p.now()), enabled: p.predictionEnabled));
    }

    // Senaryo
    if (RegExp(r'^senaryo( hesapla| simulasyonu| analizi)?\b').hasMatch(body)) {
      return Stage4Reply(scenarioSummary(parseScenario(text)));
    }

    // Fikir motoru
    final ideaAdd = RegExp(r'^(fikir|fikrimi kaydet|bir fikrim var|fikir kaydet)[: ]+(.+)').firstMatch(body);
    if (ideaAdd != null && !body.contains('gelistir')) {
      final orig = _strip(text.replaceFirst(RegExp(r'^.*?(fikir kaydet|fikrimi kaydet|bir fikrim var|fikir)[:\s]+', caseSensitive: false), ''));
      p.ideas.add(orig.isEmpty ? ideaAdd.group(2)! : orig, at: p.now());
      p.log.record(ActivityKind.idea, orig, at: p.now());
      await p.save();
      return Stage4Reply('Fikri kaydettim. Şu an ${p.ideas.ideas.length} fikrin var. Geliştirmek istersen "fikri geliştir" de.');
    }
    if (RegExp(r'^(fikirlerim|fikirlerimi (say|listele|oku))').hasMatch(body)) {
      final l = p.ideas.ideas;
      if (l.isEmpty) return const Stage4Reply('Kayıtlı fikrin yok. "Fikir: ..." diye söyleyebilirsin.');
      return Stage4Reply('${l.length} fikrin var: ${l.take(5).map((i) => i.text).join('; ')}.');
    }
    final dev = RegExp(r'^(.*?)\s*fikri(ni|mi)? gelistir|^fikri gelistir').firstMatch(body);
    if (dev != null) {
      final q = (dev.group(1) ?? '').trim();
      final idea = q.isEmpty ? (p.ideas.ideas.isEmpty ? null : p.ideas.ideas.first) : p.ideas.find(q);
      if (idea == null) return const Stage4Reply('Bu fikri bulamadım. "Fikirlerim" diyerek listeyi duyabilirsin.');
      if (!p.aiAvailable) return const Stage4Reply('Fikir geliştirmek için yapay zekâ anahtarı lazım; Ayarlar\'dan ekleyebilirsin.');
      final a = await p.ask(ideaPrompt(idea, context: await p.memoryContext(idea.text)));
      if (a == null || a.trim().isEmpty) return const Stage4Reply('Yapay zekâdan cevap alamadım, fikir değişmedi.');
      idea.analysis = a.trim();
      idea.analyzedAt = p.now();
      await p.save();
      return Stage4Reply('${a.trim()} Not: internette araştırma yapmadım, bunlar genel bilgi.');
    }

    // Zaman çizelgesi ve TIME MACHINE
    if (RegExp(r'gecen hafta(yla| ile) karsilastir|gecmisle karsilastir|zaman makinesi').hasMatch(body)) {
      return Stage4Reply(compareWeeks(p.log, p.timelineEntries(), now: p.now()));
    }
    if (RegExp(r'(ne yaptim|neler yaptim|ozetimi ver|zaman cizelgesi|ozet cikar)').hasMatch(body)) {
      final r = parseTimelineRange(body) ?? TimelineRange.day;
      return Stage4Reply(summarize(r, p.log, p.timelineEntries(), now: p.now()).spoken());
    }

    // Kişisel arama
    final srch1 = RegExp(r'^(kisisel arama|hafizamda ara|kayitlarimda ara|bul)[: ]+(.+)').firstMatch(body);
    final srch2 = RegExp(r'^(.+?) (hakkinda|ile ilgili) (ne kaydetmistim|neler var|ne yazmistim)').firstMatch(body);
    if (srch1 != null || srch2 != null) {
      final q = srch1 != null ? srch1.group(2)! : srch2!.group(1)!;
      return Stage4Reply(personalSearchSummary(q, personalSearch(q, p.searchDocs())));
    }

    // Uzman ekibi
    final spec = RegExp(r'^(uzmanlara sor|uzman ekibi|ekibe sor|uzmanlarla dusun)[: ]+(.+)').firstMatch(body);
    final one = RegExp(r'^(atlas|midas|forge|nova|sentinel|mira|prime|oracle)(a|e|ya|ye|\x27a|\x27e)? (sor|bak|incele)[: ]+(.+)')
        .firstMatch(body.replaceAll("'", ''));
    if (spec != null || one != null) {
      final task = spec?.group(2) ?? one!.group(4)!;
      final team = one != null ? [specialistByName(one.group(1)!)!] : pickSpecialists(task);
      return Stage4Reply(await _runTeam(task, team));
    }

    // Dijital ikiz ve karar denetimi
    final twin = RegExp(r'^(dijital ikiz|ben olsam ne yapardim|sence ben ne secerdim|karsilastir bakalim)[: ]+(.+)').firstMatch(body);
    if (twin != null) {
      if (!p.aiAvailable) return const Stage4Reply('Bunun için yapay zekâ anahtarı lazım.');
      final a = await p.ask(digitalTwinPrompt(twin.group(2)!, await p.memoryContext(twin.group(2)!)));
      return Stage4Reply(a?.trim().isNotEmpty == true ? a!.trim() : 'Yapay zekâdan cevap alamadım.');
    }
    final dec = RegExp(r'^(karar verdim|kararim|karar|kararimi denetle)[: ]+(.+)').firstMatch(body);
    if (dec != null) {
      final orig = _strip(text.replaceFirst(RegExp(r'^.*?(karar verdim|kararımı denetle|kararimi denetle|kararım|kararim|karar)[:\s]+', caseSensitive: false), ''));
      final d = orig.isEmpty ? dec.group(2)! : orig;
      await p.rememberDecision(d);
      p.log.record(ActivityKind.decision, d, at: p.now());
      await p.save();
      if (!p.aiAvailable) return const Stage4Reply('Kararı hafızaya kaydettim. Hedeflerinle karşılaştırmak için yapay zekâ anahtarı lazım.');
      final a = await p.ask(decisionAuditPrompt(d, await p.goalsContext()));
      return Stage4Reply('Kararı kaydettim. ${a?.trim().isNotEmpty == true ? a!.trim() : 'Hedeflerinle karşılaştıramadım, yapay zekâ cevap vermedi.'}');
    }

    // DREAM
    final dreamToggle = RegExp(r'^(gece bakimini|ruya modunu|gece calismasini) (ac|kapat)').firstMatch(body);
    if (dreamToggle != null) {
      final on = dreamToggle.group(2) == 'ac';
      await p.setDream(p.dream.copyWith(enabled: on));
      return Stage4Reply(on
          ? 'Gece bakımını açtım. Saat ${p.dream.startHour} ile ${p.dream.endHour} arasında, telefon şarjdayken ve uygulama açıkken '
              'hafızayı toparlar, bekleyen işleri ve hataları gözden geçirir, sabah için özet hazırlarım. Ücretli servis kullanmam.'
          : 'Gece bakımını kapattım.');
    }
    if (RegExp(r'^(gece raporu|ruya raporu|gece ne yaptin|sabah ozeti)').hasMatch(body)) {
      final r = p.lastDream;
      if (r == null) return Stage4Reply(p.dream.enabled ? 'Henüz gece bakımı çalışmadı.' : 'Gece bakımı kapalı, rapor yok.');
      return Stage4Reply(r.spoken());
    }

    // INITIATIVE / merak — kullanıcı sorduğunda
    if (RegExp(r'^(gundemin ne|aklinda ne var|bana soyleyecegin bir sey var mi|eksik bir sey var mi)').hasMatch(body)) {
      final topic = pickInitiative(initiativeTopics(p.initiativeInputs(), p.now()), p.initiative, p.now(), quiet: false, halted: false);
      if (topic == null) {
        final cq = curiosityQuestion(p.initiative, p.now(), hasGoals: p.initiativeInputs().hasGoals, quiet: false);
        if (cq != null) {
          p.initiative.lastCuriosity = p.now();
          lastWasCuriosity = true;
          await p.save();
          return Stage4Reply(cq, expectAnswer: true);
        }
        return const Stage4Reply('Şu an açmam gereken bekleyen bir konu görmüyorum.');
      }
      p.initiative.raised[topic.key] = p.now();
      lastRaisedKey = topic.key;
      await p.save();
      return Stage4Reply(topic.text, expectAnswer: true);
    }
    return null;
  }

  /// Uyandırma kelimesinden sonra komut gelmezse: varsa gerçek bir konu.
  Future<String?> spontaneous() async {
    final t = pickInitiative(initiativeTopics(p.initiativeInputs(), p.now()), p.initiative, p.now(),
        quiet: p.quiet, halted: p.halted);
    if (t == null) return null;
    p.initiative.raised[t.key] = p.now();
    lastRaisedKey = t.key;
    await p.save();
    return t.text;
  }

  Future<String> _runTeam(String task, List<Specialist> team) async {
    if (!p.aiAvailable) return 'Uzman ekibi yapay zekâ ile çalışıyor; Ayarlar\'dan anahtar eklemen lazım.';
    if (p.halted) return 'Bütün görevler durdurulmuş; önce "görevlere devam et" demelisin.';
    final id = await p.startMission('Uzman ekibi: $task');
    final total = team.length + (team.length > 1 ? 1 : 0);
    final ctx = await p.memoryContext(task);
    final results = <String, String>{};
    var done = 0;
    for (final s in team) {
      if (p.halted) break;
      final a = await p.ask(specialistUserPrompt(s, task, ctx));
      done++;
      await p.missionStep(id, done, total);
      if (a != null && a.trim().isNotEmpty) results[s.name] = a.trim();
    }
    if (results.isEmpty) {
      await p.finishMission(id, failed: true);
      return 'Uzmanlardan cevap alamadım; yapay zekâ bağlantısını kontrol et.';
    }
    String answer;
    if (results.length == 1) {
      answer = '${results.keys.first}: ${results.values.first}';
    } else {
      final m = await p.ask(mergePrompt(task, results));
      done++;
      await p.missionStep(id, done, total);
      answer = m?.trim().isNotEmpty == true ? m!.trim() : results.entries.map((e) => '${e.key}: ${e.value}').join(' ');
    }
    await p.finishMission(id, result: '${results.keys.join(', ')} çalıştı');
    final names = results.keys.join(', ');
    final missing = team.map((s) => s.name).where((n) => !results.containsKey(n)).toList();
    return '$names görüş verdi${missing.isEmpty ? '' : ', ${missing.join(', ')} cevap vermedi'}. $answer';
  }
}
