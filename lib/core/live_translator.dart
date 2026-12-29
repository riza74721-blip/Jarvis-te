import 'dart:convert';

/// İki yönlü canlı tercüman (Madde 83, 96).
///
/// Akış: Rıza Türkçe konuşur → JARVIS karşı tarafın diline çevirip söyler →
/// sıra karşı tarafa geçer, tanıyıcı onun dilini dinler → çeviri Türkçe
/// söylenir ve altyazıya düşer. Her cümlenin dili ayrıca yapay zekâyla
/// doğrulanır; kişi sırası dışında konuşursa sıra ona göre düzeltilir.

class TranslatorLang {
  final String key; // PolyglotDiplomatService anahtarı (English, German…)
  final String tr; // Türkçe adı
  final String locale; // Konuşma tanıma / seslendirme dili
  const TranslatorLang(this.key, this.tr, this.locale);
}

const translatorLanguages = <TranslatorLang>[
  TranslatorLang('Turkish', 'Türkçe', 'tr-TR'),
  TranslatorLang('English', 'İngilizce', 'en-US'),
  TranslatorLang('German', 'Almanca', 'de-DE'),
  TranslatorLang('Arabic', 'Arapça', 'ar-SA'),
  TranslatorLang('Russian', 'Rusça', 'ru-RU'),
  TranslatorLang('French', 'Fransızca', 'fr-FR'),
  TranslatorLang('Spanish', 'İspanyolca', 'es-ES'),
  TranslatorLang('Italian', 'İtalyanca', 'it-IT'),
  TranslatorLang('Persian', 'Farsça', 'fa-IR'),
  TranslatorLang('Chinese', 'Çince', 'zh-CN'),
  TranslatorLang('Japanese', 'Japonca', 'ja-JP'),
  TranslatorLang('Korean', 'Korece', 'ko-KR'),
  TranslatorLang('Portuguese', 'Portekizce', 'pt-BR'),
  TranslatorLang('Ukrainian', 'Ukraynaca', 'uk-UA'),
  TranslatorLang('Azerbaijani', 'Azerice', 'az-AZ'),
];

String _fold(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u')
    .replaceAll('â', 'a')
    .replaceAll('î', 'i')
    .replaceAll('û', 'u')
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

TranslatorLang? findTranslatorLang(String text) {
  final f = _fold(text);
  for (final l in translatorLanguages) {
    if (l.key == 'Turkish') continue;
    final stem = _fold(l.tr);
    if (f.contains(stem) || f.contains(l.key.toLowerCase())) return l;
  }
  return null;
}

TranslatorLang langByKey(String key) =>
    translatorLanguages.firstWhere((l) => l.key == key, orElse: () => translatorLanguages[1]);

enum Speaker { me, other }

class SubtitleLine {
  final Speaker speaker;
  final String original;
  final String translated;
  final DateTime at;
  const SubtitleLine(this.speaker, this.original, this.translated, this.at);
}

enum TranslatorCmdKind { start, stop, swapTurn, setOther }

class TranslatorCmd {
  final TranslatorCmdKind kind;
  final TranslatorLang? other;
  const TranslatorCmd(this.kind, {this.other});
}

/// "canlı tercüman modunu aç, karşı taraf Almanca" / "Almanca konuşan biriyle
/// tercümanlık yap" / "tercümanı kapat" / "sıra karşıda" / "sıra bende".
TranslatorCmd? parseTranslatorCommand(String text) {
  final f = _fold(text).replaceFirst(RegExp(r'^jarvis '), '');
  if (RegExp(r'(tercuman|tercumanlik|ceviri modu)\w* (modunu |modu )?(kapat|bitir|durdur)|tercumanligi birak').hasMatch(f)) {
    return const TranslatorCmd(TranslatorCmdKind.stop);
  }
  final hasStart = RegExp(r'canli tercuman|tercumanlik yap|tercuman modu|karsilikli ceviri|iki yonlu ceviri|konusmami cevir|aramizda tercuman').hasMatch(f);
  if (hasStart) return TranslatorCmd(TranslatorCmdKind.start, other: findTranslatorLang(text));
  if (RegExp(r'^(sira karsida|karsi taraf konusuyor|simdi o konusacak)$').hasMatch(f)) {
    return const TranslatorCmd(TranslatorCmdKind.swapTurn, other: null);
  }
  if (RegExp(r'^karsi taraf(in dili)? ').hasMatch(f)) {
    final l = findTranslatorLang(text);
    if (l != null) return TranslatorCmd(TranslatorCmdKind.setOther, other: l);
  }
  return null;
}

/// Yapay zekâya giden çeviri istemi: dili kendisi bulur, JSON döner.
String buildTranslatePrompt(String text, TranslatorLang mine, TranslatorLang other, Speaker expected) {
  return '''
Sen canlı bir sözlü tercümansın. Konuşma iki kişi arasında: biri ${mine.key}, diğeri ${other.key} konuşuyor.
Beklenen konuşmacı: ${expected == Speaker.me ? mine.key : other.key}. Ama cümlenin dilini kendin tespit et.
Cümle ${mine.key} ise ${other.key} diline, ${other.key} ise ${mine.key} diline çevir.
Anlamı ve nezaketi koru; yorum, açıklama ya da ekleme yapma. Sayıları ve fiyatları aynen koru.
Yalnızca şu JSON'u yaz: {"lang":"${mine.key}" ya da "${other.key}","translation":"..."}
Cümle:
"""$text"""''';
}

class TranslationResult {
  final Speaker speaker;
  final String translation;
  const TranslationResult(this.speaker, this.translation);
}

/// Yapay zekâ cevabını çözer. JSON değilse beklenen konuşmacıyı varsayar.
TranslationResult parseTranslateReply(String reply, TranslatorLang mine, TranslatorLang other, Speaker expected) {
  final m = RegExp(r'\{[\s\S]*\}').firstMatch(reply);
  if (m != null) {
    try {
      final j = jsonDecode(m.group(0)!) as Map<String, dynamic>;
      final lang = (j['lang'] ?? '').toString();
      final tr = (j['translation'] ?? '').toString().trim();
      if (tr.isNotEmpty) {
        final sp = lang == mine.key ? Speaker.me : (lang == other.key ? Speaker.other : expected);
        return TranslationResult(sp, tr);
      }
    } catch (_) {}
  }
  return TranslationResult(expected, reply.trim().replaceAll(RegExp(r'^"|"$'), ''));
}

class LiveTranslatorState {
  bool active = false;
  TranslatorLang mine = translatorLanguages.first;
  TranslatorLang other = translatorLanguages[1];
  Speaker turn = Speaker.me;
  final List<SubtitleLine> lines = [];

  /// Tanıyıcının şu an dinleyeceği dil.
  String get listenLocale => turn == Speaker.me ? mine.locale : other.locale;

  void start(TranslatorLang? otherLang) {
    active = true;
    if (otherLang != null) other = otherLang;
    turn = Speaker.me;
    lines.clear();
  }

  void stop() {
    active = false;
    turn = Speaker.me;
  }

  /// Çeviri sonrası: satırı ekle, sırayı karşıya ver. Altyazı en fazla 40 satır.
  SubtitleLine record(String original, TranslationResult r, DateTime now) {
    final line = SubtitleLine(r.speaker, original, r.translation, now);
    lines.add(line);
    if (lines.length > 40) lines.removeAt(0);
    turn = r.speaker == Speaker.me ? Speaker.other : Speaker.me;
    return line;
  }

  /// Çevirinin seslendirileceği dil.
  TranslatorLang speakLangFor(Speaker s) => s == Speaker.me ? other : mine;
}
