import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/comm/chat_export_parser.dart';
import 'package:private_agent/comm/turkish_text.dart';
import 'package:private_agent/core/conversation_insight.dart';
import 'package:private_agent/core/screen_marking.dart';

void main() {
  group('ekranda işaretleme', () {
    test('kutu', () {
      final c = parseMarkCommand("Ayarlar'ı ekranda işaretle")!;
      expect(c.target, 'ayarlar');
      expect(c.shape, MarkShape.box);
    });
    test('daire ve düğme eki', () {
      final c = parseMarkCommand('Gönder düğmesini daire içine al')!;
      expect(c.target, 'gonder');
      expect(c.shape, MarkShape.circle);
    });
    test('ok', () {
      final c = parseMarkCommand('ekranda kaydet yazısına ok koy')!;
      expect(c.target, 'kaydet');
      expect(c.shape, MarkShape.arrow);
    });
    test('temizle', () {
      expect(parseMarkCommand('işaretleri kaldır')!.clear, isTrue);
    });
    test('ilgisiz cümle yakalanmaz', () {
      expect(parseMarkCommand('bugün hava nasıl'), isNull);
      expect(parseMarkCommand('beni işaretle'), isNull);
    });
  });

  group('sohbet gözlemi', () {
    final t0 = DateTime(2026, 12, 1, 10);
    List<ChatMessage> chat() => [
          ChatMessage(time: t0, sender: 'Ben', text: 'Selam nasılsın?'),
          ChatMessage(time: t0.add(const Duration(minutes: 10)), sender: 'Elif', text: 'İyiyim sen?'),
          ChatMessage(time: t0.add(const Duration(minutes: 12)), sender: 'Ben', text: 'İyi'),
          ChatMessage(time: t0.add(const Duration(minutes: 40)), sender: 'Elif', text: 'Akşam geliyor musun?'),
          ChatMessage(time: t0.add(const Duration(minutes: 41)), sender: 'Ben', text: 'Evet'),
          ChatMessage(time: t0.add(const Duration(hours: 20)), sender: 'Elif', text: 'Günaydın'),
          ChatMessage(time: t0.add(const Duration(hours: 21)), sender: 'Ben', text: 'Günaydın'),
          ChatMessage(time: t0.add(const Duration(hours: 21, minutes: 5)), sender: 'Elif', text: 'Kahve?'),
          ChatMessage(time: t0.add(const Duration(hours: 21, minutes: 6)), sender: 'Ben', text: 'Olur'),
          ChatMessage(time: t0.add(const Duration(hours: 21, minutes: 30)), sender: 'Elif', text: 'Tamam'),
        ];
    test('gerçek sayılar', () {
      final s = analyzeConversation(chat(), (x) => x == 'Ben');
      expect(s.ownCount, 5);
      expect(s.otherCount, 5);
      expect(s.ownStarts, 1);
      expect(s.otherStarts, 1);
      expect(s.ownMedianReply, const Duration(minutes: 2));
      expect(s.enough, isTrue);
    });
    test('özet yorum içermez, az veride dürüst', () {
      final s = analyzeConversation(chat(), (x) => x == 'Ben');
      final txt = statsSummary('Elif', s);
      expect(txt, contains('yorum değil'));
      expect(txt.toLowerCase(), isNot(contains('yalan')));
      final few = analyzeConversation(chat().take(3).toList(), (x) => x == 'Ben');
      expect(statsSummary('Elif', few), contains('yeterli').or(contains('mesaj yok')));
    });
    test('komut çözümleme', () {
      expect(parseInsightTarget(trFold('Elif ile sohbetimizi analiz et')), 'elif');
      expect(parseInsightTarget(trFold("Kerem'le konuşmalarımızı incele").replaceAll("'", ' ')), 'kerem');
      expect(parseInsightTarget(trFold('hava durumunu analiz et')), isNull);
    });
  });
}

extension on Matcher {
  Matcher or(Matcher other) => anyOf(this, other);
}
