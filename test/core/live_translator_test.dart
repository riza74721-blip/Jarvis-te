import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/live_translator.dart';

void main() {
  test('tercüman komutları', () {
    final a = parseTranslatorCommand('Jarvis canlı tercüman modunu aç, karşı taraf Almanca');
    expect(a?.kind, TranslatorCmdKind.start);
    expect(a?.other?.key, 'German');
    expect(parseTranslatorCommand('İngilizce konuşan biriyle aramızda tercümanlık yap')?.other?.key, 'English');
    expect(parseTranslatorCommand('tercümanı kapat')?.kind, TranslatorCmdKind.stop);
    expect(parseTranslatorCommand('sıra karşıda')?.kind, TranslatorCmdKind.swapTurn);
    expect(parseTranslatorCommand('karşı taraf Rusça')?.other?.key, 'Russian');
    expect(parseTranslatorCommand('bugün hava nasıl'), isNull);
  });

  test('sıra değişir, dinleme dili değişir', () {
    final s = LiveTranslatorState()..start(langByKey('German'));
    expect(s.listenLocale, 'tr-TR');
    s.record('Merhaba, bu dolap kaç para?', const TranslationResult(Speaker.me, 'Hallo, wie viel kostet dieser Schrank?'), DateTime(2026));
    expect(s.turn, Speaker.other);
    expect(s.listenLocale, 'de-DE');
    expect(s.speakLangFor(Speaker.me).key, 'German');
    expect(s.speakLangFor(Speaker.other).key, 'Turkish');
  });

  test('yapay zekâ cevabı dili tespit eder; sıra dışı konuşmayı düzeltir', () {
    final mine = langByKey('Turkish'), other = langByKey('English');
    final r = parseTranslateReply('{"lang":"Turkish","translation":"How much is it?"}', mine, other, Speaker.other);
    expect(r.speaker, Speaker.me);
    expect(r.translation, 'How much is it?');
    final bad = parseTranslateReply('Ne kadar?', mine, other, Speaker.other);
    expect(bad.speaker, Speaker.other);
    expect(bad.translation, 'Ne kadar?');
  });

  test('istem iki dili ve beklenen konuşmacıyı içerir', () {
    final p = buildTranslatePrompt('Merhaba', langByKey('Turkish'), langByKey('Arabic'), Speaker.me);
    expect(p, contains('Turkish'));
    expect(p, contains('Arabic'));
    expect(p, contains('Merhaba'));
  });
}
