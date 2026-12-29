import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/deep_memory.dart';
import 'package:private_agent/core/negotiation.dart';
import 'package:private_agent/core/spatial_memory.dart';
import 'package:private_agent/core/vision_session.dart';

void main() {
  group('Kamera komutları (Madde 39)', () {
    VisionCommandKind? k(String s) => parseVisionCommand(s)?.kind;
    test('oturum aç / kapat', () {
      expect(k('Jarvis gözlerini aç'), VisionCommandKind.open);
      expect(k('etrafa bak'), VisionCommandKind.open);
      expect(k('Jarvis beni görebiliyor musun?'), VisionCommandKind.openFront);
      expect(k('gözlerini kapat'), VisionCommandKind.close);
    });
    test('kamera kontrolleri', () {
      expect(k('ön kameraya geç'), VisionCommandKind.switchFront);
      expect(k('arka kameraya geç'), VisionCommandKind.switchBack);
      expect(k('biraz yakınlaştır'), VisionCommandKind.zoomIn);
      expect(k('feneri aç'), VisionCommandKind.torchOn);
      expect(k('feneri kapat'), VisionCommandKind.torchOff);
      expect(k('şuraya odaklan'), VisionCommandKind.focus);
      expect(k('geniş açıya geç'), VisionCommandKind.switchWide);
    });
    test('analiz komutları', () {
      expect(k('neler görüyorsun'), VisionCommandKind.describe);
      expect(k('bunu takip et'), VisionCommandKind.track);
      expect(k('bu ürünün üzerinde ne yazıyor'), VisionCommandKind.readText);
      expect(k('qr kodu oku'), VisionCommandKind.scanCode);
      expect(k('mobilyacı modunu aç'), VisionCommandKind.furnitureOn);
      expect(k('mobilyacı modunu kapat'), VisionCommandKind.furnitureOff);
    });
    test('takip ederken haber ver', () {
      final c = parseVisionCommand('Kapıda hareket olursa söyle');
      expect(c?.kind, VisionCommandKind.watch);
      expect(c?.target, contains('kapida'));
      expect(k('bir şey değişirse söyle'), VisionCommandKind.watch);
      expect(k('masadaki telefonun yeri değişirse bildir'), VisionCommandKind.watch);
      expect(k('takibi bırak'), VisionCommandKind.stopWatch);
    });
    test('görsel sorular komut sayılmaz', () {
      expect(parseVisionCommand('elimde ne var'), isNull);
      expect(parseVisionCommand('peki nasıl takacağım'), isNull);
      expect(parseVisionCommand('şimdi oldu mu'), isNull);
    });
  });

  group('Ölçü referansı (Madde 42)', () {
    test('kullanıcının verdiği ölçü doğrulanmış sayılır', () {
      final c = parseReferenceMeasure('bu kapak 60 santim');
      expect(c?.kind, VisionCommandKind.reference);
      expect(c?.target, 'kapak');
      expect(c?.valueMm, 600);
      final d = parseReferenceMeasure('kapağın genişliği 45 cm');
      expect(d?.target, 'kapak');
      expect(d?.valueMm, 450);
      expect(parseReferenceMeasure('dolap 2,4 metre')?.valueMm, 2400);
    });
    test('ölçü sorusu referans değildir', () {
      expect(parseReferenceMeasure('bu kapak kaç santim'), isNull);
      expect(parseReferenceMeasure('60 cm mi'), isNull);
    });
    test('mobilyacı istemi doğrulanmış ve tahmini ölçüyü ayırır', () {
      final f = FurnitureMode()..active = true;
      f.addReference('kapak', 600, DateTime(2026, 12, 29));
      final p = f.promptRules();
      expect(p, contains('kesin ölçü verme'));
      expect(p, contains('kapak: 60 cm (senin verdiğin ölçü)'));
    });
  });

  group('Görsel hafıza ve istem (Madde 40–41)', () {
    test('önceki konuşma isteme girer', () {
      final now = DateTime(2026, 12, 29, 12);
      final m = FrameMemory()..add(VisualObservation(now.subtract(const Duration(seconds: 20)), 'elimde ne var', 'Bir menteşe.'));
      final p = buildVisionPrompt(question: 'nasıl takacağım', now: now, memory: m);
      expect(p, contains('Bir menteşe.'));
      expect(p, contains('olmayan bir şeyi varmış gibi söyleme'));
    });
    test('eski gözlem süresi dolunca düşer', () {
      final now = DateTime(2026, 12, 29, 12);
      final m = FrameMemory(life: const Duration(minutes: 5))..add(VisualObservation(now.subtract(const Duration(minutes: 6)), 'a', 'b'));
      expect(m.contextPrompt(now), isEmpty);
    });
    test('yerel bulgular gerçek güvenle yazılır, etiketsiz nesne yazılmaz', () {
      const f = LocalFindings(objects: [
        DetectedThing(label: 'ev eşyası', confidence: 0.734, left: 0, top: 0, right: 1, bottom: 1),
        DetectedThing(left: 0, top: 0, right: 1, bottom: 1),
      ], codes: ['8690000000000']);
      expect(f.promptLine(), contains('ev eşyası (%73)'));
      expect(f.promptLine(), contains('8690000000000'));
      expect('%'.allMatches(f.promptLine()).length, 1);
    });
    test('merkeze en yakın nesne seçilir', () {
      const a = DetectedThing(trackingId: 1, left: 0, top: 0, right: 0.2, bottom: 0.2);
      const b = DetectedThing(trackingId: 2, left: 0.4, top: 0.4, right: 0.6, bottom: 0.6);
      expect(centralThing([a, b])?.trackingId, 2);
    });
  });

  group('Hareket algılama (Madde 43, 47)', () {
    test('sabit görüntüde uyarı yok, değişince uyarı var', () {
      final d = MotionDetector(confirmFrames: 2, cooldown: const Duration(seconds: 10));
      final still = List<int>.filled(32 * 24, 100);
      final t = DateTime(2026, 12, 29, 12);
      expect(d.feed(still, t).alert, isFalse);
      expect(d.feed(still, t.add(const Duration(milliseconds: 400))).changedRatio, 0);
      final moved = List<int>.from(still);
      for (var i = 0; i < 100; i++) {
        moved[i] = 200;
      }
      final r1 = d.feed(moved, t.add(const Duration(milliseconds: 800)));
      expect(r1.moving, isTrue);
      expect(r1.alert, isFalse);
      final r2 = d.feed(still, t.add(const Duration(milliseconds: 1200)));
      expect(r2.alert, isTrue);
      // bekleme süresi içinde yeni uyarı yok
      d.feed(moved, t.add(const Duration(milliseconds: 1600)));
      expect(d.feed(still, t.add(const Duration(milliseconds: 2000))).alert, isFalse);
    });
    test('parlaklık ızgarası doğru ortalar', () {
      final y = Uint8List(64 * 48);
      for (var i = 0; i < y.length; i++) {
        y[i] = (i % 64) < 32 ? 0 : 200;
      }
      final g = MotionDetector.gridFromLuma(y, 64, 48, 64, cols: 2, rows: 2);
      expect(g, [0, 200, 0, 200]);
    });
  });

  group('Görsel yapay zekâ bütçesi (Madde 47)', () {
    test('kendiliğinden çağrı aralıkla ve değişiklikle sınırlı', () {
      final b = VisionBudget(autoMinInterval: const Duration(seconds: 45), dailyCap: 10);
      final t = DateTime(2026, 12, 29, 12);
      expect(b.allowAuto(t, changedRatio: 0.01), isFalse);
      expect(b.allowAuto(t, changedRatio: 0.2), isTrue);
      b.record(t, auto: true);
      expect(b.allowAuto(t.add(const Duration(seconds: 10)), changedRatio: 0.2), isFalse);
      expect(b.allowAuto(t.add(const Duration(seconds: 50)), changedRatio: 0.2), isTrue);
    });
    test('günlük sınır', () {
      final b = VisionBudget(dailyCap: 4);
      final t = DateTime(2026, 12, 29, 12);
      for (var i = 0; i < 4; i++) {
        b.record(t);
      }
      expect(b.allowUser(t), isFalse);
      expect(b.allowUser(t.add(const Duration(days: 1))), isTrue);
    });
    test('ısınınca kare aralığı uzar, çok ısınınca durur', () {
      expect(frameIntervalForTemperature(35)!.inMilliseconds, 400);
      expect(frameIntervalForTemperature(44)!.inMilliseconds, 2000);
      expect(frameIntervalForTemperature(47), isNull);
    });
  });

  group('Mekânsal hafıza (Madde 45, 101)', () {
    test('nesne anahtarı ekleri atar', () {
      expect(itemKey('matkabı'), 'matkap');
      expect(itemKey('anahtarımı'), 'anahtar');
      expect(itemKey('gözlüğümü'), 'gozluk');
      expect(itemKey('telefonu'), 'telefon');
    });
    test('hatırla komutları', () {
      final a = parseRemember('Jarvis matkabı buraya koyduğumu hatırla');
      expect(a?.itemPhrase, 'matkabı');
      expect(a?.location, isNull);
      final b = parseRemember('anahtarı kapının yanındaki çekmeceye koydum, hatırla');
      expect(b?.itemPhrase, 'anahtarı');
      expect(b?.location, 'kapının yanındaki çekmece');
      expect(parseRemember('bunu hatırla'), isNull);
    });
    test('nereye koymuştum soruları', () {
      expect(parseRecall('Matkabı nereye koymuştum?')?.itemPhrase, 'matkabı');
      expect(parseRecall('anahtarım nerede')?.itemPhrase, 'anahtarım');
      expect(parseRecall('bugün hava nasıl'), isNull);
    });
    test('son görülen yer ile şimdiki yer karıştırılmaz', () async {
      final m = SpatialMemory(persistence: InMemoryPersistence());
      final t = DateTime(2026, 12, 29, 14, 5);
      await m.remember('matkabı', 'çalışma tezgâhının sol tarafı', t, source: 'kamera');
      final it = m.find('matkap');
      expect(it, isNotNull);
      final ans = SpatialMemory.answer(it!, t.add(const Duration(hours: 3)));
      expect(ans, contains('29 Aralık 14:05'));
      expect(ans, contains('çalışma tezgâhının sol tarafı'));
      expect(ans, contains('şu an orada olup olmadığını bilmiyorum'));
      expect(await m.forget('matkabımı'), isTrue);
      expect(m.find('matkap'), isNull);
    });
    test('kayıt yeniden yüklenir', () async {
      final p = InMemoryPersistence();
      final m = SpatialMemory(persistence: p);
      await m.remember('anahtarı', 'kapının yanındaki çekmece', DateTime(2026, 12, 29), source: 'söz');
      final m2 = SpatialMemory(persistence: p);
      await m2.load();
      expect(m2.find('anahtarım')?.location, 'kapının yanındaki çekmece');
    });
  });

  group('Pazarlık hesabı (Madde 82, 99)', () {
    test('para okuma', () {
      expect(parseAmount('12 bin'), 12000);
      expect(parseAmount('12.500 TL'), 12500);
      expect(parseAmount('1,5 milyon'), 1500000);
      expect(parseAmount('12 bin 500'), 12500);
    });
    test('maliyet, liste ve en az kâr → indirim sınırı', () {
      final n = NegotiationState();
      final r = n.handle('pazarlık modunu aç, maliyet 12 bin, liste fiyatı 18 bin, en az yüzde 20 kâr');
      expect(n.active, isTrue);
      expect(n.cost, 12000);
      expect(n.listPrice, 18000);
      expect(n.minMarkupPct, 20);
      expect(r, isNotNull);
      final d = n.handle('en fazla ne kadar indirim yapabilirim');
      expect(d!.text, contains('3.600 TL'));
      expect(d.text, contains('%20'));
      final c = n.handle('15 bine verirsem kâr ne olur');
      expect(c!.text, contains('kâr 3.000 TL'));
      expect(c.text, contains('maliyetin %25'));
      expect(c.text, contains('Taban fiyatın üstünde'));
      final low = n.handle('14 bine verirsem');
      expect(low!.text, contains('altında'));
    });
    test('taksit', () {
      final n = NegotiationState()..handle('maliyet 10 bin, liste fiyatı 12 bin');
      expect(n.handle('6 taksit')!.text, contains('ayda 2.000 TL'));
      expect(n.handle('6 taksit aylık yüzde 3 vade farkı')!.text, contains('toplam 14.160 TL'));
    });
    test('mod kapalıyken ilgisiz cümleyi almaz', () {
      final n = NegotiationState();
      expect(n.handle('15 bine verirsem'), isNull);
      expect(n.handle('bugün hava nasıl'), isNull);
    });
    test('kapatınca rakamlar silinir', () {
      final n = NegotiationState()..handle('maliyet 10 bin');
      n.handle('pazarlık modunu kapat');
      expect(n.active, isFalse);
      expect(n.cost, isNull);
    });
  });
}
