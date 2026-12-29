import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/atlas.dart';
import 'package:private_agent/core/authority.dart';
import 'package:private_agent/core/camera_center.dart';
import 'package:private_agent/core/home_control.dart';
import 'package:private_agent/core/pc_link.dart';
import 'package:private_agent/core/stage6_router.dart';
import 'package:private_agent/core/web_research.dart';

// Canlı sunuculara derleme ortamından ulaşılamadığı için örnek veriler,
// kaynakların belgelenmiş biçimine göre elle yazıldı.

const afadSample = '''[
 {"eventID":"1","location":"Sındırgı (Balıkesir)","latitude":"39.2","longitude":"28.1","depth":"7.0","type":"ML","magnitude":"3.4","country":"Türkiye","province":"Balıkesir","district":"Sındırgı","date":"2026-12-29T03:10:00"},
 {"eventID":"2","location":"Ege Denizi","latitude":"38.5","longitude":"26.0","depth":"10.2","type":"ML","magnitude":"2.1","province":null,"district":null,"date":"2026-12-29T01:00:00"},
 {"eventID":"3","location":"Kale (Malatya)","latitude":"38.4","longitude":"38.7","depth":"5","magnitude":4.6,"date":"2026-12-28T22:30:00"}
]''';

const usgsSample = '''{"type":"FeatureCollection","features":[
 {"properties":{"mag":5.8,"place":"120 km SE of Hualien City, Taiwan","time":1766980000000},"geometry":{"coordinates":[122.4,23.2,15.0]}},
 {"properties":{"mag":4.7,"place":"Kermadec Islands","time":1766970000000},"geometry":{"coordinates":[-177.0,-30.1,35.0]}}
]}''';

const geoSample = '{"results":[{"name":"İzmir","latitude":38.41,"longitude":27.14,"admin1":"İzmir","country":"Türkiye"}]}';

const meteoSample = '''{"current":{"time":"2026-12-29T10:00","temperature_2m":12.4,"weather_code":3,"wind_speed_10m":14.0,"relative_humidity_2m":71},
"daily":{"time":["2026-12-29","2026-12-30","2026-12-31"],"weather_code":[3,61,0],"temperature_2m_max":[14.0,11.2,13.0],
"temperature_2m_min":[7.1,6.0,4.4],"precipitation_probability_max":[10,80,0]}}''';

const tcmbSample = '''<?xml version="1.0" encoding="UTF-8"?>
<Tarih_Date Tarih="29.12.2026" Date="12/29/2026" Bulten_No="2026/245">
<Currency CrossOrder="0" Kod="USD" CurrencyCode="USD"><Unit>1</Unit><Isim>ABD DOLARI</Isim><ForexBuying>42.5010</ForexBuying><ForexSelling>42.5776</ForexSelling></Currency>
<Currency CrossOrder="9" Kod="EUR" CurrencyCode="EUR"><Unit>1</Unit><Isim>EURO</Isim><ForexBuying>49.1000</ForexBuying><ForexSelling>49.1885</ForexSelling></Currency>
<Currency CrossOrder="12" Kod="JPY" CurrencyCode="JPY"><Unit>100</Unit><Isim>JAPON YENİ</Isim><ForexBuying>27.1</ForexBuying><ForexSelling>27.3</ForexSelling></Currency>
</Tarih_Date>''';

const rssSample = '''<?xml version="1.0"?><rss><channel><title>Örnek</title>
<item><title><![CDATA[Belediye yeni köprüyü açtı]]></title><link>https://ornek.tr/1</link><pubDate>Tue, 29 Dec 2026 07:30:00 +0300</pubDate></item>
<item><title>Ekonomi &amp; piyasalar</title><link>https://ornek.tr/2</link><pubDate>Tue, 29 Dec 2026 06:00:00 +0300</pubDate></item>
</channel></rss>''';

const issSample = '{"name":"iss","id":25544,"latitude":41.5,"longitude":30.2,"altitude":417.3,"velocity":27580.1,"timestamp":1766990000}';

const aisSample = '''{"MessageType":"PositionReport","MetaData":{"MMSI":271000001,"ShipName":"ORNEK GEMI  ","latitude":41.1,"longitude":29.05,"time_utc":"2026-12-29 07:00:00.0 +0000 UTC"},
"Message":{"PositionReport":{"Sog":11.3,"Latitude":41.1,"Longitude":29.05}}}''';

const braveSample = '''{"web":{"results":[
 {"title":"Örnek Mobilya <strong>İzmir</strong>","url":"https://ornekmobilya.tr","description":"Mutfak dolabı ve gardırop"},
 {"title":"Bir Başka Atölye","url":"https://baska.tr","description":"Özel ölçü mobilya &amp; tadilat"}
]}}''';

List<Map<String, dynamic>> haSample() => [
      {'entity_id': 'light.salon', 'state': 'off', 'attributes': {'friendly_name': 'Salon lambası'}},
      {'entity_id': 'light.mutfak', 'state': 'on', 'attributes': {'friendly_name': 'Mutfak lambası'}},
      {'entity_id': 'switch.kahve_prizi', 'state': 'off', 'attributes': {'friendly_name': 'Kahve prizi'}},
      {'entity_id': 'climate.salon_klima', 'state': 'cool', 'attributes': {'friendly_name': 'Salon kliması'}},
      {'entity_id': 'lock.on_kapi', 'state': 'locked', 'attributes': {'friendly_name': 'Ön kapı kilidi'}},
      {'entity_id': 'cover.garaj', 'state': 'closed', 'attributes': {'friendly_name': 'Garaj kapısı', 'device_class': 'garage'}},
      {'entity_id': 'cover.salon_perde', 'state': 'open', 'attributes': {'friendly_name': 'Salon perdesi'}},
      {'entity_id': 'sensor.sicaklik', 'state': '21', 'attributes': {'friendly_name': 'Sıcaklık'}},
    ];

class FakePort implements Stage6Port {
  DateTime clock = DateTime(2026, 12, 29, 10, 0);
  final Map<String, String> web = {};
  final List<String> fetched = [];
  GeoPlace? city;
  @override
  String braveKey = '';
  @override
  String aisKey = '';
  bool chat = true;
  String aiAnswer = 'Özet [1].';
  bool ha = false;
  List<HaEntity> states = parseHaStates(haSample());
  final List<HaCall> calls = [];
  bool haAccepts = true;
  bool granted = false;
  PcPairing? pairing;
  PcLinkClient? client;
  bool cont = false;
  final List<String> watched = [];
  List<ShipFix> ships = const [];

  @override
  DateTime now() => clock;
  @override
  Future<String?> fetch(Uri uri, {Map<String, String> headers = const {}}) async {
    fetched.add(uri.toString());
    for (final e in web.entries) {
      if (uri.toString().contains(e.key)) return e.value;
    }
    return null;
  }

  @override
  GeoPlace? get homeCity => city;
  @override
  Future<void> setHomeCity(GeoPlace p) async => city = p;
  @override
  List<NewsFeed> get feeds => const [NewsFeed('Örnek', 'https://ornek.tr/rss')];
  @override
  bool get canChat => chat;
  @override
  Future<String> ask(String system, String user) async => aiAnswer;
  @override
  Future<List<ShipFix>> listenAis(GeoBox box, int seconds) async => ships;
  @override
  bool get haConfigured => ha;
  @override
  List<HaEntity> get haCache => ha ? states : const [];
  @override
  Future<List<HaEntity>?> haStates() async => states;
  @override
  Future<bool> haCall(HaCall c) async {
    calls.add(c);
    return haAccepts;
  }

  bool identityOk = true;
  int identityAsked = 0;
  @override
  Future<bool> confirmIdentity(ActionKind k, String what) async {
    identityAsked++;
    return identityOk;
  }

  @override
  AuthorityDecision check(ActionKind k) {
    final a = AuthorityCenter();
    if (granted) a.setGrant(k, true, origin: GrantOrigin.user);
    return a.check(k);
  }

  @override
  PcPairing? get pc => pairing;
  @override
  PcLinkClient? pcClient() => client;
  @override
  Future<void> unpair() async => pairing = null;
  @override
  bool get continuity => cont;
  @override
  Future<void> setContinuity(bool on) async => cont = on;
  @override
  Future<String> sendFileToPc() async => 'dosya gitti';
  @override
  Future<int> pullInboxNow() async => 0;
  @override
  void watchPcJob(String jobId, String name) => watched.add('$jobId:$name');
}

/// Bilgisayar yardımcısının davranışını taklit eden sahte uç (aynı zarf).
class FakePc {
  final Uint8List key;
  final List<String> ops = [];
  FakePc(this.key);
  Future<String> transport(Uri uri, String body, Duration timeout) async {
    final req = openEnvelope(key, body);
    final op = req['op'] as String;
    ops.add(op);
    Object? result;
    var ok = true;
    String? error;
    switch (op) {
      case 'status':
        result = {'cpu_percent': 12.4, 'ram_percent': 55, 'disk_free_gb': 120.2, 'uptime_hours': 5.2};
      case 'commands':
        result = {'komutlar': ['oyunu_derle', 'yedek_al'], 'uygulamalar': ['vscode']};
      case 'run':
        if ((req['args'] as Map)['name'] == 'oyunu_derle') {
          result = {'job': 'j1'};
        } else {
          ok = false;
          error = 'izinli değil';
        }
      case 'open':
        result = {'opened': (req['args'] as Map)['name']};
      default:
        ok = false;
        error = 'bilinmeyen';
    }
    return sealEnvelope(key, {
      're': req['id'],
      't': req['t'],
      'ok': ok,
      if (ok) 'result': result,
      if (!ok) 'error': error,
    });
  }
}

void main() {
  final now = DateTime(2026, 12, 29, 10, 0);

  group('ATLAS çözücüleri', () {
    test('AFAD: metin sayılar, yer adı, sıralama, filtre', () {
      final q = parseAfadQuakes(afadSample);
      expect(q.length, 3);
      expect(q.first.magnitude, 3.4);
      expect(q.first.place, contains('Sındırgı'));
      expect(filterQuakes(q, placeWord: 'Malatya').single.magnitude, 4.6);
      expect(filterQuakes(q, minMag: 3).length, 2);
      final r = quakeReport(q, now: now, source: 'AFAD');
      expect(r.speak, contains('AFAD'));
      expect(r.detail, contains('tahmin'));
    });

    test('USGS: UTC zaman ve büyüklük', () {
      final q = parseUsgsQuakes(usgsSample);
      expect(q.length, 2);
      expect(q.first.magnitude, 5.8);
      expect(q.first.place, contains('Taiwan'));
    });

    test('deprem tahmini istenirse tahmin yapılmaz', () async {
      final p = FakePort();
      final r = await Stage6Router(p).handle('yarın İstanbul\'da deprem olacak mı');
      expect(r!.speak, kQuakeNoPrediction);
      expect(p.fetched, isEmpty);
    });

    test('hava: konum, bugün ve yarın', () {
      final g = parseGeocode(geoSample)!;
      expect(g.name, 'İzmir');
      final w = parseOpenMeteo(meteoSample)!;
      final today = weatherReport(g, w, now: now);
      expect(today.speak, contains('12'));
      final tomorrow = weatherReport(g, w, now: now, dayOffset: 1);
      expect(tomorrow.speak, contains('80'));
    });

    test('TCMB: kur tablosu ve 100 birimlik yen', () {
      final t = parseTcmbXml(tcmbSample)!;
      expect(t.date, '29.12.2026');
      expect(t.rates['USD']!.sell, closeTo(42.5776, 1e-9));
      expect(t.rates['JPY']!.unit, 100);
      final r = fxReport(t, ['USD'], now: now);
      expect(r.speak, contains('29.12.2026'));
      expect(r.speak, contains('42,58'));
      expect(r.speak, contains('Banka fiyatı farklı'));
    });

    test('RSS: CDATA ve &amp;, başlıklar kaynağın sözü olarak', () {
      final items = parseRss(rssSample, 'Örnek');
      expect(items.length, 2);
      expect(items.first.title, 'Belediye yeni köprüyü açtı');
      expect(items[1].title, 'Ekonomi & piyasalar');
      final r = newsReport(items, now: now);
      expect(r.detail, contains('Örnek'));
    });

    test('uzay istasyonu ve gemi', () {
      final f = parseIss(issSample)!;
      expect(f.lat, 41.5);
      expect(issReport(f, now: now).speak, isNotEmpty);
      final s = parseAisMessage(aisSample)!;
      expect(s.mmsi, 271000001);
      expect(s.name, 'ORNEK GEMI');
      expect(s.speedKn, closeTo(11.3, 1e-9));
      final none = shipReport(const [], kSeaBoxes['bogaz']!, now: now, seconds: 20);
      expect(none.speak, contains('anlamına gelmez'));
    });

    test('yer adı ayıklama', () {
      expect(placeFrom("İzmir'de hava nasıl"), 'İzmir');
      expect(placeFrom("jarvis bursa'da deprem oldu mu"), 'Bursa');
      expect(placeFrom('Ankara hava durumu'), 'Ankara');
      expect(placeFrom('yarın hava nasıl'), isNull);
      expect(placeFrom('Jarvis hava nasıl'), isNull);
    });

    test('arama sonuçları, kaynak listesi', () {
      final hits = parseBraveResults(braveSample);
      expect(hits.length, 2);
      expect(hits.first.title, 'Örnek Mobilya İzmir');
      expect(hits[1].snippet, contains('&'));
      expect(sourcesBlock(hits), contains('[1] Örnek Mobilya İzmir'));
    });
  });

  group('ATLAS komutları (sahte ağ)', () {
    test('hava: şehir yoksa sorar, "şehrim İzmir" kaydeder, sonra söyler', () async {
      final p = FakePort()
        ..web['geocoding-api'] = geoSample
        ..web['api.open-meteo.com'] = meteoSample;
      final r = Stage6Router(p);
      expect((await r.handle('hava nasıl'))!.speak, contains('şehir'));
      final set = await r.handle('şehrim İzmir');
      expect(set!.speak, contains('İzmir'));
      expect(p.city!.name, 'İzmir');
      final w = await r.handle('yarın hava nasıl olacak');
      expect(w!.speak, contains('80'));
    });

    test('deprem: AFAD son 24 saat, veri yoksa uydurmaz', () async {
      final p = FakePort();
      final r = Stage6Router(p);
      final miss = await r.handle('son depremler');
      expect(miss!.speak, contains('ulaşamadım'));
      p.web['deprem.afad.gov.tr'] = afadSample;
      final ok = await r.handle('son depremler');
      expect(ok!.speak, contains('AFAD'));
      expect(p.fetched.last, contains('minmag=2'));
    });

    test('dünyada deprem USGS', () async {
      final p = FakePort()..web['earthquake.usgs.gov'] = usgsSample;
      final r = await Stage6Router(p).handle('dünyada son depremler');
      expect(r!.speak, contains('USGS'));
    });

    test('döviz: kur sorusu, rakam varsa iş defterine bırakır', () async {
      final p = FakePort()..web['tcmb.gov.tr'] = tcmbSample;
      final r = Stage6Router(p);
      expect((await r.handle('dolar kaç lira'))!.speak, contains('42,58'));
      expect(await r.handle('müşteri 500 dolar ödedi'), isNull);
    });

    test('altın ve borsa için uydurma fiyat yok', () async {
      final p = FakePort();
      final a = await Stage6Router(p).handle('gram altın kaç lira');
      expect(a!.speak, isNot(contains('lira ')));
      expect(p.fetched, isEmpty);
    });

    test('haber başlıkları', () async {
      final p = FakePort()..web['ornek.tr/rss'] = rssSample;
      final r = await Stage6Router(p).handle('son haberler neler');
      expect(r!.speak, contains('köprü'));
    });

    test('gemi: anahtar yoksa ayar ekranına yönlendirir, uydurmaz', () async {
      final p = FakePort();
      final r = await Stage6Router(p).handle('boğazda kaç gemi var');
      expect(r!.screen, Stage6Screen.devices);
      p.aisKey = 'x';
      p.ships = [parseAisMessage(aisSample)!];
      final r2 = await Stage6Router(p).handle('boğazda kaç gemi var');
      expect(r2!.speak, contains('1 gemiden'));
    });

    test('rakip araştırması: anahtar yoksa söyler; varsa kaynaklı özet', () async {
      final p = FakePort();
      final r = Stage6Router(p);
      expect((await r.handle('İzmir\'deki mobilya rakiplerimi araştır'))!.screen, Stage6Screen.devices);
      expect(await r.handle('kuantum bilgisayarları araştır'), isNull, reason: 'anahtarsız genel arama eski akışta kalır');
      p.braveKey = 'k';
      p.web['api.search.brave.com'] = braveSample;
      final ok = await r.handle('İzmir\'deki mobilya rakiplerimi araştır');
      expect(ok!.detail, contains('ornekmobilya.tr'));
      expect(ok.detail, contains('Özet [1].'));
    });
  });

  group('akıllı ev', () {
    test('niyet ve eşleştirme', () {
      final all = parseHaStates(haSample());
      final i = parseHomeIntent('salon lambasını aç')!;
      expect(i.action, HomeAction.on);
      final m = matchEntities(i, all);
      expect(m.single, isTrue);
      expect(m.matches.first.id, 'light.salon');
      final c = buildHaCall(i, m.matches.first)!;
      expect('${c.domain}.${c.service}', 'light.turn_on');
      final t = parseHomeIntent('klimayı 23 dereceye ayarla')!;
      expect(t.action, HomeAction.setTemp);
      expect(buildHaCall(t, all.firstWhere((e) => e.domain == 'climate'))!.data['temperature'], 23);
      expect(parseHomeIntent('ön kapıyı kilitle')!.action, HomeAction.lock);
      expect(all.firstWhere((e) => e.id == 'cover.garaj').isSecurity, isTrue);
      final k = parseHomeIntent('mutfağın ışığını kapat')!;
      expect(k.action, HomeAction.off);
      expect(matchEntities(k, all).matches.single.id, 'light.mutfak');
    });

    test('Home Assistant yoksa açtım demez', () async {
      final p = FakePort();
      final r = await Stage6Router(p).handle('salon lambasını aç');
      expect(r!.speak, contains('Home Assistant'));
      expect(r.speak, isNot(contains('açıldı')));
      expect(p.calls, isEmpty);
    });

    test('izin yoksa sorar; evet deyince yapar ve sonucu söyler', () async {
      final p = FakePort()..ha = true;
      final r = Stage6Router(p);
      final q = await r.handle('salon lambasını aç');
      expect(q!.expectAnswer, isTrue);
      expect(p.calls, isEmpty);
      final done = await r.handle('evet');
      expect(done!.speak, 'Salon lambası açıldı.');
      expect(p.calls.single.service, 'turn_on');
    });

    test('izin varsa sormadan yapar; HA reddederse açıldı demez', () async {
      final p = FakePort()
        ..ha = true
        ..granted = true
        ..haAccepts = false;
      final r = await Stage6Router(p).handle('kahve prizini kapat');
      expect(r!.speak, contains('kabul etmedi'));
      expect(r.speak, isNot(contains('kapandı')));
    });

    test('kilit izin açık olsa da her seferinde onay ister', () async {
      final p = FakePort()
        ..ha = true
        ..granted = true;
      final r = Stage6Router(p);
      final q = await r.handle('ön kapıyı kilitle');
      expect(q!.speak, contains('güvenlik'));
      expect(p.calls, isEmpty);
      final no = await r.handle('hayır');
      expect(no!.speak, contains('yapmadım'));
      expect(p.calls, isEmpty);
    });

    test('1.10.0: güvenlik işleminde "evet" yetmez, kimlik doğrulaması da istenir', () async {
      final p = FakePort()
        ..ha = true
        ..granted = true
        ..identityOk = false;
      final r = Stage6Router(p);
      await r.handle('ön kapıyı kilitle');
      final no = await r.handle('evet');
      expect(p.identityAsked, 1);
      expect(p.calls, isEmpty);
      expect(no!.speak, contains('doğrulayamadım'));
      p.identityOk = true;
      await r.handle('ön kapıyı kilitle');
      await r.handle('evet');
      expect(p.identityAsked, 2);
      expect(p.calls, hasLength(1));
    });

    test('güvenlik dışı akıllı ev işleminde kimlik sorulmaz', () async {
      final p = FakePort()
        ..ha = true
        ..granted = true;
      final r = Stage6Router(p);
      await r.handle('mutfağın ışığını kapat');
      expect(p.identityAsked, 0);
    });

    test('birden fazla cihaz uyarsa tahmin etmez', () async {
      final p = FakePort()
        ..ha = true
        ..granted = true;
      final r = await Stage6Router(p).handle('lambayı kapat');
      expect(r!.speak, contains('Birden fazla'));
      expect(p.calls, isEmpty);
    });
  });

  group('bilgisayar bağlantısı', () {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i));
    final nonce = Uint8List.fromList(List<int>.generate(12, (i) => 100 + i));

    test('Python yardımcısıyla aynı şifre (sabit örnek)', () {
      // Python cryptography AESGCM ile üretildi (anahtar 0..31, nonce 100..111).
      final env = jsonEncode({
        'v': 1,
        'n': base64.encode(nonce),
        'c': 'MzmsA1vTdP9cAX3E+AoB33i2dH/uQNEGheudf82UlXik2XDwfCKrKN+BHUyILr7tISC6iUEnJArA0+G3nOBmNnv4GLL0NkbMWRf3hE7fpdkNIHnTZNXx',
      });
      final m = openEnvelope(key, env);
      expect(m['re'], 'abc');
      expect((m['result'] as Map)['name'], 'Masaüstü');
      final mine = jsonDecode(sealEnvelope(key, {'op': 'ping'}, nonce: nonce)) as Map;
      expect(mine['c'], 'MzmxFlvTdO5XDDjKp8VDi47g4Xet+HuhfNEqo68=');
    });

    test('yanlış anahtar ve değiştirilmiş içerik reddedilir', () {
      final env = sealEnvelope(key, {'a': 1});
      final other = Uint8List.fromList(List<int>.filled(32, 7));
      expect(() => openEnvelope(other, env), throwsA(isA<PcLinkError>()));
      final j = jsonDecode(env) as Map<String, dynamic>;
      final c = base64.decode(j['c'] as String)..[0] ^= 1;
      j['c'] = base64.encode(c);
      expect(() => openEnvelope(key, jsonEncode(j)), throwsA(isA<PcLinkError>()));
    });

    test('QR metni', () {
      final k = base64Url.encode(key).replaceAll('=', '');
      final p = parsePairing('jarvispc1|192.168.1.20|8765|$k|Ofis-PC')!;
      expect(p.port, 8765);
      expect(p.name, 'Ofis-PC');
      expect(p.uri.toString(), 'http://192.168.1.20:8765/api');
      expect(parsePairing('jarvispc1|192.168.1.20|8765|kisa|X'), isNull);
      expect(parsePairing('baska|1.2.3.4|1|$k'), isNull);
      expect(parsePairing('jarvispc1|evil host;rm|8765|$k'), isNull);
      expect(PcPairing.fromJson(p.toJson()).key, key);
    });

    test('istemci: eski cevap ve başka isteğin cevabı reddedilir', () async {
      final p = PcPairing('1.2.3.4', 8765, key, 'PC');
      final stale = PcLinkClient(p, (u, b, t) async {
        final req = openEnvelope(key, b);
        return sealEnvelope(key, {'re': req['id'], 't': 0, 'ok': true, 'result': {}});
      });
      await expectLater(stale.call('ping'), throwsA(isA<PcLinkError>()));
      final wrongId = PcLinkClient(p, (u, b, t) async {
        final req = openEnvelope(key, b);
        return sealEnvelope(key, {'re': 'baska', 't': req['t'], 'ok': true, 'result': {}});
      });
      await expectLater(wrongId.call('ping'), throwsA(isA<PcLinkError>()));
    });

    test('komutlar: yalnızca izinli liste, iş takibi, durum', () async {
      final fake = FakePc(key);
      final pairing = PcPairing('1.2.3.4', 8765, key, 'Ofis-PC');
      final port = FakePort()
        ..pairing = pairing
        ..client = PcLinkClient(pairing, fake.transport);
      final r = Stage6Router(port);
      expect((await r.handle('bilgisayarın durumu ne'))!.speak, contains('işlemci yüzde 12'));
      final run = await r.handle('bilgisayarda oyunu derle');
      expect(run!.speak, contains('oyunu_derle'));
      expect(port.watched.single, 'j1:oyunu_derle');
      final notAllowed = await r.handle('bilgisayarda diski biçimlendir çalıştır');
      expect(notAllowed!.speak, contains('izinli listede yok'));
      expect(fake.ops.where((o) => o == 'run').length, 1);
      expect((await r.handle('bilgisayarda vscode aç'))!.speak, contains('vscode'));
    });

    test('eşleşme yoksa söyler; kaldırma onay ister', () async {
      final port = FakePort();
      final r = Stage6Router(port);
      expect((await r.handle('bilgisayarın durumu ne'))!.speak, contains('eşleştirmedin'));
      expect((await r.handle('bilgisayarı eşleştir'))!.screen, Stage6Screen.pair);
      port.pairing = PcPairing('1.2.3.4', 1, key, 'PC');
      final q = await r.handle('bilgisayar bağlantısını kaldır');
      expect(q!.expectAnswer, isTrue);
      expect(port.pairing, isNotNull);
      await r.handle('evet');
      expect(port.pairing, isNull);
    });

    test('devamlılık özeti en fazla 20 tur, ses yok', () {
      final turns = List.generate(30, (i) => {'sen': '$i', 'jarvis': 'ok'});
      final s = handoffSnapshot(turns: turns, openTasks: const ['a'], now: now);
      expect((s['turns'] as List).length, 20);
      expect(s.containsKey('audio'), isFalse);
    });
  });

  group('kamera görüntü yaşı', () {
    test('tarih yoksa canlı denmez; eski görüntü canlı değil', () {
      expect(snapshotAgeNote(const {}, now), contains('doğrulayamam'));
      final old = snapshotAgeNote({'last-modified': 'Mon, 28 Dec 2026 10:00:00 GMT'}, now.toUtc());
      expect(old, contains('canlı değil'));
      expect(isLanCamera('http://192.168.1.50/snap.jpg'), isTrue);
      expect(isLanCamera('https://kamera.ornek.tr/snap.jpg'), isFalse);
    });
  });

  group('çakışma: başka modüllerin komutları buraya düşmez', () {
    for (final c in [
      'müzik aç',
      'wifi aç',
      'feneri aç',
      'gündemin ne',
      'bana haber ver',
      'annemi ara',
      'uzmanlara sor: dükkan açayım mı',
      'mutfak dolabı tasarla 240 genişlik',
      'Kerem\'e mesaj at',
      'YouTube\'u aç',
      'bluetooth kapat',
      'ekranı kapat',
      'alarm kur sabah 7',
      'kamerayı aç',
      'bilgisayar nedir',
      'alarmı kapat',
      'ekranı kilitle',
      'telefonu kilitle',
      'sesi kıs',
      'parlaklığı yüzde 50 yap',
      'televizyonu aç',
      'en iyi oyun bilgisayarı hangisi alayım mı',
      'kuantum bilgisayarları nasıl çalışır',
    ]) {
      test(c, () async {
        final p = FakePort()..ha = true;
        expect(await Stage6Router(p).handle(c), isNull);
        expect(p.calls, isEmpty);
      });
    }
  });

  group('OKU-TR.md örnekleri', () {
    test('belgede yazan her sesli komut bu aşamada karşılanır', () async {
      final key = Uint8List.fromList(List<int>.generate(32, (i) => i));
      final fake = FakePc(key);
      final pairing = PcPairing('1.2.3.4', 8765, key, 'Ofis-PC');
      final p = FakePort()
        ..web['geocoding-api'] = geoSample
        ..web['api.open-meteo.com'] = meteoSample
        ..web['deprem.afad.gov.tr'] = afadSample
        ..web['earthquake.usgs.gov'] = usgsSample
        ..web['tcmb.gov.tr'] = tcmbSample
        ..web['ornek.tr/rss'] = rssSample
        ..web['api.search.brave.com'] = braveSample
        ..braveKey = 'k'
        ..ha = true
        ..granted = true
        ..pairing = pairing
        ..client = PcLinkClient(pairing, fake.transport);
      const examples = [
        'son depremler', 'dünyada büyük deprem var mı', "İzmir'de hava nasıl", 'yarın yağmur yağacak mı', 'dolar kaç',
        'döviz kurları', 'bitcoin kaç', 'haberleri oku', 'uzay istasyonu nerede', 'İstanbul boğazında kaç gemi var',
        'rakiplerimi araştır: Kadıköy mutfak dolabı', 'potansiyel müşteri bul: Kadıköy kafe', 'internette ara: MDF fiyatları',
        'salon lambasını aç', 'klimayı kapat', 'ev cihazlarını listele', 'mutfak ışığı açık mı',
        'bilgisayar durumu', 'bilgisayarda neler çalıştırabilirsin', "bilgisayarda oyunu_derle'yi çalıştır",
        "bilgisayarda vscode'u aç", 'bilgisayara dosya gönder', 'devamlılığı aç', 'devamlılığı kapat',
        'bilgisayar bağlantısını kaldır',
      ];
      final missed = <String>[];
      for (final e in examples) {
        final r = await Stage6Router(p).handle(e);
        if (r == null) missed.add(e);
      }
      expect(missed, isEmpty);
    });
  });
}
