import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/authority.dart';
import 'package:private_agent/core/core_commands.dart';
import 'package:private_agent/core/deep_memory.dart';
import 'package:private_agent/core/jarvis_core.dart';
import 'package:private_agent/core/mission_control.dart';
import 'package:private_agent/core/soul.dart';
import 'package:private_agent/core/stability.dart';

class _FakeEmbedder implements MemoryEmbedder {
  int calls = 0;
  // "mobilya" ve "dolap" aynı anlam grubunda sayılsın diye basit vektör.
  @override
  Future<List<double>?> embed(String text) async {
    calls++;
    final f = text.toLowerCase();
    final furniture = (f.contains('dolap') || f.contains('mobilya') || f.contains('gardırop')) ? 1.0 : 0.0;
    final food = (f.contains('kahve') || f.contains('çay')) ? 1.0 : 0.0;
    return [furniture, food, 0.1];
  }
}

void main() {
  group('DEEP MEMORY', () {
    late DateTime clock;
    late InMemoryPersistence store;
    DeepMemory make({MemoryEmbedder? e}) =>
        DeepMemory(persistence: store, now: () => clock, embedder: e, shortTermLife: const Duration(days: 14));

    setUp(() {
      clock = DateTime(2026, 12, 29, 10);
      store = InMemoryPersistence();
    });

    test('kayıt kaynak, tarih ve güven düzeyiyle saklanır ve yeniden yüklenir', () async {
      final m = make();
      await m.add('Mutfak dolabı 60 cm derinlikte olacak', layer: MemoryLayer.project, source: 'sohbet');
      await m.add('Kahveyi şekersiz içiyor', layer: MemoryLayer.preference, confidence: MemoryConfidence.inferred);
      final m2 = make();
      await m2.load();
      expect(m2.items.length, 2);
      final pref = m2.items.firstWhere((e) => e.layer == MemoryLayer.preference);
      expect(pref.confidence, MemoryConfidence.inferred);
      expect(pref.createdAt, clock);
      final ctx = m2.buildContextSync('dolap derinliği');
      expect(ctx, contains('Mutfak dolabı'));
      expect(ctx, contains('29.12.2026'));
      expect(ctx, contains('tahmin'));
    });

    test('aynı bilgi tekrar edilince çoğalmaz, tekrar sayısı artar', () async {
      final m = make();
      await m.add('Çayı demli severim', layer: MemoryLayer.preference);
      await m.add('çayı demli severim', layer: MemoryLayer.preference);
      expect(m.items.length, 1);
      expect(m.items.first.hits, 2);
    });

    test('aynı konuda farklı bilgi çelişki olarak işaretlenir; kullanıcı seçer', () async {
      final m = make();
      await m.add('En sevdiğim renk mavi', layer: MemoryLayer.preference, subject: 'en sevdigi renk');
      await m.add('En sevdiğim renk yeşil', layer: MemoryLayer.preference, subject: 'en sevdigi renk');
      expect(m.conflicts.length, 1);
      await m.resolveConflict(m.conflicts.first, keepIncoming: true);
      expect(m.items.map((e) => e.text), ['En sevdiğim renk yeşil']);
      expect(m.conflicts, isEmpty);
    });

    test('kısa süreli kayıt süresi dolunca silinir, tekrarlanan uzun süreliye geçer', () async {
      final m = make();
      await m.add('Bugün markete gittim', layer: MemoryLayer.shortTerm);
      await m.add('Arda ile maç izledik', layer: MemoryLayer.shortTerm);
      await m.add('Arda ile maç izledik', layer: MemoryLayer.shortTerm);
      clock = clock.add(const Duration(days: 20));
      await m.maintain();
      expect(m.items.length, 1);
      expect(m.items.first.layer, MemoryLayer.longTerm);
    });

    test('düzeltme kaynağı "sen düzelttin" yapar; silme ve unutma çalışır', () async {
      final m = make();
      final a = await m.add('Plaka kalınlığı 16 mm', layer: MemoryLayer.work, confidence: MemoryConfidence.inferred);
      await m.update(a.id, text: 'Plaka kalınlığı 18 mm');
      expect(m.items.first.text, 'Plaka kalınlığı 18 mm');
      expect(m.items.first.source, 'sen düzelttin');
      expect(m.items.first.confidence, MemoryConfidence.stated);
      await m.add('Kerem\'in doğum günü 3 Mart', layer: MemoryLayer.people);
      final gone = await m.forgetMatching('Kerem doğum günü');
      expect(gone.length, 1);
      expect(m.items.length, 1);
      await m.wipe();
      expect(m.items, isEmpty);
    });

    test('Türkçe ekli kelimelerle arama bulur (dolabı / dolaplar)', () async {
      final m = make();
      await m.add('Yatak odası dolaplarının kapakları sürgülü olacak', layer: MemoryLayer.project);
      final hits = await m.search('dolap kapakları');
      expect(hits, isNotEmpty);
      expect(hits.first.semantic, isFalse);
    });

    test('anlamsal arama yalnızca gömme servisi verilince kullanılır', () async {
      final emb = _FakeEmbedder();
      final m = make(e: emb);
      await m.add('Gardırop siparişi cuma teslim', layer: MemoryLayer.work);
      final hits = await m.search('mobilya işi');
      expect(hits, isNotEmpty);
      expect(hits.first.semantic, isTrue);
      final noEmb = make();
      await noEmb.add('Gardırop siparişi cuma teslim', layer: MemoryLayer.work);
      expect(await noEmb.search('mobilya işi'), isEmpty);
    });

    test('anlık hafıza yalnızca bellekte, son 24 satır', () async {
      final m = make();
      for (var i = 0; i < 40; i++) {
        m.recordInstant('user', 'mesaj $i');
      }
      expect(m.instant.length, 24);
      expect(m.instant.last.value, 'mesaj 39');
      expect(m.items, isEmpty);
    });

    test('konuşmadan yalnızca açık ifadeler çıkarılır', () {
      expect(DeepMemory.extract('Şunu hatırla: kapı kolu siyah olacak')?.text, 'kapı kolu siyah olacak');
      expect(DeepMemory.extract('Kapı kolu siyah olacak, bunu unutma')?.text, 'Kapı kolu siyah olacak');
      expect(DeepMemory.extract('En sevdiğim yemek mantı')?.layer, MemoryLayer.preference);
      expect(DeepMemory.extract('En sevdiğim yemek mantı')?.subject, 'en sevdigi yemek');
      expect(DeepMemory.extract('Karar verdim, beyaz lake yapacağız')?.layer, MemoryLayer.decision);
      expect(DeepMemory.extract('Yarın tedarikçiyi arayacağım')?.layer, MemoryLayer.pending);
      expect(DeepMemory.extract('Bana yarın saat 9da hatırlat'), isNull);
      expect(DeepMemory.extract('Bugün hava nasıl'), isNull);
    });
  });

  group('Yetki merkezi', () {
    test('JARVIS kendi iznini değiştiremez', () {
      final a = AuthorityCenter();
      expect(a.setGrant(ActionKind.assistantReply, true, origin: GrantOrigin.assistant), isFalse);
      expect(a.isGranted(ActionKind.assistantReply), isFalse);
      expect(a.audit.last, contains('reddedildi'));
    });

    test('seviye 1 serbest, seviye 2 yalnızca izinle, seviye 3 her zaman onay', () {
      final a = AuthorityCenter();
      expect(a.check(ActionKind.research).allowed, isTrue);
      expect(a.check(ActionKind.smartHome).allowed, isFalse);
      a.setGrant(ActionKind.smartHome, true, origin: GrantOrigin.user);
      expect(a.check(ActionKind.smartHome).allowed, isTrue);
      for (final k in [ActionKind.moneyTransfer, ActionKind.purchase, ActionKind.permanentDelete, ActionKind.sendMessage]) {
        final d = a.check(k);
        expect(d.allowed, isFalse, reason: k.name);
        expect(d.needsConfirmation, isTrue, reason: k.name);
      }
      // Seviye 3 izinle bile otomatiğe alınamaz.
      expect(a.setGrant(ActionKind.moneyTransfer, true, origin: GrantOrigin.user), isFalse);
    });

    test('tek komutla her şey durur; seviye 1 dışında hiçbir şey çalışmaz', () {
      final a = AuthorityCenter();
      a.setGrant(ActionKind.assistantReply, true, origin: GrantOrigin.user);
      var stopped = 0;
      a.registerStopHandler(() => stopped++);
      a.registerStopHandler(() => throw StateError('modül çöktü'));
      a.registerStopHandler(() => stopped++);
      a.stopAll();
      expect(stopped, 2, reason: 'bir durdurucu çökse de diğerleri çalışır');
      expect(a.halted, isTrue);
      expect(a.check(ActionKind.assistantReply).allowed, isFalse);
      expect(a.check(ActionKind.research).allowed, isTrue);
      a.resume();
      expect(a.check(ActionKind.assistantReply).allowed, isTrue);
    });

    test('izinler kaydedilip geri yüklenir, seviye 3 yüklenmez', () {
      final a = AuthorityCenter();
      a.setGrant(ActionKind.routine, true, origin: GrantOrigin.user);
      final j = a.toJson();
      (j['grants'] as List).add('moneyTransfer');
      final b = AuthorityCenter()..loadJson(j);
      expect(b.isGranted(ActionKind.routine), isTrue);
      expect(b.isGranted(ActionKind.moneyTransfer), isFalse);
    });
  });

  group('MISSION CONTROL', () {
    test('görev adım, hata ve sonuç kaydeder; uydurma yüzde yok', () async {
      final mc = MissionControl(persistence: InMemoryPersistence());
      final m = await mc.start('WhatsApp\'ı aç', 'ekran_gorevi');
      await mc.step(m.id, done: 3);
      expect(mc.missions.first.progressText, contains('3 adım'));
      expect(mc.missions.first.progressText, isNot(contains('%')));
      await mc.error(m.id, 'Ekran okunamadı');
      await mc.finish(m.id, success: false, result: 'Tamamlanamadı');
      expect(mc.missions.first.status, MissionStatus.failed);
      expect(mc.missions.first.errors, ['Ekran okunamadı']);
    });

    test('uygulama kapanırsa çalışan görev "yarıda kaldı" olarak geri gelir', () async {
      final store = InMemoryPersistence();
      final mc = MissionControl(persistence: store);
      await mc.start('Uzun görev', 'ekran_gorevi');
      final mc2 = MissionControl(persistence: store);
      await mc2.load();
      expect(mc2.missions.first.status, MissionStatus.interrupted);
    });

    test('duraklatma yalnızca görev destekliyorsa; iptal hepsini durdurur', () async {
      final mc = MissionControl(persistence: InMemoryPersistence());
      final a = await mc.start('A', 'x');
      var paused = false;
      final b = await mc.start('B', 'x', handler: MissionHandler(onPause: (_) => paused = true, onCancel: (_) {}));
      expect(await mc.pause(a.id), isFalse);
      expect(await mc.pause(b.id), isTrue);
      expect(paused, isTrue);
      expect(await mc.cancelAll(), 2);
      expect(mc.active, isEmpty);
    });
  });

  group('JARVIS SOUL', () {
    test('karakter kuralları istemde, bilinç iddiası yasak, efendim seyrek', () {
      final p = const JarvisSoul(ownerName: 'Rıza').prompt(userText: 'Bu tasarım güzel olmuş mu?');
      expect(p, contains('Rıza'));
      expect(p, contains('bilince'));
      expect(p, contains('"efendim"'));
      expect(p, contains('memnun etmeye çalışma'));
    });

    test('kısa mesaja kısa cevap ipucu; itiraz yalnızca yeni gerekçeyle', () {
      expect(const JarvisSoul().prompt(userText: 'Selam'), contains('kısa'));
      expect(JarvisSoul.objectionHasNewArgument('Hayır katılmıyorum'), isFalse);
      expect(JarvisSoul.objectionHasNewArgument('Hayır, çünkü plaka 18 mm'), isTrue);
    });
  });

  group('Çekirdek komutlar', () {
    test('her şeyi durdur / devam et', () {
      expect(parseCoreCommand('Jarvis her şeyi durdur')?.kind, CoreCommandKind.stopAll);
      expect(parseCoreCommand('tüm görevleri durdur')?.kind, CoreCommandKind.stopAll);
      expect(parseCoreCommand('görevlere devam et')?.kind, CoreCommandKind.resume);
      expect(parseCoreCommand('müziği durdur'), isNull);
    });

    test('hafıza komutları orijinal Türkçe harfleri korur', () {
      final r = parseCoreCommand('şunu hatırla: Kerem\'in numarası değişti');
      expect(r?.kind, CoreCommandKind.memoryRemember);
      expect(r?.arg, 'Kerem\'in numarası değişti');
      expect(parseCoreCommand('beni saat 8de uyandır hatırlat'), isNull);
      expect(parseCoreCommand('hafızanda ne var')?.kind, CoreCommandKind.memoryOverview);
      expect(parseCoreCommand('görevler ne durumda')?.kind, CoreCommandKind.missionStatus);
      expect(parseCoreCommand('dolap ölçülerini unut')?.kind, CoreCommandKind.memoryForget);
    });
  });

  group('Kararlılık', () {
    test('hata günlüğü yalnızca tür ve modül tutar, içerik yazmaz', () {
      final j = ErrorJournal();
      j.record('comm', StateError('Elif: yarın 5te görüşelim'));
      j.record('comm', StateError('başka özel mesaj'));
      expect(j.records.length, 1);
      expect(j.records.first.count, 2);
      expect(j.toJson().toString(), isNot(contains('Elif')));
    });

    test('kullanım sayacı başarılı ve başarısız istekleri ayrı sayar', () {
      final u = UsageMeter();
      final now = DateTime(2026, 12, 29, 9);
      u.record('gemini', tokens: 120, now: now);
      u.record('gemini', failed: true, now: now);
      expect(u.callsToday(now: now), 1);
      expect(u.tokensToday(now: now), 120);
      expect(u.days.first.failures['gemini'], 1);
      expect(tokensFromUsage({'usage': {'total_tokens': 77}}), 77);
      expect(tokensFromUsage({'choices': []}), 0);
    });

    test('modül haritası: yeni çekirdek çalışıyor, test edilmeyen 24 saat iddiası yok', () {
      ModuleState s(String id) => coreModules.firstWhere((m) => m.id == id).state;
      expect(s('deep_memory'), ModuleState.working);
      expect(s('mission_control'), ModuleState.working);
      expect(s('authority'), ModuleState.working);
      expect(s('stability'), isNot(ModuleState.working));
      for (final m in coreModules.where((m) => m.state != ModuleState.working)) {
        expect(m.plannedVersion, isNotNull, reason: m.id);
      }
    });
  });
}
