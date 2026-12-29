import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/activity_log.dart';
import 'package:private_agent/core/dream.dart';
import 'package:private_agent/core/evolution.dart';
import 'package:private_agent/core/ideas.dart';
import 'package:private_agent/core/initiative.dart';
import 'package:private_agent/core/personal_search.dart';
import 'package:private_agent/core/prediction.dart';
import 'package:private_agent/core/scenario.dart';
import 'package:private_agent/core/specialists.dart';
import 'package:private_agent/core/stability.dart';
import 'package:private_agent/core/stage4_router.dart';
import 'package:private_agent/core/timeline.dart';
import 'package:private_agent/comm/turkish_text.dart';

class FakePort implements Stage4Port {
  @override
  final ActivityLog log = ActivityLog();
  @override
  final IdeaBook ideas = IdeaBook();
  @override
  final ErrorJournal errors = ErrorJournal();
  @override
  InitiativeState initiative = InitiativeState();
  @override
  DreamSettings dream = const DreamSettings();
  @override
  DreamReport? lastDream;
  @override
  bool predictionEnabled = false;
  @override
  bool quiet = false;
  @override
  bool halted = false;
  DateTime clock = DateTime(2026, 12, 29, 10);
  @override
  DateTime now() => clock;
  @override
  bool aiAvailable = true;
  final prompts = <String>[];
  String? Function(String)? answer;
  @override
  Future<String?> ask(String prompt) async {
    prompts.add(prompt);
    return answer == null ? 'cevap ${prompts.length}' : answer!(prompt);
  }

  final decisions = <String>[];
  @override
  Future<String> memoryContext(String query) async => '';
  @override
  Future<String> goalsContext() async => '- Projeler: yeni mobilya atölyesi';
  @override
  Future<void> rememberDecision(String text) async => decisions.add(text);
  @override
  List<TimelineEntry> timelineEntries() => [for (final d in decisions) TimelineEntry(clock, 'karar', d)];
  List<SearchDoc> docs = [];
  @override
  Iterable<SearchDoc> searchDocs() => docs;
  InitiativeInputs inputs = const InitiativeInputs();
  @override
  InitiativeInputs initiativeInputs() => inputs;
  @override
  List<String> failedTaskTitles() => const [];
  int saves = 0;
  @override
  Future<void> save() async => saves++;
  @override
  Future<void> setPrediction(bool on) async => predictionEnabled = on;
  @override
  Future<void> setDream(DreamSettings s) async => dream = s;
  final missionSteps = <int>[];
  bool? missionFailed;
  @override
  Future<String> startMission(String title) async => 'm1';
  @override
  Future<void> missionStep(String id, int done, int total, {int tokens = 0}) async => missionSteps.add(done);
  @override
  Future<void> finishMission(String id, {String? result, bool failed = false}) async => missionFailed = failed;
}

void main() {
  group('etkinlik günlüğü', () {
    test('komut normalize edilir, mesaj içeriği kısaltılır', () {
      final log = ActivityLog();
      log.record(ActivityKind.command, 'Jarvis, feneri aç!');
      log.record(ActivityKind.command, "Elif'e mesaj gönder yarın saat beşte buluşalım");
      expect(log.events[0].text, 'feneri ac');
      expect(log.events[1].text, 'elif e mesaj …');
      expect(log.events[1].text.contains('bulusalim'), isFalse);
    });
    test('düzeltme cümleleri tanınır', () {
      expect(isCorrection('Hayır yanlış anladın'), isTrue);
      expect(isCorrection('öyle demedim'), isTrue);
      expect(isCorrection('hava nasıl'), isFalse);
    });
    test('JSON gidip gelir ve sınır aşılmaz', () {
      final log = ActivityLog(maxEvents: 5);
      for (var i = 0; i < 9; i++) {
        log.record(ActivityKind.command, 'komut $i');
      }
      expect(log.events.length, 5);
      final copy = ActivityLog()..loadJson(log.toJson());
      expect(copy.events.last.text, 'komut 8');
    });
  });

  group('EVOLUTION', () {
    test('tekrarlanan düzeltme ve hata bulunur, kod değiştirme yok', () {
      final now = DateTime(2026, 12, 29);
      final log = ActivityLog();
      for (var i = 0; i < 3; i++) {
        log.record(ActivityKind.command, 'kerem i ara', at: now.subtract(Duration(hours: i + 1)));
        log.record(ActivityKind.correction, 'yanlış kişi', at: now.subtract(Duration(hours: i + 1)).add(const Duration(minutes: 1)));
      }
      final errs = ErrorJournal()
        ..record('whatsapp', StateError('x'), at: now)
        ..record('whatsapp', StateError('y'), at: now);
      final r = evaluate(log, errs, now: now);
      expect(r.commands, 3);
      expect(r.corrections, 3);
      expect(r.findings.any((f) => f.kind == 'correction' && f.text.contains('kerem i ara')), isTrue);
      expect(r.findings.any((f) => f.kind == 'error' && f.count == 2), isTrue);
      expect(suggestionsFrom(r), isNotEmpty);
    });
    test('veri yoksa uydurmaz', () {
      final r = evaluate(ActivityLog(), ErrorJournal(), now: DateTime(2026));
      expect(r.spoken(), contains('yok'));
    });
    test('sürüm geçmişi aynı sürümü tekrar eklemez', () {
      var h = recordVersion([], '1.6.0-tr', DateTime(2026));
      h = recordVersion(h, '1.6.0-tr', DateTime(2026));
      h = recordVersion(h, '1.7.0-tr', DateTime(2026));
      expect(h.map((e) => e['v']), ['1.6.0-tr', '1.7.0-tr']);
    });
  });

  group('PREDICTION', () {
    test('üç farklı günde aynı saatte tekrar eden alışkanlık bulunur', () {
      final log = ActivityLog();
      for (var d = 22; d <= 25; d++) {
        log.record(ActivityKind.appOpen, 'whatsapp', at: DateTime(2026, 12, d, 9, 10));
      }
      log.record(ActivityKind.appOpen, 'youtube', at: DateTime(2026, 12, 23, 21));
      final h = findHabits(log, now: DateTime(2026, 12, 29, 8));
      expect(h.length, 1);
      expect(h.first.what, 'whatsapp');
      expect(h.first.hour, 9);
      expect(predictionSummary(h, enabled: true), contains('kesin değil'));
      expect(predictionSummary(h, enabled: false), contains('kapalı'));
      expect(nextSuggestion(log, now: DateTime(2026, 12, 29, 9))?.what, 'whatsapp');
    });
  });

  group('senaryo', () {
    test('Türkçe sayılar ayrıştırılır', () {
      expect(parseTurkishAmount('200 bin'), 200000);
      expect(parseTurkishAmount('1,5 milyon'), 1500000);
      expect(parseTurkishAmount('45.000'), 45000);
    });
    test('üç durum hesaplanır, varsayım ayrı söylenir', () {
      final i = parseScenario('Senaryo: yatırım 200 bin, aylık gelir 30 bin, aylık gider 10 bin, 2 yıl');
      expect(i.investment, 200000);
      expect(i.monthlyRevenue, 30000);
      expect(i.monthlyCost, 10000);
      expect(i.months, 24);
      final c = simulate(i);
      expect(c.map((e) => e.name), ['iyimser', 'normal', 'kötümser']);
      expect(c[1].monthlyNet, 20000);
      expect(c[1].paybackMonths, 10);
      expect(c[1].totalAfter, 280000);
      expect(c[2].monthlyNet, closeTo(6500, 0.01));
      final s = scenarioSummary(i);
      expect(s, contains('varsayımım'));
      expect(s, contains('Senin verdiğin'));
    });
    test('eksik veriyle hesap uydurmaz', () {
      expect(simulate(parseScenario('senaryo: aylık gelir 30 bin')), isEmpty);
      expect(scenarioSummary(parseScenario('senaryo')), contains('söylemen lazım'));
    });
  });

  group('fikirler, arama, çizelge', () {
    test('fikir bulunur ve kaydedilir', () {
      final b = IdeaBook()
        ..add('mobilya kiralama sitesi')
        ..add('blok bulmaca oyunu');
      expect(b.find('kiralama')?.text, 'mobilya kiralama sitesi');
      final c = IdeaBook()..loadJsonString(b.toJsonString());
      expect(c.ideas.length, 2);
      expect(ideaPrompt(b.ideas.first), contains('araştırma yapmadın'));
    });
    test('kişisel arama kaynak ve tarih verir', () {
      final docs = [
        SearchDoc('not', DateTime(2026, 12, 1), 'Mutfak dolabı ölçüleri 240 cm'),
        SearchDoc('fikir', DateTime(2026, 12, 2), 'oyun fikri'),
      ];
      final h = personalSearch('mutfak dolabının ölçüsü', docs);
      expect(h.length, 1);
      final s = personalSearchSummary('mutfak dolabı', h);
      expect(s, contains('not, 01.12.2026'));
      expect(personalSearchSummary('x', []), contains('Fotoğraf'));
    });
    test('zaman çizelgesi gerçek sayıları söyler', () {
      final log = ActivityLog();
      final now = DateTime(2026, 12, 29, 15);
      log.record(ActivityKind.command, 'a', at: now.subtract(const Duration(hours: 2)));
      log.record(ActivityKind.taskDone, 'b', at: now.subtract(const Duration(hours: 1)));
      log.record(ActivityKind.command, 'eski', at: now.subtract(const Duration(days: 40)));
      final s = summarize(TimelineRange.day, log, [TimelineEntry(now, 'karar', 'atölye kirala')], now: now);
      expect(s.commands, 1);
      expect(s.tasksDone, 1);
      expect(s.spoken(), contains('atölye kirala'));
      expect(summarize(TimelineRange.year, ActivityLog(), [], now: now).spoken(), contains('kayıtlı bir şey yok'));
      expect(parseTimelineRange(trFold('bu hafta ne yaptım')), TimelineRange.week);
    });
  });

  group('uzmanlar ve inisiyatif', () {
    test('göreve göre uzman seçilir, PRIME her zaman var', () {
      final t = pickSpecialists(trFold('mobilya sitesi için bütçe ve maliyet'));
      expect(t.map((s) => s.id), contains('midas'));
      expect(t.last.id, 'prime');
      expect(t.length, lessThanOrEqualTo(3));
      expect(specialists.length, 8);
    });
    test('inisiyatif sessiz saatte ve durdurulmuşken konuşmaz', () {
      final now = DateTime(2026, 12, 29, 10);
      final topics = initiativeTopics(
          InitiativeInputs(pendingItems: [('faturayı öde', now.subtract(const Duration(days: 5)))]), now);
      expect(topics.single.text, contains('5 gündür'));
      final st = InitiativeState();
      expect(pickInitiative(topics, st, now, quiet: true, halted: false), isNull);
      expect(pickInitiative(topics, st, now, quiet: false, halted: true), isNull);
      expect(pickInitiative(topics, st, now, quiet: false, halted: false), isNotNull);
      st.raised[topics.single.key] = now;
      expect(pickInitiative(topics, st, now.add(const Duration(hours: 2)), quiet: false, halted: false), isNull);
    });
    test('merak günde bir, hedef biliniyorsa sorulmaz', () {
      final now = DateTime(2026, 12, 29);
      final st = InitiativeState();
      expect(curiosityQuestion(st, now, hasGoals: true, quiet: false), isNull);
      expect(curiosityQuestion(st, now, hasGoals: false, quiet: false), isNotNull);
      st.lastCuriosity = now;
      expect(curiosityQuestion(st, now.add(const Duration(hours: 3)), hasGoals: false, quiet: false), isNull);
    });
    test('gece bakımı koşulları', () {
      const on = DreamSettings(enabled: true);
      final night = DateTime(2026, 12, 29, 3);
      expect(dreamBlocker(const DreamSettings(), const DeviceState(charging: true), night), 'kapalı');
      expect(dreamBlocker(on, const DeviceState(charging: false, battery: 90), night), 'şarjda değil');
      expect(dreamBlocker(on, const DeviceState(charging: true, battery: 90, temperatureC: 41), night), 'telefon sıcak');
      expect(dreamBlocker(on, const DeviceState(charging: true, battery: 90), DateTime(2026, 12, 29, 14)), 'saat aralığı dışında');
      expect(dreamBlocker(on, const DeviceState(charging: true, battery: 90), night), isNull);
      expect(dreamBlocker(on, const DeviceState(charging: true, battery: 90), night, halted: true), isNotNull);
    });
  });

  group('Aşama 4 yönlendirici', () {
    late FakePort p;
    late Stage4Router r;
    setUp(() {
      p = FakePort();
      r = Stage4Router(p);
    });

    test('fikir kaydet, listele, geliştir', () async {
      expect((await r.handle('Fikir: mobilya kiralama sitesi'))!.speak, contains('kaydettim'));
      expect(p.ideas.ideas.single.text, 'mobilya kiralama sitesi');
      expect((await r.handle('fikirlerim'))!.speak, contains('mobilya kiralama'));
      final dev = await r.handle('kiralama fikrini geliştir');
      expect(dev!.speak, contains('araştırma yapmadım'));
      expect(p.ideas.ideas.single.analysis, isNotNull);
    });
    test('yapay zekâ yoksa geliştirme yapmış gibi davranmaz', () async {
      p.aiAvailable = false;
      await r.handle('fikir: oyun');
      expect((await r.handle('fikri geliştir'))!.speak, contains('anahtar'));
      expect(p.prompts, isEmpty);
    });
    test('uzman ekibi gerçekten ayrı çağrı yapar ve görevi kaydeder', () async {
      final out = await r.handle('uzmanlara sor: mobilya sitesi için bütçe');
      expect(p.prompts.length, 4); // üç uzman (PRIME dahil) + birleştirme
      expect(p.missionSteps, [1, 2, 3, 4]);
      expect(p.missionFailed, isFalse);
      expect(out!.speak, contains('MIDAS'));
    });
    test('uzman cevap vermezse çalışıyor gibi göstermez', () async {
      p.answer = (_) => null;
      final out = await r.handle('uzmanlara sor: bütçe');
      expect(out!.speak, contains('alamadım'));
      expect(p.missionFailed, isTrue);
    });
    test('tek uzman adıyla', () async {
      final out = await r.handle("MIDAS'a sor: kâr marjım düşük mü");
      expect(p.prompts.single, contains('MIDAS'));
      expect(out!.speak, startsWith('MIDAS'));
    });
    test('karar kaydedilir ve hedeflerle karşılaştırılır', () async {
      final out = await r.handle('Karar verdim: ikinci el kamyon alacağım');
      expect(p.decisions.single, 'ikinci el kamyon alacağım');
      expect(p.prompts.single, contains('mobilya atölyesi'));
      expect(out!.speak, startsWith('Kararı kaydettim'));
    });
    test('senaryo, çizelge, arama, değerlendirme', () async {
      expect((await r.handle('senaryo: yatırım 100 bin, aylık gelir 20 bin'))!.speak, contains('Normal'));
      expect((await r.handle('bugün ne yaptım'))!.speak, contains('Bugün'));
      p.docs = [SearchDoc('not', DateTime(2026, 12, 1), 'Kamyon sigortası poliçe numarası')];
      expect((await r.handle('bul: kamyon sigortası'))!.speak, contains('not, 01.12.2026'));
      expect((await r.handle('kendini değerlendir'))!.speak, contains('değiştirmem'));
    });
    test('tahmin varsayılan kapalı, sesle açılır', () async {
      expect((await r.handle('alışkanlıklarım'))!.speak, contains('kapalı'));
      await r.handle('alışkanlık tahminini aç');
      expect(p.predictionEnabled, isTrue);
    });
    test('gece bakımı aç ve rapor', () async {
      expect((await r.handle('gece raporu'))!.speak, contains('kapalı'));
      await r.handle('gece bakımını aç');
      expect(p.dream.enabled, isTrue);
    });
    test('gündem gerçek kayda dayanır, şimdi değil denince susar', () async {
      expect((await r.handle('gündemin ne'))!.speak, contains('hedef'));
      expect((await r.handle('şimdi değil'))!.speak, contains('açmıyorum'));
      expect(p.initiative.curiosityOffUntil, isNotNull);
      p.inputs = InitiativeInputs(pendingItems: [('vergi beyanı', p.clock.subtract(const Duration(days: 4)))], hasGoals: true);
      expect((await r.handle('gündemin ne'))!.speak, contains('vergi beyanı'));
      expect((await r.handle('şimdi değil'))!.speak, contains('açmıyorum'));
      expect(await r.spontaneous(), isNull);
    });
    test('tanımadığı komutta null döner', () async {
      expect(await r.handle('feneri aç'), isNull);
      expect(await r.handle('hava nasıl'), isNull);
    });
  });
}
