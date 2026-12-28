import 'dart:math';

import 'turkish_text.dart';

/// Emoji ve sembol karakterlerini yakalar (temel aralıklar).
final emojiRe = RegExp(
    r'(?:[\u{1F300}-\u{1FAFF}]|[\u{2600}-\u{27BF}]|[\u{1F000}-\u{1F2FF}]|\u{2764}\u{FE0F}?|[\u{1F1E6}-\u{1F1FF}]{2})',
    unicode: true);

/// Yaygın konuşma dili biçimleri: konuşma biçimi → standart biçim.
/// Bunlar SABİT KULLANILMAZ: yalnızca kullanıcının mesajlarında gerçekten
/// görülenler profile girer ve görülme oranıyla uygulanır.
const Map<String, String> colloquialCandidates = {
  'napıon': 'ne yapıyorsun', 'napıyon': 'ne yapıyorsun', 'napiyon': 'ne yapıyorsun', 'naptın': 'ne yaptın',
  'napıyosun': 'ne yapıyorsun', 'napıyorsun': 'ne yapıyorsun', 'naber': 'ne haber', 'nbr': 'ne haber',
  'bilmiom': 'bilmiyorum', 'bilmiyom': 'bilmiyorum', 'bilmiyorm': 'bilmiyorum',
  'geliom': 'geliyorum', 'geliyom': 'geliyorum', 'gelcem': 'geleceğim', 'gelicem': 'geleceğim',
  'yapıom': 'yapıyorum', 'yapıyom': 'yapıyorum', 'yapcam': 'yapacağım', 'yapıcam': 'yapacağım',
  'gidiom': 'gidiyorum', 'gidiyom': 'gidiyorum', 'gitcem': 'gideceğim', 'gidicem': 'gideceğim',
  'diyom': 'diyorum', 'diom': 'diyorum', 'biliom': 'biliyorum', 'biliyom': 'biliyorum',
  'olm': 'oğlum', 'oglm': 'oğlum', 'tmm': 'tamam', 'tm': 'tamam', 'tamm': 'tamam',
  'bi': 'bir', 'bişey': 'bir şey', 'bişi': 'bir şey', 'bisey': 'bir şey', 'herşey': 'her şey',
  'slm': 'selam', 'mrb': 'merhaba', 'yk': 'yok', 'evt': 'evet', 'he': 'evet', 'hee': 'evet',
  'nası': 'nasıl', 'nasılsn': 'nasılsın', 'iyiyim': 'iyiyim', 'şimdi': 'şimdi', 'şimdii': 'şimdi',
  'kib': 'kendine iyi bak', 'msj': 'mesaj', 'mesj': 'mesaj', 'cnm': 'canım', 'aşkm': 'aşkım',
  'abi': 'abi', 'kanka': 'kanka', 'knk': 'kanka', 'moruk': 'moruk', 'kardo': 'kardeşim',
  'yaa': 'ya', 'yaaa': 'ya', 'hadi': 'haydi', 'hadee': 'haydi', 'dimi': 'değil mi', 'demi': 'değil mi',
  'mı': 'mı', 'nerdesin': 'neredesin', 'nerde': 'nerede', 'burda': 'burada', 'orda': 'orada',
  'şuan': 'şu an', 'saol': 'sağ ol', 'sağol': 'sağ ol', 'eyw': 'eyvallah', 'eyv': 'eyvallah',
};

/// Küfür / argo sözcükleri (yalnızca sayılır; kullanıcı kullanmıyorsa asla eklenmez).
const profanityLexicon = {'amk', 'aq', 'amq', 'mk', 'sg', 'siktir', 'lan', 'ulan', 'oç', 'piç', 'yavşak', 'salak', 'gerizekalı', 'mal', 'aptal', 'amına'};
const slangLexicon = {'olm', 'oğlum', 'kanka', 'knk', 'moruk', 'kardo', 'bro', 'kral', 'reis', 'hacı', 'abi', 'baba', 'kuzen', 'lan', 'ya', 'yaa', 'hee', 'eyw'};
const addressLexicon = {
  'aşkım', 'askim', 'aşkm', 'canım', 'canim', 'cnm', 'bebeğim', 'bebegim', 'hayatım', 'hayatim', 'sevgilim',
  'kanka', 'knk', 'olm', 'oğlum', 'oglum', 'moruk', 'kardeşim', 'kardo', 'bro', 'kral', 'reis', 'hacı', 'abi',
  'abla', 'baba', 'babacım', 'anne', 'annecim', 'hocam', 'usta', 'müdür', 'patron', 'tatlım', 'güzelim', 'paşam',
};
const intimacyLexicon = {'aşkım', 'askim', 'canım', 'bebeğim', 'hayatım', 'sevgilim', 'özledim', 'seviyorum', 'öpüyorum', 'tatlım', 'güzelim'};
const angerLexicon = {'sinir', 'kızdım', 'yeter', 'bıktım', 'saçma', 'umrumda', 'neden', 'niye', 'amk', 'aq', 'siktir', 'lan'};
const flirtLexicon = {'özledim', 'öpüyorum', 'tatlım', 'güzelim', 'yakışıklı', 'aşkım', 'seviyorum', 'bebeğim'};

double _r(int a, int b) => b == 0 ? 0 : a / b;

/// Bir kişinin (ya da genel) yazışma tarzının istatistik özeti.
/// Tüm değerler kullanıcının GERÇEK mesajlarından sayılır.
class StyleProfile {
  int messageCount = 0;
  int wordCount = 0;
  double avgWords = 0;
  int medianChars = 0;
  double endPeriodRate = 0, endQuestionRate = 0, endExclaimRate = 0, endEllipsisRate = 0, endNoneRate = 0;
  double lowerStartRate = 0, allCapsRate = 0, deturkifiedRate = 0;
  double emojiPerMessage = 0;
  Map<String, int> topEmojis = {};
  double stickerRate = 0;
  double laughRate = 0;
  Map<String, int> laughForms = {};
  double profanityRate = 0;
  Map<String, int> profanity = {};
  double slangRate = 0;
  Map<String, int> slang = {};
  /// standart → {konuşma biçimi: sayı}
  Map<String, Map<String, int>> variants = {};
  /// standart biçimin kendisinin kullanım sayısı
  Map<String, int> standardUse = {};
  double typoRate = 0;
  Map<String, int> typoKinds = {}; // missing, swap, double, adjacent, extra
  /// yanlış → doğru (kullanıcının kendi yazım hataları örnekleri)
  Map<String, String> typoExamples = {};
  double burstSize = 1; // art arda gönderilen mesaj sayısı ortalaması
  double splitRate = 0;
  Map<String, int> addressTerms = {};
  double addressRate = 0;
  double questionRate = 0;
  double intimacyRate = 0;
  double shortReplyRate = 0; // ≤2 kelimelik mesaj oranı
  Map<String, int> shortReplies = {};
  Map<String, Map<String, double>> toneStats = {};

  Map<String, dynamic> toJson() => {
        'messageCount': messageCount, 'wordCount': wordCount, 'avgWords': avgWords, 'medianChars': medianChars,
        'endPeriodRate': endPeriodRate, 'endQuestionRate': endQuestionRate, 'endExclaimRate': endExclaimRate,
        'endEllipsisRate': endEllipsisRate, 'endNoneRate': endNoneRate, 'lowerStartRate': lowerStartRate,
        'allCapsRate': allCapsRate, 'deturkifiedRate': deturkifiedRate, 'emojiPerMessage': emojiPerMessage,
        'topEmojis': topEmojis, 'stickerRate': stickerRate, 'laughRate': laughRate, 'laughForms': laughForms,
        'profanityRate': profanityRate, 'profanity': profanity, 'slangRate': slangRate, 'slang': slang,
        'variants': variants, 'standardUse': standardUse, 'typoRate': typoRate, 'typoKinds': typoKinds,
        'typoExamples': typoExamples, 'burstSize': burstSize, 'splitRate': splitRate, 'addressTerms': addressTerms,
        'addressRate': addressRate, 'questionRate': questionRate, 'intimacyRate': intimacyRate,
        'shortReplyRate': shortReplyRate, 'shortReplies': shortReplies, 'toneStats': toneStats,
      };

  static StyleProfile fromJson(Map<String, dynamic> j) {
    Map<String, int> mi(Object? o) => (o as Map? ?? {}).map((k, v) => MapEntry('$k', (v as num).toInt()));
    double d(Object? o) => (o as num?)?.toDouble() ?? 0;
    final p = StyleProfile()
      ..messageCount = (j['messageCount'] as num?)?.toInt() ?? 0
      ..wordCount = (j['wordCount'] as num?)?.toInt() ?? 0
      ..avgWords = d(j['avgWords'])
      ..medianChars = (j['medianChars'] as num?)?.toInt() ?? 0
      ..endPeriodRate = d(j['endPeriodRate'])
      ..endQuestionRate = d(j['endQuestionRate'])
      ..endExclaimRate = d(j['endExclaimRate'])
      ..endEllipsisRate = d(j['endEllipsisRate'])
      ..endNoneRate = d(j['endNoneRate'])
      ..lowerStartRate = d(j['lowerStartRate'])
      ..allCapsRate = d(j['allCapsRate'])
      ..deturkifiedRate = d(j['deturkifiedRate'])
      ..emojiPerMessage = d(j['emojiPerMessage'])
      ..topEmojis = mi(j['topEmojis'])
      ..stickerRate = d(j['stickerRate'])
      ..laughRate = d(j['laughRate'])
      ..laughForms = mi(j['laughForms'])
      ..profanityRate = d(j['profanityRate'])
      ..profanity = mi(j['profanity'])
      ..slangRate = d(j['slangRate'])
      ..slang = mi(j['slang'])
      ..variants = (j['variants'] as Map? ?? {}).map((k, v) => MapEntry('$k', mi(v)))
      ..standardUse = mi(j['standardUse'])
      ..typoRate = d(j['typoRate'])
      ..typoKinds = mi(j['typoKinds'])
      ..typoExamples = (j['typoExamples'] as Map? ?? {}).map((k, v) => MapEntry('$k', '$v'))
      ..burstSize = d(j['burstSize'])
      ..splitRate = d(j['splitRate'])
      ..addressTerms = mi(j['addressTerms'])
      ..addressRate = d(j['addressRate'])
      ..questionRate = d(j['questionRate'])
      ..intimacyRate = d(j['intimacyRate'])
      ..shortReplyRate = d(j['shortReplyRate'])
      ..shortReplies = mi(j['shortReplies'])
      ..toneStats = (j['toneStats'] as Map? ?? {})
          .map((k, v) => MapEntry('$k', (v as Map).map((a, b) => MapEntry('$a', (b as num).toDouble()))));
    return p;
  }

  /// Bir konuşma biçiminin standarda göre kullanım oranı (0..1).
  double variantRate(String standard, String form) {
    final f = variants[standard]?[form] ?? 0;
    final total = (variants[standard]?.values.fold<int>(0, (a, b) => a + b) ?? 0) + (standardUse[standard] ?? 0);
    return _r(f, total);
  }

  /// Yapay zekâ isteminde kullanılacak kısa, sayısal tarz özeti.
  String summary() {
    String pct(double v) => '%${(v * 100).round()}';
    String top(Map<String, int> m, [int n = 6]) {
      final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return e.take(n).map((x) => x.key).join(', ');
    }
    final b = StringBuffer()
      ..writeln('İncelenen mesaj: $messageCount')
      ..writeln('Ortalama uzunluk: ${avgWords.toStringAsFixed(1)} kelime, ${pct(shortReplyRate)} mesaj 1-2 kelime')
      ..writeln('Küçük harfle başlama: ${pct(lowerStartRate)}, Türkçe karaktersiz yazma: ${pct(deturkifiedRate)}')
      ..writeln('Mesaj sonu: nokta ${pct(endPeriodRate)}, soru ${pct(endQuestionRate)}, ünlem ${pct(endExclaimRate)}, işaretsiz ${pct(endNoneRate)}')
      ..writeln('Emoji: mesaj başına ${emojiPerMessage.toStringAsFixed(2)}${topEmojis.isEmpty ? '' : ' (${top(topEmojis, 4)})'}')
      ..writeln('Çıkartma oranı: ${pct(stickerRate)}; gülme: ${pct(laughRate)}${laughForms.isEmpty ? '' : ' (${top(laughForms, 4)})'}')
      ..writeln('Argo: ${pct(slangRate)}${slang.isEmpty ? '' : ' (${top(slang)})'}; küfür: ${pct(profanityRate)}${profanity.isEmpty ? '' : ' (${top(profanity, 4)})'}')
      ..writeln('Hitap: ${pct(addressRate)} mesajda${addressTerms.isEmpty ? '' : ' (${top(addressTerms, 5)})'}')
      ..writeln('Mesajı bölme: ortalama ${burstSize.toStringAsFixed(1)} parça');
    final v = <String>[];
    variants.forEach((std, forms) {
      final best = forms.entries.reduce((a, b) => a.value >= b.value ? a : b);
      v.add('${best.key}(=$std)');
    });
    if (v.isNotEmpty) b.writeln('Kendi yazım biçimleri: ${v.take(12).join(', ')}');
    if (typoExamples.isNotEmpty) b.writeln('Doğal yazım hataları örnekleri: ${typoExamples.keys.take(6).join(', ')} (oran ${pct(typoRate)})');
    if (shortReplies.isNotEmpty) b.writeln('Sık kısa cevaplar: ${top(shortReplies, 8)}');
    return b.toString();
  }
}

/// Kullanıcının kendi mesajlarından [StyleProfile] çıkarır.
class StyleAnalyzer {
  static final _laugh = RegExp(r'^(?:(?:h+a+){2,}h*|(?:a+h+){2,}|(?:s+j+){2,}s*|(?:k+s+){2,}k*|(?:x+d+)|(?:sksk\w*)|(?:asd\w*)|(?:skdj\w*)|(?:jsjs\w*)|(?:aksj\w*)|(?:[qwrtzxcvbnmşğ]{6,}))$', caseSensitive: false);
  static final _wordRe = RegExp(r"[A-Za-zÇĞİÖŞÜçğıöşüâîû']+");

  /// [messages]: kullanıcının kendi mesajları (zaman sırasıyla).
  /// [times]: varsa aynı sırada gönderim zamanları (bölme analizi için).
  /// [stickerCount]: aynı dönemde gönderdiği çıkartma sayısı.
  static StyleProfile analyze(List<String> messages, {List<DateTime?>? times, int stickerCount = 0}) {
    final p = StyleProfile();
    final msgs = messages.map((m) => m.trim()).where((m) => m.isNotEmpty).toList();
    p.messageCount = msgs.length;
    if (msgs.isEmpty) return p;
    final n = msgs.length;
    var words = 0, endP = 0, endQ = 0, endE = 0, endEl = 0, endN = 0, lower = 0, caps = 0, deturk = 0, deturkBase = 0;
    var emojis = 0, laughs = 0, prof = 0, sl = 0, addr = 0, q = 0, intim = 0, short = 0;
    final chars = <int>[];
    final vocab = <String, int>{};

    for (final m in msgs) {
      final ws = _wordRe.allMatches(m).map((x) => x.group(0)!).toList();
      words += ws.length;
      chars.add(m.length);
      final noEmoji = m.replaceAll(emojiRe, '').trim();
      if (noEmoji.endsWith('...') || noEmoji.endsWith('…')) {
        endEl++;
      } else if (noEmoji.endsWith('?')) {
        endQ++;
      } else if (noEmoji.endsWith('!')) {
        endE++;
      } else if (noEmoji.endsWith('.')) {
        endP++;
      } else {
        endN++;
      }
      if (m.contains('?')) q++;
      final firstLetter = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').firstMatch(m)?.group(0);
      if (firstLetter != null && firstLetter == trLower(firstLetter) && firstLetter != firstLetter.toUpperCase()) lower++;
      final letters = m.replaceAll(RegExp(r'[^A-Za-zÇĞİÖŞÜçğıöşü]'), '');
      if (letters.length >= 4 && letters == letters.toUpperCase() && letters != trLower(letters)) caps++;
      if (ws.length >= 4) {
        deturkBase++;
        if (!RegExp('[çğıöşüÇĞİÖŞÜ]').hasMatch(m) && _shouldHaveTurkish(ws)) deturk++;
      }
      final em = emojiRe.allMatches(m).map((x) => x.group(0)!).toList();
      emojis += em.length;
      for (final e in em) {
        p.topEmojis[e] = (p.topEmojis[e] ?? 0) + 1;
      }
      var hasLaugh = false, hasProf = false, hasSlang = false, hasAddr = false, hasIntim = false;
      for (final w in ws) {
        final lw = trLower(w);
        vocab[lw] = (vocab[lw] ?? 0) + 1;
        if (_laugh.hasMatch(lw)) {
          hasLaugh = true;
          final form = _laughShape(lw);
          p.laughForms[form] = (p.laughForms[form] ?? 0) + 1;
        }
        if (profanityLexicon.contains(lw)) {
          hasProf = true;
          p.profanity[lw] = (p.profanity[lw] ?? 0) + 1;
        }
        if (slangLexicon.contains(lw)) {
          hasSlang = true;
          p.slang[lw] = (p.slang[lw] ?? 0) + 1;
        }
        if (intimacyLexicon.contains(lw)) hasIntim = true;
        final std = colloquialCandidates[lw];
        if (std != null && std != lw) {
          p.variants.putIfAbsent(std, () => {});
          p.variants[std]![lw] = (p.variants[std]![lw] ?? 0) + 1;
        }
      }
      // standart biçim kullanımını da say (oran için)
      final lm = trLower(m);
      for (final std in colloquialCandidates.values.toSet()) {
        if (RegExp('(^|[^a-zçğıöşü])${RegExp.escape(std)}(\$|[^a-zçğıöşü])').hasMatch(lm)) {
          p.standardUse[std] = (p.standardUse[std] ?? 0) + 1;
        }
      }
      if (ws.isNotEmpty) {
        final first = trLower(ws.first), last = trLower(ws.last);
        for (final a in {first, last}) {
          if (addressLexicon.contains(a)) {
            hasAddr = true;
            p.addressTerms[a] = (p.addressTerms[a] ?? 0) + 1;
          }
        }
      }
      if (ws.length <= 2 && em.isEmpty) {
        short++;
        final k = trLower(m.replaceAll(RegExp(r'[.!?,]+$'), ''));
        if (k.length <= 20) p.shortReplies[k] = (p.shortReplies[k] ?? 0) + 1;
      }
      if (hasLaugh) laughs++;
      if (hasProf) prof++;
      if (hasSlang) sl++;
      if (hasAddr) addr++;
      if (hasIntim) intim++;
      for (final tone in const ['kızgın', 'flört']) {
        final lex = tone == 'kızgın' ? angerLexicon : flirtLexicon;
        if (ws.any((w) => lex.contains(trLower(w)))) {
          final t = p.toneStats.putIfAbsent(tone, () => {'count': 0, 'words': 0, 'caps': 0, 'emoji': 0});
          t['count'] = t['count']! + 1;
          t['words'] = t['words']! + ws.length;
          t['emoji'] = t['emoji']! + em.length;
        }
      }
    }
    p.toneStats.forEach((k, t) {
      final c = t['count']!;
      t['avgWords'] = c == 0 ? 0 : t['words']! / c;
      t['emojiPerMessage'] = c == 0 ? 0 : t['emoji']! / c;
    });
    p.shortReplies.removeWhere((_, v) => v < 2);
    p.wordCount = words;
    p.avgWords = words / n;
    chars.sort();
    p.medianChars = chars[chars.length ~/ 2];
    p.endPeriodRate = _r(endP, n);
    p.endQuestionRate = _r(endQ, n);
    p.endExclaimRate = _r(endE, n);
    p.endEllipsisRate = _r(endEl, n);
    p.endNoneRate = _r(endN, n);
    p.lowerStartRate = _r(lower, n);
    p.allCapsRate = _r(caps, n);
    p.deturkifiedRate = _r(deturk, deturkBase);
    p.emojiPerMessage = emojis / n;
    p.stickerRate = _r(stickerCount, n + stickerCount);
    p.laughRate = _r(laughs, n);
    p.profanityRate = _r(prof, n);
    p.slangRate = _r(sl, n);
    p.addressRate = _r(addr, n);
    p.questionRate = _r(q, n);
    p.intimacyRate = _r(intim, n);
    p.shortReplyRate = _r(short, n);
    _learnTypos(p, vocab, words);
    if (times != null && times.length == messages.length) _learnBursts(p, messages, times);
    return p;
  }

  static bool _shouldHaveTurkish(List<String> ws) {
    // ASCII yazılmış ama Türkçe karakter gerektiren yaygın sözcükler
    const hints = {'cok', 'icin', 'sey', 'gul', 'gorusuruz', 'nasilsin', 'tesekkur', 'guzel', 'simdi', 'degil', 'ogle', 'ozledim', 'canim', 'askim', 'misin', 'musun', 'gelicem', 'bugun', 'yarin', 'aksam', 'calisiyorum', 'is', 'kisi'};
    return ws.any((w) => hints.contains(w.toLowerCase())) || ws.any((w) => RegExp(r'(iyor|yor|dim|tim|sin|mis)$').hasMatch(w));
  }

  static String _laughShape(String w) {
    if (RegExp(r'^[ha]+$').hasMatch(w)) return w.length > 6 ? 'hahahaha' : 'haha';
    if (RegExp(r'^[sj]+$').hasMatch(w)) return 'sjsjsj';
    if (RegExp(r'^[ks]+$').hasMatch(w)) return 'ksksks';
    if (w.startsWith('xd')) return 'xd';
    return 'rastgele harf';
  }

  static void _learnTypos(StyleProfile p, Map<String, int> vocab, int words) {
    final frequent = vocab.entries.where((e) => e.value >= 3 && e.key.length >= 3).map((e) => e.key).toList();
    var typos = 0;
    for (final e in vocab.entries) {
      if (e.value > 1 || e.key.length < 3) continue;
      if (colloquialCandidates.containsKey(e.key)) continue;
      for (final f in frequent) {
        if (f[0] != e.key[0]) continue;
        final kind = typoKind(e.key, f);
        if (kind != null) {
          typos++;
          p.typoKinds[kind] = (p.typoKinds[kind] ?? 0) + 1;
          if (p.typoExamples.length < 30) p.typoExamples[e.key] = f;
          break;
        }
      }
    }
    p.typoRate = _r(typos, words);
  }

  /// [typed] ile [intended] arasında tek bir doğal hata varsa türünü verir.
  static String? typoKind(String typed, String intended) {
    if (typed == intended) return null;
    if (typed.length == intended.length - 1) {
      for (var i = 0; i < intended.length; i++) {
        if (intended.substring(0, i) + intended.substring(i + 1) == typed) return 'eksik harf';
      }
    }
    if (typed.length == intended.length + 1) {
      for (var i = 0; i < typed.length; i++) {
        if (typed.substring(0, i) + typed.substring(i + 1) == intended) {
          return (i > 0 && typed[i] == typed[i - 1]) ? 'çift harf' : 'fazla harf';
        }
      }
    }
    if (typed.length == intended.length) {
      final diff = <int>[];
      for (var i = 0; i < typed.length; i++) {
        if (typed[i] != intended[i]) diff.add(i);
      }
      if (diff.length == 2 && diff[1] == diff[0] + 1 && typed[diff[0]] == intended[diff[1]] && typed[diff[1]] == intended[diff[0]]) {
        return 'yer değiştirme';
      }
      if (diff.length == 1 && areAdjacentKeys(typed[diff[0]], intended[diff[0]])) return 'komşu tuş';
    }
    return null;
  }

  static const _rows = ['qwertyuıopğü', 'asdfghjklşi', 'zxcvbnmöç'];
  static bool areAdjacentKeys(String a, String b) {
    for (var r = 0; r < _rows.length; r++) {
      final i = _rows[r].indexOf(a);
      if (i < 0) continue;
      for (var dr = -1; dr <= 1; dr++) {
        final rr = r + dr;
        if (rr < 0 || rr >= _rows.length) continue;
        for (var dc = -1; dc <= 1; dc++) {
          final c = i + dc;
          if (c >= 0 && c < _rows[rr].length && _rows[rr][c] == b && !(dr == 0 && dc == 0)) return true;
        }
      }
    }
    return false;
  }

  static void _learnBursts(StyleProfile p, List<String> msgs, List<DateTime?> times) {
    var bursts = 0, inBurst = 1, total = 0, split = 0;
    for (var i = 1; i <= msgs.length; i++) {
      final cont = i < msgs.length && times[i] != null && times[i - 1] != null &&
          times[i]!.difference(times[i - 1]!).inSeconds.abs() <= 60;
      if (cont) {
        inBurst++;
      } else {
        bursts++;
        total += inBurst;
        if (inBurst > 1) split++;
        inBurst = 1;
      }
    }
    p.burstSize = bursts == 0 ? 1 : total / bursts;
    p.splitRate = _r(split, bursts);
  }
}

/// Tekrarlanabilir rastgelelik (testlerde sabit tohum).
Random seededRandom([int? seed]) => seed == null ? Random() : Random(seed);
