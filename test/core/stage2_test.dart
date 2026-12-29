import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/notification_policy.dart';
import 'package:private_agent/core/speech_session.dart';
import 'package:private_agent/core/voice_cue.dart';

void main() {
  group('Konuşmayı parçalara bölme', () {
    test('cümleler gruplanır, sayılar bölünmez', () {
      final parts = splitForSpeech('Fiyat 3.5 lira. Yarın yağmur var! Şemsiye al? Tamam.', maxChars: 30);
      expect(parts.join(' '), 'Fiyat 3.5 lira. Yarın yağmur var! Şemsiye al? Tamam.');
      expect(parts.every((p) => p.length <= 30), isTrue);
      expect(parts.first, startsWith('Fiyat 3.5 lira.'));
    });

    test('çok uzun cümle kelime sınırından bölünür', () {
      final long = List.filled(80, 'kelime').join(' ');
      final parts = splitForSpeech(long, maxChars: 100);
      expect(parts.length, greaterThan(1));
      expect(parts.every((p) => p.length <= 100), isTrue);
      expect(parts.join(' '), long);
    });

    test('boş metin', () => expect(splitForSpeech('   '), isEmpty));
  });

  group('Söz kesme komutları', () {
    test('tanınan komutlar', () {
      expect(parseInterruption('Dur'), InterruptKind.stop);
      expect(parseInterruption('Jarvis sus.'), InterruptKind.silence);
      expect(parseInterruption('geç'), InterruptKind.skip);
      expect(parseInterruption('Kısalt'), InterruptKind.shorten);
      expect(parseInterruption('Devam et'), InterruptKind.resume);
      expect(parseInterruption('Kaldığın yerden devam et'), InterruptKind.resume);
      expect(parseInterruption('Baştan anlat'), InterruptKind.restart);
      expect(parseInterruption('Orayı tekrar söyle'), InterruptKind.repeatLast);
      expect(parseInterruption('Ne dedin?'), InterruptKind.repeatLast);
      expect(parseInterruption('Konuyu değiştir'), InterruptKind.changeTopic);
      expect(parseInterruption('Bir dakika'), InterruptKind.hold);
      expect(parseInterruption('Dur bir dakika'), InterruptKind.hold);
      expect(parseInterruption('Beni dinle'), InterruptKind.listenToMe);
    });

    test('uzun ya da başka anlamdaki cümleler komut sayılmaz', () {
      expect(parseInterruption('devam et ve Elif\'e yarın geleceğimi yaz lütfen'), isNull);
      expect(parseInterruption('görevlere devam et'), isNull);
      expect(parseInterruption('her şeyi durdur'), isNull);
      expect(parseInterruption('yarın hava nasıl'), isNull);
      expect(parseInterruption('son mesajı özetle'), isNull);
    });
  });

  group('Kesinti planı', () {
    SpeechSession session3({int done = 1, int started = 1}) {
      final s = SpeechSession()..begin('A. B. C.', ['A.', 'B.', 'C.']);
      for (var i = 0; i < done; i++) {
        s.chunkStarted(i);
        s.chunkDone(i);
      }
      s.chunkStarted(started);
      s.interrupt();
      return s;
    }

    test('devam et kaldığı parçadan sürer', () {
      final p = planInterruption(InterruptKind.resume, session3());
      expect(p.speak, ['B.', 'C.']);
      expect(p.startIndex, 1);
    });

    test('geç kesilen parçayı atlar', () {
      final p = planInterruption(InterruptKind.skip, session3());
      expect(p.speak, ['C.']);
      expect(p.startIndex, 2);
    });

    test('baştan anlat hepsini okur', () {
      expect(planInterruption(InterruptKind.restart, session3()).speak, ['A.', 'B.', 'C.']);
    });

    test('orayı tekrar söyle son başlayan parçayı okur', () {
      final p = planInterruption(InterruptKind.repeatLast, session3());
      expect(p.speak, ['B.']);
      expect(p.startIndex, 1);
    });

    test('kısalt kalan kısmı özetlemeye gönderir', () {
      expect(planInterruption(InterruptKind.shorten, session3()).toShorten, 'B. C.');
    });

    test('konuyu değiştir oturumu temizler', () {
      final p = planInterruption(InterruptKind.changeTopic, session3());
      expect(p.clearSession, isTrue);
      expect(p.speak, isEmpty);
    });

    test('bir dakika ve beni dinle konuşmaz, dinler', () {
      expect(planInterruption(InterruptKind.hold, session3()).listenSeconds, 30);
      expect(planInterruption(InterruptKind.listenToMe, session3()).speak, isEmpty);
    });

    test('sus beklemeye geçer', () {
      expect(planInterruption(InterruptKind.silence, session3()).standDown, isTrue);
    });

    test('bitmiş konuşmada devam et bir şey okumaz', () {
      final s = SpeechSession()..begin('A.', ['A.']);
      s.chunkStarted(0);
      s.chunkDone(0);
      final p = planInterruption(InterruptKind.resume, s);
      expect(p.speak, isEmpty);
      expect(p.ack, isNotNull);
      expect(s.interrupted, isFalse);
    });

    test('boş oturum', () {
      final s = SpeechSession();
      expect(planInterruption(InterruptKind.repeatLast, s).speak, isEmpty);
      expect(planInterruption(InterruptKind.restart, s).speak, isEmpty);
    });

    test('yedek kısaltma en çok üç cümle', () {
      final t = fallbackShorten('Bir. İki. Üç. Dört. Beş.');
      expect(t.split('. ').length, lessThanOrEqualTo(3));
      expect(t, startsWith('Bir.'));
    });
  });

  group('Akıllı bildirim yönetimi', () {
    test('doğrulama kodu ve banka bildirimleri gizlidir', () {
      expect(NotificationPolicy.classify('Doğrulama kodunuz 482913'), NoticeClass.secret);
      expect(NotificationPolicy.classify('Kartınızdan 250 TL harcama yapıldı'), NoticeClass.secret);
      expect(NotificationPolicy.classify('Giriş kodu: 1234'), NoticeClass.secret);
      expect(NotificationPolicy.displayText('Doğrulama kodunuz 482913'), 'Doğrulama kodunuz ••••');
    });

    test('özel mesaj kulaklık yoksa okunmaz, varsa okunur', () {
      const msg = 'Elif yazdı. Akşam geliyor musun?';
      const q = QuietHours();
      expect(NotificationPolicy.decide(msg, headset: false, quiet: q), NoticeAction.showOnly);
      expect(NotificationPolicy.decide(msg, headset: true, quiet: q), NoticeAction.speak);
    });

    test('gizli bildirim kulaklıkla bile okunmaz', () {
      expect(NotificationPolicy.decide('Onay kodu 556677', headset: true, quiet: const QuietHours()), NoticeAction.showOnly);
    });

    test('sessiz saatler geceyi kapsar', () {
      const q = QuietHours(enabled: true, startHour: 23, endHour: 8);
      expect(q.contains(DateTime(2026, 1, 1, 23, 30)), isTrue);
      expect(q.contains(DateTime(2026, 1, 1, 3)), isTrue);
      expect(q.contains(DateTime(2026, 1, 1, 8)), isFalse);
      expect(q.contains(DateTime(2026, 1, 1, 14)), isFalse);
      expect(
        NotificationPolicy.decide('Elif yazdı.', headset: true, quiet: q, now: DateTime(2026, 1, 1, 1)),
        NoticeAction.showOnly,
      );
      expect(const QuietHours().contains(DateTime(2026, 1, 1, 1)), isFalse);
    });

    test('sessiz saatler kaydedilip geri yüklenir', () {
      const q = QuietHours(enabled: true, startHour: 22, endHour: 7);
      final r = QuietHours.fromJson(q.toJson());
      expect(r.enabled, isTrue);
      expect(r.startHour, 22);
      expect(r.endHour, 7);
    });

    test('özet: kulaklık yoksa içerik okunmaz', () {
      final notices = ['Elif yazdı. Akşam geliyor musun?', 'Kerem yazdı. Toplantı kaçta?', 'Onay kodu 1234'];
      final s = NotificationPolicy.summary(notices, headset: false);
      expect(s, contains('3 bildirim'));
      expect(s, contains('Elif'));
      expect(s, isNot(contains('Akşam')));
      expect(s, isNot(contains('1234')));
      final h = NotificationPolicy.summary(notices, headset: true);
      expect(h, contains('Akşam geliyor musun'));
      expect(h, isNot(contains('1234')));
    });

    test('özet istekleri', () {
      expect(isNoticeSummaryRequest('Ne kaçırdım?'), isTrue);
      expect(isNoticeSummaryRequest('bildirimleri özetle'), isTrue);
      expect(isNoticeSummaryRequest('son mesajı özetle'), isFalse);
    });
  });

  group('Ses ipucu', () {
    test('yüksek ve hızlı konuşma', () {
      final m = VoiceCueMeter();
      final t0 = DateTime(2026);
      for (var i = 0; i < 20; i++) {
        m.addLevel(9.0, now: t0.add(Duration(milliseconds: 100 * i)));
      }
      final c = m.finish(8); // ~1.9 sn'de 8 kelime
      expect(c.loud, isTrue);
      expect(c.fast, isTrue);
      expect(c.promptHint(), contains('duygu tespiti değil'));
    });

    test('yetersiz veri nötr', () {
      final m = VoiceCueMeter()..addLevel(9);
      expect(m.finish(5).isNeutral, isTrue);
      expect(const VoiceCue().promptHint(), isEmpty);
    });

    test('sessizlik konuşma sayılmaz', () {
      final m = VoiceCueMeter();
      for (var i = 0; i < 30; i++) {
        m.addLevel(-1);
      }
      expect(m.finish(4).isNeutral, isTrue);
    });
  });
}
