import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/sentinel.dart';

void main() {
  group('Bağlantı kontrolü', () {
    test('resmi alan adı düşük risk', () {
      expect(checkLink('https://www.turkiye.gov.tr/giris').risk, Risk.low);
      expect(checkLink('https://internetsubesi.ziraatbank.com.tr').risk, Risk.low);
      expect(checkLink('https://www.trendyol.com/sepet').risk, Risk.low);
    });
    test('taklit alan adı yüksek risk ve resmi adres söylenir', () {
      final v = checkLink('https://ziraat-guvenlik-giris.com/onay');
      expect(v.risk, Risk.high);
      expect(v.findings.map((e) => e.text).join(), contains('ziraatbank.com.tr'));
      expect(checkLink('http://e-devlet-iade.xyz').risk, Risk.high);
      expect(checkLink('turkiye.gov.tr.giris-dogrula.com').risk, Risk.high);
    });
    test('IP, @ ve punycode yüksek risk', () {
      expect(checkLink('http://185.22.33.44/kargo').risk, Risk.high);
      expect(checkLink('https://www.akbank.com@kotu.site/x').risk, Risk.high);
      expect(checkLink('https://xn--trkiye-3ya.com').risk, Risk.high);
    });
    test('kısaltma ve http dikkat ister', () {
      expect(checkLink('https://bit.ly/3abc').risk, Risk.medium);
      expect(checkLink('http://ornekmagaza.com').risk, Risk.medium);
    });
    test('kurum adı başka kelimenin içinde geçerse taklit sayılmaz', () {
      expect(checkLink('https://www.karasu.com').risk, Risk.low);
      expect(checkLink('https://pineapplestore.com').risk, Risk.low);
      expect(checkLink('https://aras-kargo-iade.com').risk, Risk.high);
      expect(checkLink('https://ziraatbankasi-onay.com').risk, Risk.high);
    });
    test('alt alanlı resmi site taklit sayılmaz', () {
      expect(registrableDomain('giris.ziraatbank.com.tr'), 'ziraatbank.com.tr');
      expect(registrableDomain('a.b.example.com'), 'example.com');
    });
    test('metinden bağlantı çıkarılır, saat ve sayılar atlanır', () {
      final l = extractLinks('Saat 10.30 da gel, fiyat 1.5 bin. Bak: bit.ly/xyz ve https://www.trendyol.com/a.');
      expect(l, ['bit.ly/xyz', 'https://www.trendyol.com/a']);
    });
  });

  group('Mesaj analizi', () {
    test('kargo + bağlantı + acele: yüksek risk', () {
      final v = analyzeMessage('Kargonuz teslim edilemedi. 24 saat içinde adresinizi doğrulayın: http://ptt-kargo-takip.top/a');
      expect(v.risk, Risk.high);
    });
    test('doğrulama kodu isteği yüksek risk', () {
      expect(analyzeMessage('Merhaba, telefonuna gelen doğrulama kodunu bana iletir misin?').risk, Risk.high);
    });
    test('IBAN değişikliği ve yanlışlıkla gönderme kalıbı', () {
      expect(analyzeMessage('Sayın müşterimiz, IBAN numaramız değişti, ödemeyi aşağıdaki hesaba yapınız.').risk, Risk.high);
      expect(analyzeMessage('Abi yanlışlıkla sana 2000 lira gönderdim, geri gönderir misin').risk, Risk.high);
    });
    test('savcı / MASAK taklidi', () {
      expect(analyzeMessage('MASAK incelemesi var, hesabınız bloke edilecek').risk, Risk.high);
    });
    test('normal mesaj düşük risk', () {
      final v = analyzeMessage('Yarın akşam yemeğe geliyor musun? Elif de gelecek.');
      expect(v.risk, Risk.low);
      expect(verdictText(v, what: 'Bu mesaj'), contains('garanti etmez'));
    });
    test('sonuç metni her zaman tahmin olduğunu söyler', () {
      final t = verdictText(analyzeMessage('Tebrikler kazandınız! Hemen tıklayın bit.ly/odul'), what: 'Bu mesaj');
      expect(t, contains('kesin hüküm değil'));
    });
  });

  group('Cihaz ve izinler', () {
    test('eski yama ve ekran kilidi yokluğu', () {
      final f = deviceFindings({'securityPatch': '2025-01-05', 'deviceSecure': false, 'adbEnabled': true, 'sdk': 34},
          DateTime(2026, 12, 29));
      expect(f.where((e) => e.risk == Risk.high).length, 2);
      expect(f.map((e) => e.text).join(), contains('USB hata ayıklama'));
    });
    test('güncel yama düşük risk', () {
      final f = deviceFindings({'securityPatch': '2026-12-01', 'deviceSecure': true, 'sdk': 36}, DateTime(2026, 12, 29));
      expect(f.every((e) => e.risk == Risk.low), isTrue);
    });
    test('yama okunamazsa söylenir', () {
      expect(deviceFindings({}, DateTime(2026, 12, 29)).first.text, contains('okuyamadım'));
    });
    test('izinler Türkçe ve güçlü olanlar ayrı', () {
      final f = permissionFindings({
        'granted': ['android.permission.RECORD_AUDIO', 'android.permission.READ_SMS'],
        'accessibility': true,
        'notificationListener': false,
      });
      final t = f.map((e) => e.text).join(' ');
      expect(t, contains('SMS okuma'));
      expect(t, contains('Erişilebilirlik'));
      expect(t, contains('Mikrofon'));
    });
  });
}
