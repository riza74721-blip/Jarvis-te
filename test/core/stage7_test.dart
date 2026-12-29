import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/authority.dart';
import 'package:private_agent/core/battery_guard.dart';
import 'package:private_agent/core/identity.dart';
import 'package:private_agent/core/offline_core.dart';
import 'package:private_agent/core/stage7_router.dart';

class FakePort implements Stage7Port {
  String? clip;
  Map<String, dynamic>? info = {
    'securityPatch': '2026-11-01', 'deviceSecure': true, 'sdk': 36, 'battery': 15, 'charging': false,
    'powerSave': false, 'totalRam': 4 * 1024 * 1024 * 1024, 'availRam': 1 << 30, 'cores': 8, 'online': true, 'validated': true,
  };
  Map<String, dynamic>? perms = {'granted': ['android.permission.RECORD_AUDIO'], 'accessibility': false};
  @override
  final IdentityGuard identity = IdentityGuard();
  @override
  BatteryPolicy battery = const BatteryPolicy();
  int saves = 0;
  @override
  DateTime now() => DateTime(2026, 12, 29, 10);
  @override
  Future<String?> clipboard() async => clip;
  @override
  Future<Map<String, dynamic>?> deviceInfo() async => info;
  @override
  Future<Map<String, dynamic>?> permissions() async => perms;
  @override
  void save() => saves++;
}

void main() {
  group('Hesap makinesi (internetsiz)', () {
    test('Türkçe sözlü işlemler', () {
      expect(calculate('12 artı 5 çarpı 3')!.value, 27);
      expect(calculate('100 bölü 8')!.value, 12.5);
      expect(calculate("200'ün yüzde 18'i")!.value, closeTo(36, 1e-9));
      expect(calculate('yüzde 20 1500')!.value, closeTo(300, 1e-9));
      expect(calculate('2 üzeri 10')!.value, 1024);
      expect(calculate('144 karekök')!.value, 12);
      expect(calculate('(3 artı 4) çarpı 2 kaç eder')!.value, 14);
      expect(calculate('2,5 çarpı 4')!.value, 10);
      expect(calculate('1.250 artı 750')!.value, 2000);
    });
    test('hesap olmayan ve zararlı girdiler reddedilir', () {
      expect(calculate('2026'), isNull);
      expect(calculate('merhaba nasılsın'), isNull);
      expect(calculate('5 bölü 0'), isNull);
      expect(calculate('import dart:io'), isNull);
      expect(calculate('2 artı'), isNull);
    });
    test('sayı biçimi Türkçe', () {
      expect(formatNumber(1234567), '1.234.567');
      expect(formatNumber(12.5), '12,5');
      expect(formatNumber(-3000), '-3.000');
    });
  });

  group('Kimlik (IDENTITY)', () {
    test('PIN düz metin saklanmaz ve doğrulanır', () {
      final g = IdentityGuard();
      expect(g.setPin('1234'), isNotNull); // ardışık
      expect(g.setPin('0000'), isNotNull); // aynı rakam
      expect(g.setPin('12'), isNotNull);
      expect(g.setPin('4071'), isNull);
      final j = g.toJson().toString();
      expect(j.contains('4071'), isFalse);
      g.mode = IdentityMode.appPin;
      final g2 = IdentityGuard()..loadJson(g.toJson());
      expect(g2.verify('4071', DateTime(2026)), PinCheck.ok);
      expect(g2.verify('4072', DateTime(2026)), PinCheck.wrong);
      expect(g2.enabled, isTrue);
    });
    test('5 yanlış denemede 5 dakika kilit', () {
      final g = IdentityGuard()..setPin('4071');
      final t = DateTime(2026, 12, 29, 10);
      for (var i = 0; i < 4; i++) {
        expect(g.verify('9999', t), PinCheck.wrong);
      }
      expect(g.verify('9999', t), PinCheck.lockedOut);
      expect(g.verify('4071', t.add(const Duration(minutes: 2))), PinCheck.lockedOut);
      expect(g.verify('4071', t.add(const Duration(minutes: 6))), PinCheck.ok);
    });
    test('yalnızca kritik işlemler doğrulama ister', () {
      final g = IdentityGuard()..mode = IdentityMode.deviceLock;
      expect(g.requiresAuth(ActionKind.permanentDelete), isTrue);
      expect(g.requiresAuth(ActionKind.securityChange), isTrue);
      expect(g.requiresAuth(ActionKind.research), isFalse);
      expect(g.requiresAuth(ActionKind.smartHome), isFalse);
      g.mode = IdentityMode.off;
      expect(g.requiresAuth(ActionKind.permanentDelete), isFalse);
    });
    test('PIN olmadan PIN modu açılmış sayılmaz', () {
      final g = IdentityGuard()..loadJson({'mode': 'appPin'});
      expect(g.mode, IdentityMode.off);
      expect(g.enabled, isFalse);
    });
  });

  group('Pil koruması', () {
    test('şarjda hiç tasarruf yok, düşük pilde var', () {
      const p = BatteryPolicy();
      expect(decideBattery(const BatterySnapshot(percent: 5, charging: true), p), BatteryState.normal);
      expect(decideBattery(const BatterySnapshot(percent: 15), p), BatteryState.saving);
      expect(decideBattery(const BatterySnapshot(percent: 60), p), BatteryState.normal);
      expect(decideBattery(const BatterySnapshot(percent: 60, systemSaver: true), p), BatteryState.saving);
      expect(decideBattery(const BatterySnapshot(percent: 60, temperature: 46), p), BatteryState.saving);
      expect(decideBattery(const BatterySnapshot(percent: 5), const BatteryPolicy(enabled: false)), BatteryState.normal);
      expect(decideBattery(const BatterySnapshot(), p), BatteryState.normal);
    });
    test('ayar kaydı', () {
      final p = BatteryPolicy.fromJson(const BatteryPolicy(enabled: false, threshold: 30).toJson());
      expect(p.enabled, isFalse);
      expect(p.threshold, 30);
    });
  });

  group('Yerel model önerisi', () {
    test('RAM e göre kademe', () {
      const gb = 1024 * 1024 * 1024;
      expect(adviseLocalModel(totalRamBytes: 3 * gb, cores: 8).tier, 'yok');
      expect(adviseLocalModel(totalRamBytes: 4 * gb, cores: 8).tier, 'kucuk');
      expect(adviseLocalModel(totalRamBytes: 8 * gb, cores: 8).tier, 'orta');
      expect(adviseLocalModel(totalRamBytes: 12 * gb, cores: 8).tier, 'buyuk');
    });
  });

  group('Aşama 7 yönlendirici', () {
    test('bağlantı kontrolü cümleden ve panodan', () async {
      final p = FakePort();
      final r = Stage7Router(p);
      final a = (await r.handle('bu bağlantı güvenli mi: http://ziraat-onay.xyz/giris'))!;
      expect(a.speak, contains('yüksek'));
      expect(a.speak, contains('kesin hüküm değil'));
      p.clip = 'şuna bak https://www.trendyol.com/kampanya';
      final b = (await r.handle('panodaki bağlantıyı kontrol et'))!;
      expect(b.speak, contains('garanti etmez'));
    });
    test('mesaj kontrolü panodan; pano boşsa söyler', () async {
      final p = FakePort();
      final r = Stage7Router(p);
      expect((await r.handle('panodaki mesajı kontrol et'))!.speak, contains('Panoda bir şey yok'));
      p.clip = 'Sayın müşterimiz IBAN numaramız değişti, ödemeyi aşağıdaki hesaba yapın.';
      expect((await r.handle('panodaki mesajı kontrol et'))!.speak, contains('yüksek'));
      expect((await r.handle('bu mesaj dolandırıcılık mı: yarın görüşürüz kanka'))!.speak, contains('belirgin bir tehlike'));
    });
    test('güvenlik durumu ve izinler', () async {
      final p = FakePort()..info = {'securityPatch': '2025-01-01', 'deviceSecure': false, 'sdk': 34};
      final r = Stage7Router(p);
      final s = (await r.handle('güvenlik durumu'))!;
      expect(s.screen, Stage7Screen.security);
      expect(s.speak, contains('ekran kilidi'));
      expect(s.speak, contains('kimlik koruması kapalı'));
      expect((await r.handle('izinlerimi kontrol et'))!.speak, contains('Mikrofon'));
      expect((await r.handle('güvenlik güncellemesi var mı'))!.speak, contains('yama'));
      p.info = null;
      expect((await r.handle('güvenlik yaması'))!.speak, contains('okuyamadım'));
    });
    test('PIN sesle söylenmez; koruma sesle kapatılmaz', () async {
      final r = Stage7Router(FakePort());
      final a = (await r.handle('pinim 4071 olsun'))!;
      expect(a.screen, Stage7Screen.identity);
      expect(a.speak, contains('sesle söyleme'));
      final b = (await r.handle('kimlik doğrulamayı kapat'))!;
      expect(b.speak, contains('sesle kapatmıyorum'));
      expect((await r.handle('pin belirle'))!.screen, Stage7Screen.identity);
    });
    test('internetsiz yetenekler ve model önerisi', () async {
      final p = FakePort();
      final r = Stage7Router(p);
      expect((await r.handle('internet yokken neler yapabilirsin'))!.speak, contains('Hesaplama'));
      expect((await r.handle('yerel model'))!.speak, contains('gömülü bir dil modeli yok'));
      p.info = {'online': false, 'validated': false};
      expect((await r.handle('internet var mı'))!.speak, startsWith('İnternet yok'));
    });
    test('pil durumu ve koruma ayarı', () async {
      final p = FakePort();
      final r = Stage7Router(p);
      expect((await r.handle('pil durumu'))!.speak, contains('devrede'));
      expect((await r.handle('pil korumasını kapat'))!.speak, contains('kapattım'));
      expect(p.battery.enabled, isFalse);
      await r.handle('pil korumasını yüzde 30 yap');
      expect(p.battery.threshold, 30);
      expect(p.battery.enabled, isTrue);
      expect(p.saves, 2);
    });
    test('hesap sesli komutla', () async {
      final r = Stage7Router(FakePort());
      expect((await r.handle('12 artı 5 çarpı 3 kaç eder'))!.speak, 'Sonuç 27.');
      expect((await r.handle("hesapla 200'ün yüzde 18'i"))!.speak, 'Sonuç 36.');
    });
    test('başka komutları yakalamaz', () async {
      final r = Stage7Router(FakePort());
      for (final t in [
        'annemi ara', 'whatsapptan Elif\'e yaz geliyorum', 'müzik aç', 'yarın saat 9 da uyandır', 'alt dolap 80x72x56 2 kapaklı',
        'bugün hava nasıl', 'deprem oldu mu', 'dolar kaç', 'mutfağın ışığını kapat', 'odama yerleştir', 'senaryo hesapla',
        'maliyet hesapla', 'notlarımı göster', 'hafızanda ne var', 'ekranı kilitle', 'fiyat 1500 lira', 'saat kaç',
      ]) {
        expect(await r.handle(t), isNull, reason: t);
      }
    });
  });

  group('Her şeyi durdur kalıcı (1.10.0)', () {
    test('durdurma JSON ile geri gelir, devam et kaldırır', () {
      final a = AuthorityCenter()..stopAll();
      final b = AuthorityCenter()..loadJson(a.toJson());
      expect(b.halted, isTrue);
      expect(b.check(ActionKind.sendMessage).allowed, isFalse);
      b.resume();
      final c = AuthorityCenter()..loadJson(b.toJson());
      expect(c.halted, isFalse);
    });
  });
}
