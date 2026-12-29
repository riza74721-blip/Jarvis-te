import 'dart:convert';

import '../comm/turkish_text.dart';
import 'negotiation.dart' show formatTl;

/// Madde 81 — iş defteri. Mobilya, yapı market, yazılım ve oyun işleri ayrı
/// tutulur. Bütün kayıtlar kullanıcının söylediklerinden oluşur; internetten
/// müşteri ya da rakip araştırması burada yapılmaz.

const businessAreas = {
  'mobilya': 'Mobilya',
  'yapi_market': 'Yapı market',
  'yazilim': 'Yazılım',
  'oyun': 'Oyun',
  'genel': 'Genel',
};

String? detectArea(String folded) {
  if (RegExp(r'yapi market|hirdavat|boya|nalbur|insaat malz').hasMatch(folded)) return 'yapi_market';
  if (RegExp(r'mobilya|dolap|mutfak|gardirop|vestiyer|kapak|tezgah|ic kapi|banyo dolab').hasMatch(folded)) return 'mobilya';
  if (RegExp(r'yazilim|web sitesi|site |sitesi|uygulama|program').hasMatch(folded)) return 'yazilim';
  if (RegExp(r'\boyun').hasMatch(folded)) return 'oyun';
  return null;
}

enum CustomerStatus { fresh, quoted, talking, won, lost }

const customerStatusNames = {
  CustomerStatus.fresh: 'yeni',
  CustomerStatus.quoted: 'teklif verildi',
  CustomerStatus.talking: 'görüşülüyor',
  CustomerStatus.won: 'kazanıldı',
  CustomerStatus.lost: 'kaybedildi',
};

class Customer {
  final String name;
  final String area;
  String need;
  CustomerStatus status;
  final DateTime created;
  DateTime lastContact;
  DateTime? followUp;
  Customer(this.name, this.area, this.need, this.status, this.created, this.lastContact, [this.followUp]);

  Map<String, dynamic> toJson() => {
        'n': name,
        'a': area,
        'need': need,
        's': status.name,
        'c': created.toIso8601String(),
        'l': lastContact.toIso8601String(),
        if (followUp != null) 'f': followUp!.toIso8601String(),
      };

  static Customer? fromJson(dynamic j) {
    if (j is! Map || j['n'] is! String) return null;
    final s = CustomerStatus.values.where((e) => e.name == j['s']).firstOrNull ?? CustomerStatus.fresh;
    return Customer(j['n'], j['a'] as String? ?? 'genel', j['need'] as String? ?? '', s,
        DateTime.tryParse('${j['c']}') ?? DateTime(2026), DateTime.tryParse('${j['l']}') ?? DateTime(2026),
        j['f'] == null ? null : DateTime.tryParse('${j['f']}'));
  }
}

class StockItem {
  final String name;
  final String unit;
  double qty;
  double? minQty;
  StockItem(this.name, this.unit, this.qty, [this.minQty]);
  bool get low => minQty != null && qty < minQty!;
  Map<String, dynamic> toJson() => {'n': name, 'u': unit, 'q': qty, if (minQty != null) 'm': minQty};
  static StockItem? fromJson(dynamic j) => j is Map && j['n'] is String
      ? StockItem(j['n'], j['u'] as String? ?? 'adet', (j['q'] as num?)?.toDouble() ?? 0, (j['m'] as num?)?.toDouble())
      : null;
}

class LedgerEntry {
  final DateTime at;
  final bool income;
  final double amount;
  final String area;
  final String note;
  const LedgerEntry(this.at, this.income, this.amount, this.area, this.note);
  Map<String, dynamic> toJson() => {'t': at.toIso8601String(), 'i': income, 'a': amount, 'ar': area, 'n': note};
  static LedgerEntry? fromJson(dynamic j) => j is Map && j['a'] is num
      ? LedgerEntry(DateTime.tryParse('${j['t']}') ?? DateTime(2026), j['i'] == true, (j['a'] as num).toDouble(),
          j['ar'] as String? ?? 'genel', j['n'] as String? ?? '')
      : null;
}

class SupplierPrice {
  final String item;
  final String supplier;
  final double price;
  final DateTime at;
  const SupplierPrice(this.item, this.supplier, this.price, this.at);
  Map<String, dynamic> toJson() => {'i': item, 's': supplier, 'p': price, 't': at.toIso8601String()};
  static SupplierPrice? fromJson(dynamic j) => j is Map && j['p'] is num
      ? SupplierPrice(j['i'] ?? '', j['s'] ?? '', (j['p'] as num).toDouble(), DateTime.tryParse('${j['t']}') ?? DateTime(2026))
      : null;
}

class Receivable {
  final String who;
  final double amount;
  final DateTime due;
  final String area;
  bool paid;
  Receivable(this.who, this.amount, this.due, this.area, [this.paid = false]);
  Map<String, dynamic> toJson() => {'w': who, 'a': amount, 'd': due.toIso8601String(), 'ar': area, 'p': paid};
  static Receivable? fromJson(dynamic j) => j is Map && j['a'] is num
      ? Receivable(j['w'] ?? '', (j['a'] as num).toDouble(), DateTime.tryParse('${j['d']}') ?? DateTime(2026),
          j['ar'] as String? ?? 'genel', j['p'] == true)
      : null;
}

class BusinessBook {
  final List<Customer> customers = [];
  final List<StockItem> stock = [];
  final List<LedgerEntry> ledger = [];
  final List<SupplierPrice> prices = [];
  final List<Receivable> receivables = [];

  static String key(String s) => trFold(s).replaceAll(RegExp(r"[’'`´].*$"), '').trim();

  Customer? customer(String name) {
    final k = key(name);
    return customers.where((c) => key(c.name) == k).firstOrNull ??
        customers.where((c) => key(c.name).split(' ').first == k.split(' ').first).firstOrNull;
  }

  StockItem? stockItem(String name) {
    final k = key(name);
    return stock.where((s) => key(s.name) == k).firstOrNull;
  }

  /// Aylık (veya verilen aralıktaki) gelir, gider ve kâr, iş alanına göre.
  Map<String, ({double income, double expense})> profitLoss(DateTime from, DateTime to, {String? area}) {
    final out = <String, ({double income, double expense})>{};
    for (final e in ledger) {
      if (e.at.isBefore(from) || !e.at.isBefore(to)) continue;
      if (area != null && e.area != area) continue;
      final p = out[e.area] ?? (income: 0.0, expense: 0.0);
      out[e.area] = e.income ? (income: p.income + e.amount, expense: p.expense) : (income: p.income, expense: p.expense + e.amount);
    }
    return out;
  }

  List<SupplierPrice> pricesFor(String item) {
    final k = key(item);
    final list = prices.where((p) => key(p.item) == k || key(p.item).contains(k)).toList();
    // Her tedarikçinin en son fiyatı.
    final latest = <String, SupplierPrice>{};
    for (final p in list) {
      final s = key(p.supplier);
      if (latest[s] == null || p.at.isAfter(latest[s]!.at)) latest[s] = p;
    }
    return latest.values.toList()..sort((a, b) => a.price.compareTo(b.price));
  }

  /// Takip zamanı gelmiş ya da 7 gündür konuşulmamış açık müşteriler.
  List<Customer> opportunities(DateTime now) => customers
      .where((c) => c.status != CustomerStatus.won && c.status != CustomerStatus.lost)
      .where((c) => (c.followUp != null && !c.followUp!.isAfter(now)) || now.difference(c.lastContact).inDays >= 7)
      .toList();

  List<Receivable> overdue(DateTime now) => receivables.where((r) => !r.paid && r.due.isBefore(now)).toList();

  String toJsonString() => jsonEncode({
        'c': customers.map((e) => e.toJson()).toList(),
        's': stock.map((e) => e.toJson()).toList(),
        'l': ledger.map((e) => e.toJson()).toList(),
        'p': prices.map((e) => e.toJson()).toList(),
        'r': receivables.map((e) => e.toJson()).toList(),
      });

  void loadJsonString(String? s) {
    if (s == null || s.isEmpty) return;
    try {
      final j = jsonDecode(s);
      if (j is! Map) return;
      List<T> list<T>(String k, T? Function(dynamic) f) =>
          [for (final e in (j[k] as List? ?? const [])) f(e)].whereType<T>().toList();
      customers
        ..clear()
        ..addAll(list('c', Customer.fromJson));
      stock
        ..clear()
        ..addAll(list('s', StockItem.fromJson));
      ledger
        ..clear()
        ..addAll(list('l', LedgerEntry.fromJson));
      prices
        ..clear()
        ..addAll(list('p', SupplierPrice.fromJson));
      receivables
        ..clear()
        ..addAll(list('r', Receivable.fromJson));
    } catch (_) {}
  }
}

String dateText(DateTime t) => '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}.${t.year}';

String profitLossText(Map<String, ({double income, double expense})> pl, String label) {
  if (pl.isEmpty) return '$label için gelir ya da gider kaydı yok.';
  final b = StringBuffer('$label: ');
  var ti = 0.0, te = 0.0;
  for (final e in pl.entries) {
    ti += e.value.income;
    te += e.value.expense;
    b.write('${businessAreas[e.key] ?? e.key} gelir ${formatTl(e.value.income)}, gider ${formatTl(e.value.expense)}, '
        '${e.value.income >= e.value.expense ? 'kâr' : 'zarar'} ${formatTl((e.value.income - e.value.expense).abs())}. ');
  }
  if (pl.length > 1) b.write('Toplam ${ti >= te ? 'kâr' : 'zarar'} ${formatTl((ti - te).abs())}.');
  return b.toString().trim();
}

const _monthNames = ['ocak', 'subat', 'mart', 'nisan', 'mayis', 'haziran', 'temmuz', 'agustos', 'eylul', 'ekim', 'kasim', 'aralik'];

/// "15 ocak", "3 gün sonra", "yarın", "haftaya" → tarih (saat 10:00).
DateTime? parseDueDate(String folded, DateTime now) {
  final base = DateTime(now.year, now.month, now.day, 10);
  if (folded.contains('yarin')) return base.add(const Duration(days: 1));
  if (folded.contains('haftaya')) return base.add(const Duration(days: 7));
  final rel = RegExp(r'(\d+)\s*(gun|hafta|ay) sonra').firstMatch(folded);
  if (rel != null) {
    final n = int.parse(rel.group(1)!);
    return switch (rel.group(2)) {
      'gun' => base.add(Duration(days: n)),
      'hafta' => base.add(Duration(days: 7 * n)),
      _ => DateTime(base.year, base.month + n, base.day, 10),
    };
  }
  final m = RegExp('(\\d{1,2})\\s*(${_monthNames.join('|')})').firstMatch(folded);
  if (m != null) {
    final month = _monthNames.indexOf(m.group(2)!) + 1;
    var d = DateTime(now.year, month, int.parse(m.group(1)!), 10);
    if (d.isBefore(base)) d = DateTime(now.year + 1, month, d.day, 10);
    return d;
  }
  return null;
}
