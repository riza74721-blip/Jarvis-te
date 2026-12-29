import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/deep_memory.dart';
import 'package:private_agent/core/negotiation.dart';
import 'package:private_agent/core/spatial_memory.dart';
import 'package:private_agent/core/stage3_router.dart';
import 'package:private_agent/core/vision_session.dart';

class FakeVision implements VisionPort {
  bool open_ = false;
  bool front = false;
  bool torch = false;
  String? watch;
  String answer = 'tezgâhın sol tarafı, mavi kutunun yanı';
  final List<String> asked = [];
  @override
  final FurnitureMode furniture = FurnitureMode();
  @override
  bool get isOpen => open_;
  @override
  Future<String> open({bool front = false}) async {
    open_ = true;
    this.front = front;
    return front ? 'ön açık' : 'açık';
  }
  @override
  Future<String> close() async {
    open_ = false;
    return 'kapalı';
  }
  @override
  Future<String> switchFront() async => 'ön';
  @override
  Future<String> switchBack() async => 'arka';
  @override
  Future<String> switchWide() async => 'geniş';
  @override
  Future<String> switchMacro() async => 'makro yok';
  @override
  Future<String> zoomBy(double f) async => 'zoom $f';
  @override
  Future<String> setTorch(bool on) async {
    torch = on;
    return on ? 'fener açık' : 'fener kapalı';
  }
  @override
  Future<String> focusCenter() async => 'odak';
  @override
  String track() => 'takip';
  @override
  String startWatch(String? t) {
    watch = t;
    return 'izliyorum';
  }
  @override
  String stopWatch() {
    watch = null;
    return 'bıraktım';
  }
  @override
  Future<String> ask(String q) async {
    asked.add(q);
    return answer;
  }
  @override
  Future<String?> readTextLocal() async => 'AHŞAP TUTKALI D3';
  @override
  String scanCodes() => 'kod 123';
}

void main() {
  late FakeVision v;
  late Stage3Router r;
  var headset = false;
  final t = DateTime(2026, 12, 29, 15, 30);

  setUp(() {
    v = FakeVision();
    headset = false;
    r = Stage3Router(
      vision: v,
      places: SpatialMemory(persistence: InMemoryPersistence()),
      negotiation: NegotiationState(),
      headset: () async => headset,
      clock: () => t,
    );
  });

  test('gözlerini aç kamerayı açar ve ekranı ister, kapat kapatır', () async {
    final a = await r.handle('Jarvis gözlerini aç');
    expect(v.isOpen, isTrue);
    expect(a!.openScreen, isTrue);
    await r.handle('gözlerini kapat');
    expect(v.isOpen, isFalse);
  });

  test('beni görebiliyor musun ön kamerayı açar', () async {
    await r.handle('beni görebiliyor musun');
    expect(v.front, isTrue);
  });

  test('kamera kapalıyken fener ve "ne görüyorsun" eski akışa kalır', () async {
    expect(await r.handle('feneri aç'), isNull);
    expect(await r.handle('neler görüyorsun'), isNull);
    expect((await r.handle('bunu takip et'))!.speak, contains('gözlerimi açmam gerek'));
  });

  test('kamera açıkken komutlar kameraya gider', () async {
    v.open_ = true;
    expect((await r.handle('feneri aç'))!.speak, 'fener açık');
    expect(v.torch, isTrue);
    await r.handle('kapıda hareket olursa söyle');
    expect(v.watch, contains('kapida'));
    expect((await r.handle('qr kodu oku'))!.speak, 'kod 123');
    final txt = await r.handle('ne yazıyor');
    expect(txt!.speak, contains('AHŞAP TUTKALI D3'));
    await r.handle('neler görüyorsun');
    expect(v.asked, isNotEmpty);
  });

  test('görsel soru yalnızca kamera açıkken ve görüntüye işaret ediyorsa', () async {
    expect(await r.visualFallback('elimde ne var'), isNull);
    v.open_ = true;
    expect(await r.visualFallback('elimde ne var'), isNotNull);
    expect(await r.visualFallback('yarın hava nasıl olacak'), isNull);
    expect(await r.visualFallback("Elif'e mesaj yaz"), isNull);
  });

  test('matkabı buraya koyduğumu hatırla: kamera kapalıyken yer sorar', () async {
    final a = await r.handle('Jarvis matkabı buraya koyduğumu hatırla');
    expect(a!.speak, contains('kamera kapalı'));
    expect(r.places.find('matkap'), isNull);
  });

  test('matkabı buraya koyduğumu hatırla: kamerayla yeri kaydeder, sorunca son kaydı söyler', () async {
    v.open_ = true;
    await r.handle('Jarvis matkabı buraya koyduğumu hatırla');
    final it = r.places.find('matkap');
    expect(it?.location, 'tezgâhın sol tarafı, mavi kutunun yanı');
    expect(it?.source, 'kamera');
    final ans = await r.handle('Matkabı nereye koymuştum?');
    expect(ans!.speak, contains('29 Aralık 15:30'));
    expect(ans.speak, contains('şu an orada olup olmadığını bilmiyorum'));
  });

  test('kamera görmezse yer uydurmaz', () async {
    v.open_ = true;
    v.answer = 'Göremiyorum.';
    final a = await r.handle('anahtarı buraya koyduğumu hatırla');
    expect(a!.speak, contains('net seçemedim'));
    expect(r.places.find('anahtar'), isNull);
  });

  test('kaydı olmayan "nerede" sorusu genel akışa kalır', () async {
    expect(await r.handle('İstanbul nerede'), isNull);
  });

  test('pazarlık hesabı kulaklık yoksa yalnızca ekranda', () async {
    await r.handle('pazarlık modunu aç, maliyet 12 bin, liste fiyatı 18 bin');
    final a = await r.handle('15 bine verirsem');
    expect(a!.speak, contains('Hesap ekranda'));
    expect(a.display, contains('3.000 TL'));
    headset = true;
    final b = await r.handle('15 bine verirsem');
    expect(b!.speak, contains('3.000 TL'));
  });

  test('mobilyacı modunda ölçü referansı doğrulanmış olarak eklenir', () async {
    await r.handle('mobilyacı modunu aç');
    expect(v.furniture.active, isTrue);
    final a = await r.handle('bu kapak 60 santim');
    expect(a!.speak, contains('60 cm'));
    expect(v.furniture.references.single.verified, isTrue);
    await r.handle('mobilyacı modunu kapat');
    expect(v.furniture.references, isEmpty);
  });

  test('mobilyacı modu ve kamera kapalıyken ölçü cümlesi komut sayılmaz', () async {
    expect(await r.handle('bu kapak 60 santim'), isNull);
  });
}
