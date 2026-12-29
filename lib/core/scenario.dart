import '../comm/turkish_text.dart';

/// Madde 100 — senaryo simülasyonu. Hesap tamamen cihazda ve deterministiktir.
/// Kullanıcının verdiği sayılar "senin verin", JARVIS'in eklediği oranlar
/// "varsayım" olarak ayrı gösterilir.
class ScenarioInput {
  final double? investment; // başlangıç maliyeti
  final double? monthlyRevenue;
  final double? monthlyCost;
  final int? months; // süre
  const ScenarioInput({this.investment, this.monthlyRevenue, this.monthlyCost, this.months});
  bool get usable => investment != null && monthlyRevenue != null;
}

class ScenarioCase {
  final String name;
  final double revenueFactor;
  final double costFactor;
  final double? monthlyNet;
  final double? paybackMonths; // null: geri dönmüyor
  final double? totalAfter;
  const ScenarioCase(this.name, this.revenueFactor, this.costFactor, this.monthlyNet, this.paybackMonths, this.totalAfter);
}

/// Varsayılan oranlar; hepsi varsayımdır ve raporda öyle yazılır.
const scenarioAssumptions = {
  'iyimser': (1.25, 0.9),
  'normal': (1.0, 1.0),
  'kötümser': (0.6, 1.15),
};

double? _num(String s) {
  var t = s.replaceAll(' ', '');
  // 1.500.000 veya 1.500,5 Türkçe biçimi
  if (RegExp(r'^\d{1,3}(\.\d{3})+(,\d+)?$').hasMatch(t)) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else {
    t = t.replaceAll(',', '.');
  }
  return double.tryParse(t);
}

/// "200 bin", "1,5 milyon", "45.000" gibi ifadeleri sayıya çevirir.
double? parseTurkishAmount(String folded) {
  final m = RegExp(r'(\d[\d.,]*)\s*(bin|milyon|milyar|k)?').firstMatch(folded);
  if (m == null) return null;
  final base = _num(m.group(1)!);
  if (base == null) return null;
  final mult = switch (m.group(2)) { 'bin' || 'k' => 1e3, 'milyon' => 1e6, 'milyar' => 1e9, _ => 1.0 };
  return base * mult;
}

double? _after(String folded, List<String> keys) {
  for (final k in keys) {
    final m = RegExp('$k[^0-9]{0,20}(\\d[\\d.,]*\\s*(?:bin|milyon|milyar|k)?)').firstMatch(folded);
    if (m != null) return parseTurkishAmount(m.group(1)!);
  }
  return null;
}

ScenarioInput parseScenario(String text) {
  final f = trFold(text);
  final months = RegExp(r'(\d+)\s*(ay|yil)').firstMatch(f);
  int? mo;
  if (months != null) {
    final n = int.parse(months.group(1)!);
    mo = months.group(2) == 'yil' ? n * 12 : n;
  }
  return ScenarioInput(
    investment: _after(f, ['yatirim', 'baslangic', 'maliyet(?!i aylik)', 'sermaye']),
    monthlyRevenue: _after(f, ['aylik gelir', 'aylik ciro', 'aylik satis', 'ayda', 'gelir']),
    monthlyCost: _after(f, ['aylik gider', 'aylik masraf', 'gider', 'masraf']),
    months: mo,
  );
}

List<ScenarioCase> simulate(ScenarioInput i) {
  if (!i.usable) return const [];
  final out = <ScenarioCase>[];
  for (final e in scenarioAssumptions.entries) {
    final (rf, cf) = e.value;
    final net = i.monthlyRevenue! * rf - (i.monthlyCost ?? 0) * cf;
    final payback = net > 0 ? i.investment! / net : null;
    final total = i.months == null ? null : net * i.months! - i.investment!;
    out.add(ScenarioCase(e.key, rf, cf, net, payback, total));
  }
  return out;
}

String _tl(double v) {
  final neg = v < 0;
  final s = v.abs().round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '${neg ? '-' : ''}$s TL';
}

String scenarioSummary(ScenarioInput i) {
  if (!i.usable) {
    return 'Senaryo için en az başlangıç maliyetini ve aylık geliri söylemen lazım. Örnek: '
        '"senaryo: yatırım 200 bin, aylık gelir 30 bin, aylık gider 12 bin, 2 yıl".';
  }
  final b = StringBuffer('Senin verdiğin sayılar: yatırım ${_tl(i.investment!)}, aylık gelir ${_tl(i.monthlyRevenue!)}');
  b.write(i.monthlyCost == null ? ', aylık gider söylemedin (sıfır aldım). ' : ', aylık gider ${_tl(i.monthlyCost!)}. ');
  for (final c in simulate(i)) {
    b.write('${c.name[0].toUpperCase()}${c.name.substring(1)}: aylık net ${_tl(c.monthlyNet!)}');
    b.write(c.paybackMonths == null ? ', yatırım geri dönmüyor' : ', geri dönüş yaklaşık ${c.paybackMonths!.toStringAsFixed(1)} ay');
    if (c.totalAfter != null) b.write(', ${i.months} ay sonunda ${_tl(c.totalAfter!)}');
    b.write('. ');
  }
  b.write('İyimser gelir yüzde 25 fazla, kötümser gelir yüzde 40 az ve gider yüzde 15 fazla; bu oranlar benim varsayımım, gerçek veri değil.');
  return b.toString();
}
