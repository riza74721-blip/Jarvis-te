import '../comm/turkish_text.dart';

/// Canlı pazarlık desteği (Madde 82 ve 99). Saf hesap: maliyet, kâr, taban
/// fiyat, indirim sınırı ve taksit. JARVIS kimseye fiyat taahhüdü vermez;
/// yalnızca kullanıcıya hesap sunar. Kulaklık yoksa rakamlar sesli okunmaz.
///
/// "Kâr yüzdesi" maliyet üzerine eklenen paydır (ör. maliyet 10.000, %25 kâr →
/// 12.500). Cevaplarda satış fiyatına göre marj da ayrıca söylenir.

String formatTl(num v) {
  final neg = v < 0;
  final s = v.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}${b.toString()} TL';
}

String _pct(double v) {
  final r = (v * 10).round() / 10;
  final s = r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
  return '%${s.replaceAll('.', ',')}';
}

/// Konuşmadaki para miktarı: "12 bin", "12.500", "1,5 milyon", "12 bin 500".
double? parseAmount(String text) {
  final f = trFold(text).replaceAll('tl', ' ').replaceAll('lira', ' ');
  final m = RegExp(r'(\d+(?:[.,]\d+)*)\s*(milyon|bin|k)?(?:\s+(\d{1,3}))?(?!\s*(taksit|ay|yuzde|%))').firstMatch(f);
  if (m == null) return null;
  return _amountFrom(m.group(1)!, m.group(2), m.group(3));
}

double? _amountFrom(String digits, String? scale, String? tail) {
  double? base;
  if (scale != null) {
    base = double.tryParse(digits.replaceAll('.', '').replaceAll(',', '.'));
  } else {
    // "12.500" / "12,500" binlik ayırıcı; "12,5" ondalık.
    final d = RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(digits) ? digits.replaceAll(RegExp(r'[.,]'), '') : digits.replaceAll(',', '.');
    base = double.tryParse(d);
  }
  if (base == null) return null;
  final mult = switch (scale) { 'milyon' => 1000000.0, 'bin' || 'k' => 1000.0, _ => 1.0 };
  var v = base * mult;
  if (scale != null && tail != null) v += double.parse(tail);
  return v;
}

double? _amountAfter(String f, List<String> keys) {
  for (final k in keys) {
    final i = f.indexOf(k);
    if (i >= 0) {
      final rest = f.substring(i + k.length);
      final m = RegExp(r'^\D{0,12}?(\d+(?:[.,]\d+)*)\s*(milyon|bin|k)?(?:\s+(\d{1,3})(?!\s*(taksit|ay|yuzde|%)))?').firstMatch(rest);
      if (m != null) return _amountFrom(m.group(1)!, m.group(2), m.group(3));
    }
  }
  return null;
}

double? _percentNear(String f, List<String> keys) {
  for (final k in keys) {
    final i = f.indexOf(k);
    if (i < 0) continue;
    final window = f.substring((i - 25).clamp(0, f.length), (i + k.length + 25).clamp(0, f.length));
    final m = RegExp(r'(?:yuzde|%)\s*(\d+(?:[.,]\d+)?)').firstMatch(window) ?? RegExp(r'(\d+(?:[.,]\d+)?)\s*%').firstMatch(window);
    if (m != null) return double.tryParse(m.group(1)!.replaceAll(',', '.'));
  }
  return null;
}

enum NegotiationAsk { none, status, minPrice, priceCheck, maxDiscount, installment, open, close }

class NegotiationResult {
  final NegotiationAsk ask;
  final String text;
  const NegotiationResult(this.ask, this.text);
}

class NegotiationState {
  bool active = false;
  double? cost;
  double? listPrice;
  double minMarkupPct = 15;
  bool minMarkupSet = false;

  void reset() {
    cost = null;
    listPrice = null;
    minMarkupPct = 15;
    minMarkupSet = false;
  }

  double? get minPrice => cost == null ? null : cost! * (1 + minMarkupPct / 100);

  String priceLine(double price) {
    final c = cost!;
    final profit = price - c;
    final markup = profit / c * 100;
    final margin = price == 0 ? 0.0 : profit / price * 100;
    final ok = price >= minPrice! - 0.5;
    return '${formatTl(price)} → kâr ${formatTl(profit)} (maliyetin ${_pct(markup)}, satışın ${_pct(margin)}). '
        '${ok ? 'Taban fiyatın üstünde.' : 'Taban fiyatın (${formatTl(minPrice!)}) altında.'}';
  }

  /// Bir cümleyi işler. Pazarlıkla ilgili değilse null döner.
  NegotiationResult? handle(String input) {
    final f = trFold(input).replaceAll(RegExp(r'[!?…;:"]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    if (RegExp(r'pazarlik (modunu |modu |destegini )?(kapat|bitir|sonlandir)').hasMatch(f)) {
      active = false;
      reset();
      return const NegotiationResult(NegotiationAsk.close, 'Pazarlık desteği kapandı, rakamları sildim.');
    }
    final opening = RegExp(r'pazarlik (modunu |modu |destegini )?(ac|baslat)').hasMatch(f) || f.contains('pazarlik yapacagim');
    if (opening) {
      active = true;
    }

    // Değerleri topla (aynı cümlede birden fazla olabilir).
    var changed = false;
    final c = _amountAfter(f, ['maliyeti', 'maliyet', 'mal oldu', 'bana maliyeti']);
    if (c != null && c > 0) {
      cost = c;
      changed = true;
    }
    final lp = _amountAfter(f, ['liste fiyati', 'etiket fiyati', 'teklif ettigim', 'teklifim', 'sattigim fiyat', 'satis fiyati']);
    if (lp != null && lp > 0) {
      listPrice = lp;
      changed = true;
    }
    final mk = _percentNear(f, ['en az', 'minimum kar', 'asgari kar', 'en dusuk kar', 'kar payi']);
    if (mk != null && (f.contains('kar') || f.contains('marj'))) {
      minMarkupPct = mk;
      minMarkupSet = true;
      changed = true;
    }
    if (c != null || lp != null || (mk != null && f.contains('kar'))) active = true;
    if (!active) return opening ? _status(NegotiationAsk.open) : null;

    // Sorular.
    final taksit = RegExp(r'(\d+)\s*(taksit|ay vade|aylik taksit)').firstMatch(f);
    if (taksit != null) {
      final n = int.parse(taksit.group(1)!);
      final rate = _percentNear(f, ['vade farki', 'faiz', 'aylik']);
      final price = _amountAfter(f, ['fiyat', 'tutar', 'uzerinden']) ?? listPrice;
      if (price == null) return const NegotiationResult(NegotiationAsk.installment, 'Hangi fiyat üzerinden taksit hesaplayayım?');
      if (n <= 0 || n > 60) return const NegotiationResult(NegotiationAsk.installment, 'Taksit sayısı 1 ile 60 arasında olmalı.');
      final total = rate == null ? price : price * (1 + rate / 100 * n);
      final monthly = total / n;
      final t = rate == null
          ? '${formatTl(price)}, $n taksit: ayda ${formatTl(monthly)}, vade farkı yok.'
          : '${formatTl(price)}, $n taksit, aylık ${_pct(rate)} basit vade farkıyla: toplam ${formatTl(total)}, ayda ${formatTl(monthly)}.';
      return NegotiationResult(NegotiationAsk.installment, t);
    }

    final asksDiscount = RegExp(r'(en fazla|ne kadar|kac|maksimum).{0,20}indirim|indirim (siniri|limiti|payi)').hasMatch(f);
    if (asksDiscount) {
      if (cost == null) return const NegotiationResult(NegotiationAsk.maxDiscount, 'Önce maliyeti söyle, ona göre indirim sınırını hesaplayayım.');
      if (listPrice == null) return const NegotiationResult(NegotiationAsk.maxDiscount, 'Liste fiyatın ne? İndirim sınırını ondan hesaplarım.');
      final room = listPrice! - minPrice!;
      if (room <= 0) {
        return NegotiationResult(NegotiationAsk.maxDiscount,
            'İndirim payın yok: liste fiyatı ${formatTl(listPrice!)}, taban fiyat ${formatTl(minPrice!)} (maliyet + ${_pct(minMarkupPct)}).');
      }
      return NegotiationResult(NegotiationAsk.maxDiscount,
          'En fazla ${formatTl(room)} indirim yapabilirsin (${_pct(room / listPrice! * 100)}). Taban fiyat ${formatTl(minPrice!)}, maliyet + ${_pct(minMarkupPct)}.');
    }

    final check = RegExp(r'(\d+(?:[.,]\d+)*)\s*(milyon|bin|k)?(?:\s+(\d{1,3}))?\s*(e|a|ye|ya|ne|na)?\s*(verirsem|versem|satarsam|satsam|birakirsam|indirirsem)').firstMatch(f);
    if (check != null) {
      if (cost == null) return const NegotiationResult(NegotiationAsk.priceCheck, 'Önce maliyeti söyle, kârı ona göre hesaplayayım.');
      final p = _amountFrom(check.group(1)!, check.group(2), check.group(3));
      if (p != null && p > 0) return NegotiationResult(NegotiationAsk.priceCheck, priceLine(p));
    }

    if (RegExp(r'(taban|minimum|en dusuk|asgari) (fiyat|satis)').hasMatch(f)) {
      if (cost == null) return const NegotiationResult(NegotiationAsk.minPrice, 'Önce maliyeti söyle.');
      return NegotiationResult(NegotiationAsk.minPrice,
          'Taban fiyat ${formatTl(minPrice!)}: maliyet ${formatTl(cost!)} + ${_pct(minMarkupPct)} kâr${minMarkupSet ? '' : ' (varsayılan, istersen "en az yüzde 20 kâr" de)'}.');
    }

    if (RegExp(r'pazarlik durumu|rakamlari (soyle|ozetle)|durum ne').hasMatch(f) || changed || opening) {
      return _status(opening ? NegotiationAsk.open : NegotiationAsk.status);
    }
    return null;
  }

  NegotiationResult _status(NegotiationAsk ask) {
    if (cost == null) {
      return NegotiationResult(ask, 'Pazarlık desteği açık. Maliyeti ve liste fiyatını söyle; taban fiyatı, indirim sınırını ve taksitleri hesaplarım. Hiçbir fiyatı senin yerine vermem.');
    }
    final parts = <String>['Maliyet ${formatTl(cost!)}', 'taban fiyat ${formatTl(minPrice!)} (${_pct(minMarkupPct)} kâr)'];
    if (listPrice != null) parts.add('liste ${formatTl(listPrice!)}: ${priceLine(listPrice!)}');
    return NegotiationResult(ask, '${parts.join(', ')}.');
  }
}
