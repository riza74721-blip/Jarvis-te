// Yük testi (1.10.0): sahte servislerle, bulutta. Telefonda 24 saat
// kesintisiz çalışma testi DEĞİLDİR; yalnızca yönlendiricilerin çok sayıda
// komutta çökmediğini, yavaşlamadığını ve modül hatalarının uygulamayı
// durdurmadığını gösterir.
import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/jarvis_core.dart';
import 'package:private_agent/core/sentinel.dart';
import 'package:private_agent/core/offline_core.dart';
import 'package:private_agent/core/stage4_router.dart';
import 'package:private_agent/core/stage5_router.dart';
import 'package:private_agent/core/stage6_router.dart';
import 'package:private_agent/core/stage7_router.dart';

import 'stage4_test.dart' as s4;
import 'stage5_test.dart' as s5;
import 'stage6_test.dart' as s6;
import 'stage7_test.dart' as s7;

const commands = [
  'fikirlerim', 'Fikir: kiralık depo', 'senaryo hesapla', 'alt dolap 80x72x56 2 kapaklı', 'kesim listesi',
  'son depremler', 'dolar kaç', 'cihazlar', 'güvenlik durumu', 'panodaki bağlantıyı kontrol et',
  'pil durumu', '12 artı 5 çarpı 3', 'internet var mı', 'merhaba', 'annemi ara', 'müzik aç', '',
  'bu mesaj dolandırıcılık mı: hesabınız kapanacak hemen tıklayın bit.ly/x', 'yerel model', 'izinlerimi kontrol et',
];

void main() {
  test('5.000 karışık komut: çökme yok, ortalama süre düşük', () async {
    final r4 = Stage4Router(s4.FakePort());
    final r5 = Stage5Router(s5.FakePort());
    final r6 = Stage6Router(s6.FakePort());
    final p7 = s7.FakePort()..clip = 'https://www.trendyol.com';
    final r7 = Stage7Router(p7);
    final sw = Stopwatch()..start();
    var handled = 0;
    for (var i = 0; i < 5000; i++) {
      final c = commands[i % commands.length];
      final out = await r4.handle(c) ?? await r5.handle(c) ?? await r6.handle(c) ?? await r7.handle(c);
      if (out != null) handled++;
    }
    sw.stop();
    expect(handled, greaterThan(2000));
    // Bulut makinesinde 5.000 komut için cömert üst sınır: komut başına 20 ms.
    expect(sw.elapsedMilliseconds, lessThan(100000), reason: '${sw.elapsedMilliseconds} ms');
    // ignore: avoid_print
    print('Yük testi: 5000 komut, ${sw.elapsedMilliseconds} ms, işlenen $handled');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Modül 1.000 kez hata verse de uygulama durmaz', () async {
    for (var i = 0; i < 1000; i++) {
      final r = await JarvisCore.instance.run<int>('yuk_deneme', () async => throw StateError('x'));
      expect(r, isNull);
    }
    expect(JarvisCore.instance.failures['yuk_deneme'], 1000);
    final slow = await JarvisCore.instance
        .run<int>('yuk_yavas', () => Future.delayed(const Duration(seconds: 2), () => 1), timeout: const Duration(milliseconds: 50));
    expect(slow, isNull);
  });

  test('Bozuk ve çok uzun girdilerde güvenlik ve hesap çökmez', () {
    final long = List.filled(20000, 'a').join();
    final junk = ['((((((', '1/0', '9' * 400, 'http://', 'https://@@@', 'xn--', '\u0000\u202e', long, '% % %', 'karekök karekök'];
    for (final j in junk) {
      analyzeMessage(j);
      for (final l in extractLinks(j)) {
        checkLink(l);
      }
      calculate(j);
    }
    expect(calculate('(' * 300 + '1+1' + ')' * 300)!.value, 2);
    expect(() => calculate('(' * 50000 + '1+1' + ')' * 50000), returnsNormally);
  });
}
