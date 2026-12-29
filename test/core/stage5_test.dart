import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/ar_furniture.dart';
import 'package:private_agent/core/business.dart';
import 'package:private_agent/core/forge.dart';
import 'package:private_agent/core/furniture.dart';
import 'package:private_agent/core/furniture_export.dart';
import 'package:private_agent/core/furniture_pdf.dart';
import 'package:private_agent/core/sheet_optimizer.dart';
import 'package:private_agent/core/stage5_router.dart';

class FakePort implements Stage5Port {
  DateTime clock = DateTime(2026, 12, 29, 10);
  @override
  final BusinessBook book = BusinessBook();
  @override
  FurnitureProject furniture = FurnitureProject();
  @override
  bool privateAudio = false;
  @override
  bool canChat = true;
  String? clip;
  final asked = <String>[];
  final shared = <String>[];
  final reminders = <String>[];
  Map<String, dynamic> github = {};
  int saves = 0;

  @override
  DateTime now() => clock;
  @override
  Future<String?> ask(String system, String user) async {
    asked.add(user);
    return 'cevap satırı 1\ncevap satırı 2';
  }

  @override
  Future<String?> clipboard() async => clip;
  @override
  Future<dynamic> githubGet(String path) async => github[path];
  @override
  Future<String?> share(String kind) async {
    shared.add(kind);
    return 'proje.$kind';
  }

  @override
  Future<void> addReminder(String title, DateTime due) async => reminders.add('$title @ ${due.day}.${due.month}');
  @override
  void save() => saves++;

  String? arCode = 'UNSUPPORTED_DEVICE_NOT_CAPABLE';
  String? arResult = 'closed';
  final arOpened = <ArPayload>[];
  @override
  Future<String?> arAvailability() async => arCode;
  @override
  Future<String?> openAr(ArPayload payload) async {
    arOpened.add(payload);
    return arResult;
  }
}

void main() {
  group('Plaka optimizasyonu', () {
    test('parçalar plakaya sığar, testere payı ve kırpma düşülür, çakışma yok', () {
      final parts = [for (var i = 0; i < 6; i++) SheetPart('P$i', 700, 500)];
      final l = optimizeSheets(parts, sheetLength: 2800, sheetWidth: 2100, kerf: 4, trim: 10);
      expect(l.sheetCount, 1);
      expect(l.placements.length, 6);
      for (final a in l.placements) {
        expect(a.x + a.w, lessThanOrEqualTo(2800 - 20 + 0.01));
        expect(a.y + a.h, lessThanOrEqualTo(2100 - 20 + 0.01));
        for (final b in l.placements) {
          if (identical(a, b)) continue;
          final overlap = a.x < b.x + b.w + 4 - 0.01 && a.x + a.w + 4 > b.x + 0.01 && a.y < b.y + b.h + 4 - 0.01 && a.y + a.h + 4 > b.y + 0.01;
          expect(overlap, isFalse, reason: '${a.label} ${b.label}');
        }
      }
      expect(l.utilization, closeTo(6 * 700 * 500 / (2800 * 2100), 1e-9));
    });

    test('damarlı parça döndürülmez; sığmayan parça ayrı bildirilir', () {
      final l = optimizeSheets([const SheetPart('uzun', 2200, 300, canRotate: false)], sheetLength: 2800, sheetWidth: 2100);
      expect(l.placements.single.rotated, isFalse);
      final big = optimizeSheets([const SheetPart('dev', 3000, 400, canRotate: false)]);
      expect(big.tooBig.single.label, 'dev');
      expect(big.sheetCount, 0);
    });

    test('fazla parça yeni plakaya geçer', () {
      final l = optimizeSheets([for (var i = 0; i < 5; i++) const SheetPart('yan', 2400, 600)]);
      expect(l.sheetCount, 2);
    });
  });

  group('Mobilya motoru', () {
    test('alt dolap ölçüleri kalınlığa ve kapak boşluğuna göre', () {
      final r = buildFurniture(const FurnitureSpec(FurnitureKind.baseCabinet, 800, 720, 560, doors: 2));
      FurniturePart part(String n) => r.parts.firstWhere((p) => p.name == n);
      expect(part('Yan').length, 720);
      expect(part('Yan').width, 560);
      expect(part('Yan').qty, 2);
      expect(part('Alt tabla').length, 800 - 36);
      expect(part('Üst kuşak').qty, 2);
      expect(part('Arkalık').thickness, 8);
      // (800 - 2*2 - 3) / 2 = 396.5 ; 720 - 4 = 716
      expect(part('Kapak').width, 396.5);
      expect(part('Kapak').length, 716);
      expect(part('Kapak').bandLong, 2);
      final hinges = r.accessories.firstWhere((a) => a.name == 'Menteşe');
      expect(hinges.qty, 4);
      expect(r.accessories.any((a) => a.name.startsWith('Tezgâh')), isTrue);
    });

    test('16 mm gövdede iç ölçü değişir; çekmeceli dolapta ray boyu derinlikten', () {
      final r = buildFurniture(const FurnitureSpec(FurnitureKind.baseCabinet, 600, 720, 560, drawers: 3),
          m: const MaterialSettings(bodyThickness: 16));
      expect(r.parts.firstWhere((p) => p.name == 'Alt tabla').length, 600 - 32);
      expect(r.parts.firstWhere((p) => p.name == 'Çekmece önü').qty, 3);
      expect(r.accessories.any((a) => a.name.contains('500 mm')), isTrue);
      expect(railLength(560), 500);
      expect(railLength(200), 250);
    });

    test('gardırop: bölme, askı borusu, uzun kapakta 5 menteşe', () {
      final r = buildFurniture(const FurnitureSpec(FurnitureKind.wardrobe, 1800, 2400, 600));
      expect(r.parts.any((p) => p.name == 'Ara dikme'), isTrue);
      expect(r.parts.any((p) => p.name == 'Baza'), isTrue);
      final doors = r.parts.firstWhere((p) => p.name == 'Kapak');
      expect(doors.qty, 4);
      expect(hingesFor(doors.length), 5);
      expect(r.accessories.firstWhere((a) => a.name == 'Askı borusu').unit, 'metre');
    });

    test('iç kapı plakaya girmez; kanat ölçüsü boşluktan', () {
      final t = projectTotals(const [FurnitureSpec(FurnitureKind.interiorDoor, 900, 2100, 150)], const MaterialSettings());
      expect(t.layouts, isEmpty);
      final leaf = t.results.first.parts.firstWhere((p) => p.name == 'Kapı kanadı');
      expect(leaf.width, 900 - 80 - 6);
      expect(leaf.length, 2100 - 40 - 13);
    });

    test('bant metrajı kenar + fire, proje toplamı adetle çarpılır', () {
      const p = FurniturePart('Kapak', 700, 400, 2, 'kapak', 18, bandLong: 2, bandShort: 2, bandKind: 'kalin');
      expect(p.bandMm, 2 * (2 * 730 + 2 * 430));
      final one = projectTotals(const [FurnitureSpec(FurnitureKind.wallCabinet, 600, 720, 320)], const MaterialSettings());
      final three = projectTotals(const [FurnitureSpec(FurnitureKind.wallCabinet, 600, 720, 320, quantity: 3)], const MaterialSettings());
      expect(three.bandMeters['kalin']!, closeTo(one.bandMeters['kalin']! * 3, 0.2));
      expect(three.accessories['Menteşe']!.qty, one.accessories['Menteşe']!.qty * 3);
    });

    test('maliyet yalnızca girilen fiyatlarla; eksikler ayrı', () {
      final t = projectTotals(const [FurnitureSpec(FurnitureKind.wallCabinet, 600, 720, 320)], const MaterialSettings());
      final c = costReport(t, {'plaka:govde': 1800, accessoryPriceKey('Menteşe'): 40});
      expect(c.complete, isFalse);
      expect(c.known, 1800 * t.layouts['govde']!.sheetCount + 40 * 2);
      expect(c.missing.any((l) => l.label == 'Kulp'), isTrue);
    });

    test('konuşmadan ölçü: cm, mm, etiketli', () {
      final a = parseFurnitureSpec('alt dolap 80x72x56 2 kapaklı')!;
      expect([a.width, a.height, a.depth, a.doors], [800, 720, 560, 2]);
      final b = parseFurnitureSpec('gardırop genişlik 1800 mm yükseklik 240 derinlik 60')!;
      expect([b.width, b.height, b.depth], [1800, 2400, 600]);
      final c = parseFurnitureSpec('banyo dolabı hesapla')!;
      expect(c.width, 800);
      expect(parseFurnitureSpec('bugün hava nasıl'), isNull);
      expect(parsePriceSetting('menteşe fiyatı 45')!.key, 'aksesuar:mentese');
      expect(parsePriceSetting('plaka fiyatı 1.850 lira')!.price, 1850);
      expect(parsePriceSetting('kapak bandı metresi 20 tl')!.key, 'bant:kalin');
    });
  });

  group('Dışa aktarma', () {
    final t = projectTotals(const [FurnitureSpec(FurnitureKind.baseCabinet, 800, 720, 560, doors: 2)], const MaterialSettings());

    test('CSV Excel için BOM ve noktalı virgül', () {
      final csv = cutListCsv(t, project: 'Elif mutfak');
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('Yan;720;560;2;Gövde;18;1;0'));
    });

    test('DXF geçerli bölümler ve her parça için dikdörtgen', () {
      final dxf = layoutDxf(t);
      expect(dxf, startsWith('0\nSECTION\n2\nENTITIES'));
      expect(dxf.trim(), endsWith('EOF'));
      final placed = t.layouts.values.fold<int>(0, (a, l) => a + l.placements.length);
      final sheets = t.sheetCount;
      expect('0\nLINE\n'.allMatches(dxf).length, 4 * (placed + sheets));
      expect(dxf, isNot(contains('ş')));
    });

    test('OBJ: her kutu 8 köşe 6 yüz', () {
      final r = t.results.first;
      final obj = assemblyObj(r, explode: 100);
      expect('\nv '.allMatches(obj).length, 8 * r.boxes.length);
      expect('\nf '.allMatches(obj).length, 6 * r.boxes.length);
    });

    test('proje OBJ: köşe numaraları dosya boyunca sürer', () {
      final two = projectTotals(const [
        FurnitureSpec(FurnitureKind.wallCabinet, 600, 720, 320),
        FurnitureSpec(FurnitureKind.wallCabinet, 400, 720, 320),
      ], const MaterialSettings());
      final obj = projectObj(two);
      final boxes = two.results.fold<int>(0, (a, r) => a + r.boxes.length);
      final maxIndex = RegExp(r'^f (.+)$', multiLine: true)
          .allMatches(obj)
          .expand((m) => m.group(1)!.split(' ').map(int.parse))
          .reduce((a, b) => a > b ? a : b);
      expect(maxIndex, 8 * boxes);
      expect('\ng '.allMatches(obj).length, 2);
    });

    test('teklif taslak, KDV ve eksik fiyat yazılır', () {
      final c = costReport(t, {'plaka:govde': 1000});
      final q = quoteText(customer: 'Elif', totals: t, cost: c, markupPct: 50, vatPct: 20, date: DateTime(2026, 12, 29));
      expect(q, contains('taslak'));
      expect(q, contains('Fiyat eksik'));
      expect(q, contains('KDV %20'));
    });

    test('PDF üretilir (Türkçe yazı tipiyle)', () async {
      final font = File('assets/fonts/DejaVuSans.ttf').readAsBytesSync();
      final bold = File('assets/fonts/DejaVuSans-Bold.ttf').readAsBytesSync();
      final bytes = await furniturePdf(
          font: ByteData.sublistView(Uint8List.fromList(font)),
          boldFont: ByteData.sublistView(Uint8List.fromList(bold)),
          project: 'Şule mutfak',
          totals: t,
          cost: costReport(t, {}));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(5000));
    });
  });

  group('İş defteri', () {
    test('alan tanıma ve tarih ayrıştırma', () {
      expect(detectArea('mutfak dolabi istiyor'), 'mobilya');
      expect(detectArea('web sitesi yaptiracak'), 'yazilim');
      expect(detectArea('hirdavat siparisi'), 'yapi_market');
      final now = DateTime(2026, 12, 29, 9);
      expect(parseDueDate('3 gun sonra', now), DateTime(2027, 1, 1, 10));
      expect(parseDueDate('15 ocak', now), DateTime(2027, 1, 15, 10));
      expect(parseDueDate('yarin', now)!.day, 30);
    });

    test('kâr zarar alanlara göre, tedarikçi fiyatında en son fiyat', () {
      final b = BusinessBook();
      final d = DateTime(2026, 12, 10);
      b.ledger.addAll([
        LedgerEntry(d, true, 20000, 'mobilya', ''),
        LedgerEntry(d, false, 8000, 'mobilya', ''),
        LedgerEntry(d, true, 5000, 'yazilim', ''),
        LedgerEntry(DateTime(2026, 11, 1), true, 99999, 'mobilya', ''),
      ]);
      final pl = b.profitLoss(DateTime(2026, 12), DateTime(2027));
      expect(pl['mobilya']!.income, 20000);
      expect(pl['mobilya']!.expense, 8000);
      expect(profitLossText(pl, 'Bu ay'), contains('Toplam kâr 17.000 TL'));
      b.prices.addAll([
        SupplierPrice('beyaz sunta', 'Kerem', 1900, DateTime(2026, 12, 1)),
        SupplierPrice('beyaz sunta', 'Kerem', 1850, DateTime(2026, 12, 20)),
        SupplierPrice('beyaz sunta', 'Elif Ahşap', 1880, DateTime(2026, 12, 5)),
      ]);
      final ps = b.pricesFor('beyaz sunta');
      expect(ps.map((p) => p.price), [1850, 1880]);
      final again = BusinessBook()..loadJsonString(b.toJsonString());
      expect(again.ledger.length, 4);
      expect(again.prices.length, 3);
    });
  });

  group('FORGE', () {
    test('komut ayrıştırma ve depo adı', () {
      expect(parseForge('kod yaz: flutter sayaç')!.task, ForgeTask.write);
      expect(parseForge('panodaki kodu incele')!.usesClipboard, isTrue);
      expect(parseForge('derleme hatasını analiz et')!.task, ForgeTask.buildLog);
      expect(parseForge('bugün ne yapalım'), isNull);
      final r = parseRepoRef('github incele flutter/samples')!;
      expect('${r.owner}/${r.repo}', 'flutter/samples');
      expect(parseRepoRef('https://github.com/elif/proje.git deposunu incele')!.repo, 'proje');
    });

    test('depo özeti yalnızca API verisinden', () {
      final s = repoFacts({
        'full_name': 'elif/proje',
        'description': 'Deneme',
        'stargazers_count': 12,
        'open_issues_count': 3,
        'pushed_at': '2026-12-01T10:00:00Z',
        'license': {'spdx_id': 'MIT'},
      }, {
        'Dart': 900,
        'Kotlin': 100
      }, {
        'tag_name': 'v1.0'
      });
      expect(s, contains('12 yıldız'));
      expect(s, contains('Dart %90'));
      expect(s, contains('MIT'));
      expect(s, contains('v1.0'));
    });
  });

  group('Aşama 5 yönlendirici', () {
    test('mobilya: ölçü ekler, ekranı açar, rakam söylemez', () async {
      final p = FakePort();
      final r = Stage5Router(p);
      final a = (await r.handle('alt dolap 80x72x56 2 kapaklı hesapla'))!;
      expect(a.screen, Stage5Screen.furniture);
      expect(p.furniture.items.single.width, 800);
      expect(a.speak, contains('plaka'));
      expect(a.speak, isNot(contains('TL')));
      final list = (await r.handle('kesim listesi'))!;
      expect(list.speak, contains('parça'));
    });

    test('maliyet: kulaklık yoksa sesli okunmaz; teklif kâr payı ister, göndermez', () async {
      final p = FakePort();
      final r = Stage5Router(p);
      await r.handle('üst dolap 60x72x32');
      expect((await r.handle('plaka fiyatı 1800'))!.speak, contains('1.800 TL'));
      final c = (await r.handle('mobilya maliyeti'))!;
      expect(c.speak, contains('kulaklık'));
      expect(c.speak, contains('Fiyatı girilmeyenler'));
      p.privateAudio = true;
      expect((await r.handle('mobilya maliyeti'))!.speak, contains('Bilinen maliyet'));
      final ask = (await r.handle('teklif hazırla'))!;
      expect(ask.expectAnswer, isTrue);
      final q = (await r.handle("Şule'nin için teklif hazırla kâr yüzde 30"))!;
      expect(q.screen, Stage5Screen.text);
      expect(q.detail, contains('taslak'));
      expect(q.speak, contains('Göndermedim'));
      expect(p.furniture.customer, 'Şule\'nin'.split('\'').first);
    });

    test('paylaşım dosya oluşturur ve hedefi kullanıcıya bırakır', () async {
      final p = FakePort();
      final r = Stage5Router(p);
      expect((await r.handle('pdf olarak paylaş'))!.speak, contains('ürün yok'));
      await r.handle('vestiyer 90x190x35');
      final s = (await r.handle('excel olarak paylaş'))!;
      expect(p.shared, ['csv']);
      expect(s.speak, contains('sen seç'));
    });

    test('iş defteri: müşteri, durum, takip, stok, gelir', () async {
      final p = FakePort();
      final r = Stage5Router(p);
      expect((await r.handle('müşteri ekle: Elif, mutfak dolabı istiyor'))!.speak, contains('mobilya müşterisi'));
      expect(p.furniture.items, isEmpty);
      expect((await r.handle('Elif teklif verildi'))!.speak, contains('teklif verildi'));
      expect((await r.handle("Elif'i 3 gün sonra ara"))!.speak, contains('01.01.2027'));
      expect(p.reminders.single, contains('Elif'));
      expect((await r.handle('stok ekle 12 plaka beyaz sunta'))!.speak, contains('12 plaka'));
      await r.handle('beyaz sunta en az 5 olsun');
      final used = (await r.handle('8 plaka beyaz sunta kullandım'))!;
      expect(used.speak, contains('kalan 4'));
      expect(used.speak, contains('azaldı'));
      expect((await r.handle('gelir: 15 bin, mobilya, Elif mutfak'))!.speak, contains('15.000 TL'));
      await r.handle('gider: 4 bin malzeme mobilya');
      final pl = (await r.handle('bu ay kâr zarar'))!;
      expect(pl.detail, contains('kâr 11.000 TL'));
      expect(pl.speak, isNot(contains('11.000')));
    });

    test('alacak, ödeme ve tedarikçi karşılaştırması', () async {
      final p = FakePort();
      final r = Stage5Router(p);
      expect((await r.handle('fatura hatırlat: Kerem 8 bin 15 ocak'))!.speak, contains('15.01.2027'));
      expect((await r.handle('Kerem ödedi'))!.speak, contains('8.000 TL'));
      expect(p.book.ledger.single.income, isTrue);
      await r.handle('fiyat kaydet: Kerem Kereste, beyaz sunta 1850');
      final s = (await r.handle('fiyat kaydet: Elif Ahşap, beyaz sunta 1800'))!;
      expect(s.speak, contains('En ucuz Elif Ahşap'));
    });

    test('FORGE: pano boşsa söyler; yapay zekâ yoksa uydurmaz; GitHub erişilemezse söyler', () async {
      final p = FakePort();
      final r = Stage5Router(p);
      expect((await r.handle('panodaki kodu incele'))!.speak, contains('Panoda'));
      p.clip = 'void main() {}';
      final rev = (await r.handle('panodaki kodu incele'))!;
      expect(rev.detail, contains('cevap'));
      expect(rev.speak, contains('çalıştırmadım'));
      p.canChat = false;
      expect((await r.handle('kod yaz: sayaç'))!.speak, contains('yapay zekâ'));
      expect((await r.handle('github incele elif/yok'))!.speak, contains('ulaşamadım'));
      p.github['repos/elif/proje'] = {'full_name': 'elif/proje', 'stargazers_count': 1, 'open_issues_count': 0};
      final g = (await r.handle('github incele elif/proje'))!;
      expect(g.speak, contains('elif/proje'));
    });

    test('AR desteklemeyen telefonda dürüstçe söylenir, internet araştırması bırakılır', () async {
      final p0 = FakePort();
      final r = Stage5Router(p0);
      expect((await r.handle('artırılmış gerçeklikle odama yerleştir'))!.speak, contains('desteklemiyor'));
      expect(p0.arOpened, isEmpty);
      // 1.9.0: internet araştırması Aşama 6'ya geçti; Aşama 5 bu cümleyi bırakır.
      expect(await r.handle('rakip analizi yap'), isNull);
      expect(await r.handle('bugün hava nasıl'), isNull);
      for (final other in ['domates 20 lira', 'annemi ara', 'yarın saat 9 da uyandır', 'whatsapptan Elif\'e yaz geliyorum',
        'kapıyı kapat', 'müzik aç', 'ya fiyatlar yüzde 20 artarsa', 'taban fiyat 5000']) {
        expect(await r.handle(other), isNull, reason: other);
      }
    });
  });

  group('AR (1.10.0)', () {
    test('kutular mm olarak, z>=0 ve gerçek ölçüde hazırlanır', () {
      const spec = FurnitureSpec(FurnitureKind.baseCabinet, 800, 720, 560, doors: 2);
      final res = buildFurniture(spec);
      final pl = arPayloadFor(spec, res);
      expect(pl.count, greaterThan(4));
      expect(pl.boxes.length, pl.count * 6);
      for (var i = 0; i < pl.count; i++) {
        expect(pl.boxes[i * 6 + 2], greaterThanOrEqualTo(0), reason: 'z');
        expect(pl.boxes[i * 6 + 1], greaterThanOrEqualTo(0), reason: 'y');
      }
      // Gövde genişliği tasarımdaki 800 mm ile aynı kalmalı (ölçek uydurulmaz).
      expect(pl.width, closeTo(800, 1));
      expect(pl.height, closeTo(720, 1));
      expect(pl.boards, contains(1)); // kapak
      expect(pl.boards, contains(2)); // arkalık
      expect(pl.label, contains('800×720'));
    });

    test('üst dolap varsayılan yükseklikte gösterilir ve etikette yazar', () {
      const spec = FurnitureSpec(FurnitureKind.wallCabinet, 600, 720, 320);
      final pl = arPayloadFor(spec, buildFurniture(spec));
      final ys = [for (var i = 0; i < pl.count; i++) pl.boxes[i * 6 + 1]];
      expect(ys.reduce((a, b) => a < b ? a : b), closeTo(1450, 0.01));
      expect(pl.label, contains('varsayılan'));
    });

    test('ARCore kodları doğru sınıflanır', () {
      expect(arSupportFrom('SUPPORTED_INSTALLED'), ArSupport.ready);
      expect(arSupportFrom('SUPPORTED_NOT_INSTALLED'), ArSupport.needsInstall);
      expect(arSupportFrom('SUPPORTED_APK_TOO_OLD'), ArSupport.needsInstall);
      expect(arSupportFrom('UNSUPPORTED_DEVICE_NOT_CAPABLE'), ArSupport.unsupported);
      expect(arSupportFrom('UNKNOWN_TIMED_OUT'), ArSupport.unknown);
      expect(arSupportFrom(null), ArSupport.unknown);
      expect(arResultText('no_camera'), contains('Kamera izni'));
      expect(arResultText('error:X'), contains('hata'));
    });

    test('destekli telefonda son mobilya AR ekranına gider', () async {
      final p = FakePort()..arCode = 'SUPPORTED_INSTALLED';
      final r = Stage5Router(p);
      expect((await r.handle('odama yerleştir'))!.speak, contains('önce bir mobilya'));
      expect(p.arOpened, isEmpty);
      await r.handle('alt dolap 80x72x56 2 kapaklı');
      final rep = (await r.handle('odama yerleştir'))!;
      expect(p.arOpened, hasLength(1));
      expect(p.arOpened.single.width, closeTo(800, 1));
      expect(rep.speak, contains('metreyle'));
      p.arResult = 'no_camera';
      expect((await r.handle('odada göster'))!.speak, contains('Kamera izni'));
    });

    test('kurulum gerekiyorsa da açılır; bilinmiyorsa açılmaz', () async {
      final p = FakePort()..arCode = 'SUPPORTED_NOT_INSTALLED';
      final r = Stage5Router(p);
      await r.handle('alt dolap 80x72x56 2 kapaklı');
      await r.handle('odama yerleştir');
      expect(p.arOpened, hasLength(1));
      p.arCode = 'UNKNOWN_ERROR';
      expect((await r.handle('odama yerleştir'))!.speak, contains('kontrol edemedim'));
      expect(p.arOpened, hasLength(1));
    });

    test('"AR destekleniyor mu" sadece kontrol eder', () async {
      final p = FakePort()..arCode = 'SUPPORTED_INSTALLED';
      final r = Stage5Router(p);
      expect((await r.handle('ar destekleniyor mu'))!.speak, contains('destekliyor'));
      expect(p.arOpened, isEmpty);
    });

    test('AR kelimeleri başka komutları yakalamaz', () async {
      final p = FakePort()..arCode = 'SUPPORTED_INSTALLED';
      final r = Stage5Router(p);
      for (final t in ['kitapları aç', 'bar aç', 'garajı aç', 'arayı aç', 'şarkı aç']) {
        await r.handle(t);
      }
      expect(p.arOpened, isEmpty);
    });
  });
}
