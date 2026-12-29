import 'dart:math' as math;

import '../comm/turkish_text.dart';

/// Madde 87 — OFFLINE CORE. İnternet yokken de cevap veren parçalar:
/// yerel hesap makinesi, internetsiz çalışan komutların listesi ve cihazın
/// RAM/işlemci kapasitesine göre hangi boyutta yerel modelin uygun olacağı.
///
/// Dürüstlük notu: uygulamanın içinde gömülü bir dil modeli YOK. Model seçimi
/// yalnızca öneridir; serbest sohbet internet ister.

// ---------------------------------------------------------------- hesap makinesi

class CalcResult {
  final double value;
  final String expression;
  const CalcResult(this.value, this.expression);
}

/// Türkçe sözlü ifadeyi işlem diline çevirir: "12 artı 5 çarpı 3" → "12+5*3".
String normalizeSpokenMath(String text) {
  var s = trFold(text);
  s = s.replaceAll(RegExp(r'^(jarvis )?(hesapla|hesap yap|kac eder|kac yapar|sonuc ne)\s*:?\s*'), '');
  s = s.replaceAll(RegExp(r'\s*(kac eder|kac yapar|neye esit|nedir|ne eder|hesapla|esittir)\s*\??$'), '');
  // Ondalık virgül: "2,5" → "2.5" (binlik nokta: "1.250" → 1250 yalnızca üç haneliyse)
  s = s.replaceAllMapped(RegExp(r'(\d)\.(\d{3})(?!\d)'), (m) => '${m[1]}${m[2]}');
  s = s.replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}.${m[2]}');
  // "200'ün yüzde 18'i" ve "yüzde 18'i 200" kalıpları
  s = s.replaceAllMapped(RegExp(r"([\d.]+)\s*'?(?:in|un|un|nin|nun|un|in|un)?\s+yuzde\s+([\d.]+)\s*'?[a-z]*"),
      (m) => '(${m[1]}*${m[2]}/100)');
  s = s.replaceAllMapped(RegExp(r"yuzde\s+([\d.]+)\s*'?[a-z]*\s+([\d.]+)"), (m) => '(${m[2]}*${m[1]}/100)');
  s = s.replaceAllMapped(RegExp(r"([\d.]+)\s*'?[a-z]*\s*(?:in )?karekok[a-z]*"), (m) => 'sqrt(${m[1]})');
  s = s.replaceAllMapped(RegExp(r'karekok\s*([\d.]+)'), (m) => 'sqrt(${m[1]})');
  s = s.replaceAllMapped(RegExp(r"([\d.]+)\s*'?[a-z]*\s+kare(si)?\b"), (m) => '(${m[1]})^2');
  const words = {
    'arti': '+', 'eksi': '-', 'cikar': '-', 'carpi': '*', 'kere': '*', 'bolu': '/', 'bolum': '/',
    'x': '*', '×': '*', '÷': '/', 'uzeri': '^', 'mod': '%',
  };
  for (final e in words.entries) {
    s = s.replaceAll(RegExp('(?<![a-z])${RegExp.escape(e.key)}(?![a-z])'), ' ${e.value} ');
  }
  s = s.replaceAll(RegExp(r'\s+'), '');
  return s;
}

/// Güvenli ifade çözücü: + - * / % ^, parantez, sqrt. Başka hiçbir şey çalışmaz.
CalcResult? calculate(String text) {
  final expr = normalizeSpokenMath(text);
  if (expr.isEmpty || !RegExp(r'\d').hasMatch(expr)) return null;
  if (!RegExp(r'^[0-9.+\-*/%^()sqrt]+$').hasMatch(expr)) return null;
  // En az bir işlem olmalı; "2026" tek başına hesap değildir.
  if (!RegExp(r'[+\-*/%^]|sqrt').hasMatch(expr.replaceFirst(RegExp(r'^-'), ''))) return null;
  try {
    final p = _Parser(expr);
    final v = p.parse();
    if (v.isNaN || v.isInfinite) return null;
    return CalcResult(v, expr);
  } catch (_) {
    return null;
  }
}

String formatNumber(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) return _group(v.round().toString());
  final s = v.toStringAsFixed(4).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  final parts = s.split('.');
  return parts.length == 1 ? _group(parts[0]) : '${_group(parts[0])},${parts[1]}';
}

String _group(String digits) {
  final neg = digits.startsWith('-');
  final d = neg ? digits.substring(1) : digits;
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i > 0 && (d.length - i) % 3 == 0) b.write('.');
    b.write(d[i]);
  }
  return '${neg ? '-' : ''}$b';
}

class _Parser {
  final String s;
  int i = 0;
  _Parser(this.s);

  double parse() {
    final v = _expr();
    if (i != s.length) throw const FormatException('fazla');
    return v;
  }

  double _expr() {
    var v = _term();
    while (i < s.length && (s[i] == '+' || s[i] == '-')) {
      final op = s[i++];
      final r = _term();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  }

  double _term() {
    var v = _power();
    while (i < s.length && (s[i] == '*' || s[i] == '/' || s[i] == '%')) {
      final op = s[i++];
      final r = _power();
      if ((op == '/' || op == '%') && r == 0) throw const FormatException('sıfıra bölme');
      v = op == '*' ? v * r : (op == '/' ? v / r : v % r);
    }
    return v;
  }

  double _power() {
    final b = _unary();
    if (i < s.length && s[i] == '^') {
      i++;
      final e = _power(); // sağdan birleşir
      return math.pow(b, e).toDouble();
    }
    return b;
  }

  double _unary() {
    if (i < s.length && s[i] == '-') {
      i++;
      return -_unary();
    }
    if (i < s.length && s[i] == '+') {
      i++;
      return _unary();
    }
    return _atom();
  }

  double _atom() {
    if (s.startsWith('sqrt', i)) {
      i += 4;
      final v = _atom();
      if (v < 0) throw const FormatException('negatif kök');
      return math.sqrt(v);
    }
    if (i < s.length && s[i] == '(') {
      i++;
      final v = _expr();
      if (i >= s.length || s[i] != ')') throw const FormatException('parantez');
      i++;
      return v;
    }
    final start = i;
    while (i < s.length && (RegExp(r'[0-9.]').hasMatch(s[i]))) {
      i++;
    }
    if (start == i) throw const FormatException('sayı yok');
    return double.parse(s.substring(start, i));
  }
}

// ---------------------------------------------------------------- yetenekler

/// İnternet olmadan da çalışan komutlar (bu sürümde gerçekten yerel olanlar).
const offlineCapabilities = [
  'Uygulama açma ("WhatsApp\'ı aç")',
  'Fener, ses ve parlaklık',
  'Hesaplama ("12 artı 5 çarpı 3", "200\'ün yüzde 18\'i")',
  'Not ve yapılacaklar listesi',
  'Hatırlatma ve alarm',
  'Yerel hafızadan hatırlama ("neyi hatırlıyorsun")',
  'Mobilya ölçü, kesim listesi ve maliyet hesabı',
  'İş defteri: müşteri, alacak, stok',
  'Bağlantı ve mesaj güvenlik kontrolü',
  'Kamerayla yazı okuma ve barkod (ML Kit, telefonda çalışır)',
];

/// İnternet isteyenler.
const onlineOnly = [
  'Serbest sohbet ve yapay zekâ cevapları',
  'Doğal ses (Gemini)',
  'Hava, deprem, döviz, haber',
  'İnternet araştırması',
  'Çeviri',
];

String offlineSummary({required bool online}) {
  final head = online
      ? 'Şu an internet var. İnternet kesilirse de şunlar çalışır:'
      : 'Şu an internet yok. Çalışanlar:';
  return '$head ${offlineCapabilities.take(6).join(', ')}. '
      'İnternet isteyenler: ${onlineOnly.join(', ')}.';
}

/// RAM ve çekirdek sayısına göre yerel model önerisi. Hiçbir model indirilmez.
class ModelAdvice {
  final String tier;
  final String text;
  const ModelAdvice(this.tier, this.text);
}

ModelAdvice adviseLocalModel({required int totalRamBytes, required int cores}) {
  final gb = totalRamBytes / (1024 * 1024 * 1024);
  final g = gb.toStringAsFixed(1).replaceAll('.', ',');
  if (gb < 3.5) {
    return ModelAdvice('yok', 'Telefonda yaklaşık $g GB RAM var. Bu kapasitede yerel dil modeli telefonu yavaşlatır; '
        'internetsiz yalnızca kurallı komutları öneririm.');
  }
  if (gb < 5.5 || cores < 6) {
    return ModelAdvice('kucuk', 'Telefonda yaklaşık $g GB RAM ve $cores çekirdek var. En fazla 1 milyar parametreli, '
        '4 bit sıkıştırılmış küçük bir model uygun olur.');
  }
  if (gb < 9.5) {
    return ModelAdvice('orta', 'Telefonda yaklaşık $g GB RAM ve $cores çekirdek var. 2–3 milyar parametreli, '
        '4 bit sıkıştırılmış bir model uygun olur.');
  }
  return ModelAdvice('buyuk', 'Telefonda yaklaşık $g GB RAM ve $cores çekirdek var. 7 milyara kadar parametreli, '
      '4 bit sıkıştırılmış bir model kaldırabilir.');
}
