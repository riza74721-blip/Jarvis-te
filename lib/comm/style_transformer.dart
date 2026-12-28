import 'dart:math';

import 'contact_profile.dart';
import 'style_profile.dart';
import 'turkish_text.dart';

/// Standart Türkçe taslağı kullanıcının öğrenilmiş tarzına çevirir.
/// Önemli bilgiler (isim, numara, adres, fiyat, tarih, bağlantı) korunur.
class StyleTransformer {
  final Random rnd;
  StyleTransformer({int? seed}) : rnd = seededRandom(seed);

  static final _protect = RegExp(
    r"(https?://\S+|www\.\S+|\S+@\S+\.\w+|\+?\d[\d\s().\-/:,]*\d|\d+|₺|\$|€|TL\b|\b\d{1,2}[:.]\d{2}\b)",
    caseSensitive: false,
  );

  /// [protectedWords]: kişi/yer adları gibi asla bozulmayacak kelimeler.
  List<String> transform(String draft, ContactProfile cp, {Set<String> protectedWords = const {}}) {
    final p = cp.style;
    final sl = cp.sliders;
    var text = draft.trim();
    if (text.isEmpty) return const [];
    final customer = cp.isCustomer;

    // 1. Emoji: kullanıcının oranına indir (varsayılan: hiç ekleme).
    final allowedEmoji = customer ? 0.0 : p.emojiPerMessage * sl.emoji;
    final ems = emojiRe.allMatches(text).toList();
    if (ems.isNotEmpty) {
      final keep = allowedEmoji <= 0 ? 0 : min(ems.length, (allowedEmoji + rnd.nextDouble() * 0.5).floor());
      var kept = 0;
      text = text.replaceAllMapped(emojiRe, (m) {
        final ok = kept < keep && (p.topEmojis.isEmpty || p.topEmojis.containsKey(m.group(0)));
        if (ok) kept++;
        return ok ? m.group(0)! : '';
      }).replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    }

    // 2. Yasaklı hitapları çıkar.
    for (final b in cp.bannedTerms) {
      text = text.replaceAll(RegExp('(^|[\\s,])${RegExp.escape(b)}([\\s,.!?]|\$)', caseSensitive: false), r'$1$2').trim();
    }
    text = text.replaceAll(RegExp(r'^[,\s]+|\s+,'), '').trim();

    if (!customer) {
      final tokens = _tokenize(text);
      final out = <String>[];
      var typosDone = 0;
      final maxTypos = tokens.length > 12 ? 2 : 1;
      var wordIndex = 0;
      for (final t in tokens) {
        final isWord = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').hasMatch(t.text);
        final capitalizedMid = isWord && wordIndex > 0 && t.text[0] != trLower(t.text[0]);
        if (isWord) wordIndex++;
        if (t.protected || !isWord || capitalizedMid ||
            protectedWords.any((w) => trFold(w) == trFold(t.text))) {
          out.add(t.text);
          continue;
        }
        var w = t.text;
        final lw = trLower(w);
        // 3. Kullanıcının taslak düzeltmelerinden öğrenilenler (≥2 kez).
        final rep = cp.learnedReplacements[lw];
        if (rep != null) {
          final best = rep.entries.reduce((a, b) => a.value >= b.value ? a : b);
          if (best.value >= 2) w = _keepCase(w, best.key);
        }
        // 4. Konuşma biçimleri: yalnızca kullanıcıda görülenler, görülme oranıyla.
        final forms = p.variants[lw];
        if (forms != null && forms.isNotEmpty) {
          final best = forms.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
          if (rnd.nextDouble() < min(1.0, p.variantRate(lw, best) * sl.slang)) w = _keepCase(w, best);
        }
        // 5. Doğal yazım hatası: öğrenilen oran ve türle, kelime başına.
        if (typosDone < maxTypos && w.length >= 4 && rnd.nextDouble() < min(0.5, p.typoRate * sl.typo * 3)) {
          final typo = _typo(w, p);
          if (typo != w) {
            w = typo;
            typosDone++;
          }
        }
        out.add(w);
      }
      text = out.join();
      // Çok kelimeli standart → konuşma biçimi ("ne yapıyorsun" → "napıon")
      p.variants.forEach((std, forms) {
        if (!std.contains(' ')) return;
        final best = forms.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
        if (rnd.nextDouble() < min(1.0, p.variantRate(std, best) * sl.slang)) {
          text = text.replaceAll(RegExp(RegExp.escape(std), caseSensitive: false), best);
        }
      });
      // 6. Türkçe karaktersiz yazma oranı
      if (rnd.nextDouble() < p.deturkifiedRate) text = _deturk(text, protectedWords);
      // 7. Küçük harfle başlama
      if (rnd.nextDouble() < p.lowerStartRate && text.isNotEmpty) {
        final f = text[0];
        if (!protectedWords.any((w) => text.startsWith(w))) text = trLower(f) + text.substring(1);
      }
    }

    // 8. Noktalama: mesaj sonu öğrenilen dağılıma göre.
    if (!customer) text = _endPunct(text, p, sl.punctuation);

    // 9. Uzunluk kaydırıcısı < 1 ise uzun taslağı kısalt (cümle düzeyinde).
    var sentences = _sentences(text);
    if (!customer && sl.length < 1 && sentences.length > 1) {
      final keepN = max(1, (sentences.length * sl.length).round());
      sentences = sentences.take(keepN).toList();
    }

    // 10. Bölme: kullanıcı art arda kısa mesajlar atıyorsa cümleleri ayrı gönder.
    if (!customer && sentences.length > 1 && rnd.nextDouble() < p.splitRate) {
      return sentences.map((s) => _endPunct(s, p, sl.punctuation)).where((s) => s.isNotEmpty).toList();
    }
    return [sentences.join(' ').trim()];
  }

  static String _keepCase(String orig, String repl) =>
      orig.isNotEmpty && orig[0] != trLower(orig[0]) && repl.isNotEmpty ? repl[0].toUpperCase() + repl.substring(1) : repl;

  String _typo(String w, StyleProfile p) {
    // Kullanıcının kendi hata örneği varsa onu kullan.
    final lw = trLower(w);
    for (final e in p.typoExamples.entries) {
      if (e.value == lw) return _keepCase(w, e.key);
    }
    if (p.typoKinds.isEmpty) return w;
    final total = p.typoKinds.values.fold<int>(0, (a, b) => a + b);
    var pick = rnd.nextInt(total);
    String kind = p.typoKinds.keys.first;
    for (final e in p.typoKinds.entries) {
      if (pick < e.value) {
        kind = e.key;
        break;
      }
      pick -= e.value;
    }
    final i = 1 + rnd.nextInt(w.length - 2); // ilk harfe dokunma
    switch (kind) {
      case 'eksik harf':
        return w.substring(0, i) + w.substring(i + 1);
      case 'çift harf':
        return w.substring(0, i) + w[i] + w.substring(i);
      case 'yer değiştirme':
        if (i + 1 >= w.length) return w;
        return w.substring(0, i) + w[i + 1] + w[i] + w.substring(i + 2);
      case 'komşu tuş':
        const rows = ['qwertyuıopğü', 'asdfghjklşi', 'zxcvbnmöç'];
        for (final r in rows) {
          final k = r.indexOf(w[i]);
          if (k >= 0) {
            final n = k + (rnd.nextBool() ? 1 : -1);
            if (n >= 0 && n < r.length) return w.substring(0, i) + r[n] + w.substring(i + 1);
          }
        }
        return w;
      default:
        return w;
    }
  }

  static String _deturk(String s, Set<String> protectedWords) {
    const m = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'Ç': 'C', 'Ğ': 'G', 'İ': 'I', 'Ö': 'O', 'Ş': 'S', 'Ü': 'U'};
    var i = 0;
    return s.split(' ').map((w) {
      final first = i++ == 0;
      if (protectedWords.any((p) => trFold(p) == trFold(w))) return w;
      if (!first && w.isNotEmpty && w[0] != trLower(w[0])) return w; // özel isim
      if (RegExp(r'\d').hasMatch(w)) return w;
      return w.split('').map((c) => m[c] ?? c).join();
    }).join(' ');
  }

  String _endPunct(String s, StyleProfile p, double slider) {
    var t = s.trim();
    if (t.isEmpty) return t;
    final isQ = t.endsWith('?');
    t = t.replaceAll(RegExp(r'[.!…]+$'), '');
    if (isQ) {
      // Soru işaretini kullanıcı nadiren koyuyorsa kaldır.
      final qUse = p.endQuestionRate / max(0.01, p.questionRate);
      if (p.messageCount > 0 && rnd.nextDouble() > min(1.0, qUse * slider)) t = t.replaceAll(RegExp(r'\?+$'), '');
      return t;
    }
    final r = rnd.nextDouble();
    final pp = p.endPeriodRate * slider, pe = p.endExclaimRate * slider, pel = p.endEllipsisRate * slider;
    if (p.messageCount == 0) return '$t.';
    if (r < pp) return '$t.';
    if (r < pp + pe) return '$t!';
    if (r < pp + pe + pel) return '$t...';
    return t;
  }

  static List<String> _sentences(String s) {
    final parts = s.split(RegExp(r'(?<=[.!?…])\s+'));
    return parts.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  List<_Tok> _tokenize(String s) {
    final out = <_Tok>[];
    var last = 0;
    for (final m in _protect.allMatches(s)) {
      if (m.start > last) out.addAll(_words(s.substring(last, m.start)));
      out.add(_Tok(m.group(0)!, true));
      last = m.end;
    }
    if (last < s.length) out.addAll(_words(s.substring(last)));
    return out;
  }

  static Iterable<_Tok> _words(String s) sync* {
    for (final m in RegExp(r"[A-Za-zÇĞİÖŞÜçğıöşüâîû']+|[^A-Za-zÇĞİÖŞÜçğıöşüâîû']+").allMatches(s)) {
      final t = m.group(0)!;
      // Büyük harfle başlayan cümle ortası kelimeler özel isim sayılır ve korunur.
      yield _Tok(t, t.contains("'"));
    }
  }
}

class _Tok {
  final String text;
  final bool protected;
  _Tok(this.text, this.protected);
}
