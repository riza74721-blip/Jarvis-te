import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/business.dart';
import '../../core/furniture.dart' show mmText;
import '../../core/negotiation.dart' show formatTl;
import '../../services/stage5_service.dart';

/// Madde 81: iş defteri. Kayıtlar sesle ya da alttaki komut satırıyla eklenir;
/// bu ekran gösterir ve düzeltmeye izin verir.
class BusinessScreen extends StatefulWidget {
  const BusinessScreen({super.key});
  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  final s5 = Stage5Service.instance;
  final cmd = TextEditingController();
  String? area;
  String? lastReply;

  @override
  void initState() {
    super.initState();
    s5.addListener(_refresh);
  }

  @override
  void dispose() {
    s5.removeListener(_refresh);
    cmd.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _run() async {
    final text = cmd.text.trim();
    if (text.isEmpty) return;
    final r = await s5.handle(text);
    setState(() {
      lastReply = r == null ? 'Bunu iş defteri komutu olarak anlayamadım.' : (r.detail ?? r.speak);
      if (r != null) cmd.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = s5.book;
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('İş defteri'),
          actions: [
            PopupMenuButton<String?>(
              icon: const Icon(Icons.filter_alt_outlined),
              tooltip: 'Alan',
              onSelected: (v) => setState(() => area = v),
              itemBuilder: (_) => [
                const PopupMenuItem(value: null, child: Text('Hepsi')),
                for (final e in businessAreas.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
              ],
            ),
          ],
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Müşteriler'),
            Tab(text: 'Kâr-zarar'),
            Tab(text: 'Stok'),
            Tab(text: 'Alacaklar'),
            Tab(text: 'Fiyatlar'),
          ]),
        ),
        body: Column(children: [
          if (area != null)
            Padding(padding: const EdgeInsets.all(4), child: Text('Alan: ${businessAreas[area]}', style: const TextStyle(fontSize: 12))),
          Expanded(child: TabBarView(children: [_customers(b), _ledger(b), _stock(b), _receivables(b), _prices(b)])),
          if (lastReply != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Text(lastReply!, style: const TextStyle(fontSize: 12)),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: TextField(
                controller: cmd,
                onSubmitted: (_) => _run(),
                decoration: InputDecoration(
                  hintText: 'Örnek: gelir: 15 bin, mobilya, mutfak',
                  isDense: true,
                  suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: _run),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _empty(String hint) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(hint, textAlign: TextAlign.center)));

  Widget _customers(BusinessBook b) {
    final list = b.customers.where((c) => area == null || c.area == area).toList()
      ..sort((a, c) => c.lastContact.compareTo(a.lastContact));
    if (list.isEmpty) return _empty('Müşteri yok. "müşteri ekle: Elif, mutfak dolabı istiyor" de.');
    return ListView(children: [
      for (final c in list)
        ListTile(
          dense: true,
          title: Text('${c.name} · ${businessAreas[c.area]}'),
          subtitle: Text([
            if (c.need.isNotEmpty) c.need,
            'son görüşme ${dateText(c.lastContact)}',
            if (c.followUp != null) 'takip ${dateText(c.followUp!)}',
          ].join(' · ')),
          trailing: DropdownButton<CustomerStatus>(
            value: c.status,
            underline: const SizedBox(),
            items: [for (final s in CustomerStatus.values) DropdownMenuItem(value: s, child: Text(customerStatusNames[s]!))],
            onChanged: (s) {
              c.status = s!;
              c.lastContact = DateTime.now();
              s5.changed();
            },
          ),
          onLongPress: () => _confirmDelete('${c.name} silinsin mi?', () => b.customers.remove(c)),
        ),
    ]);
  }

  Widget _ledger(BusinessBook b) {
    final now = DateTime.now();
    final month = b.profitLoss(DateTime(now.year, now.month), now.add(const Duration(seconds: 1)), area: area);
    final year = b.profitLoss(DateTime(now.year), now.add(const Duration(seconds: 1)), area: area);
    final entries = b.ledger.where((e) => area == null || e.area == area).toList()..sort((a, c) => c.at.compareTo(a.at));
    if (entries.isEmpty) return _empty('Gelir-gider kaydı yok. "gelir: 15 bin, mobilya" ya da "gider: 2 bin boya" de.');
    final summary = '${profitLossText(month, 'Bu ay')}\n${profitLossText(year, 'Bu yıl')}';
    return ListView(children: [
      Card(
        child: ListTile(
          title: Text(summary, style: const TextStyle(fontSize: 13)),
          trailing: IconButton(icon: const Icon(Icons.share), onPressed: () => SharePlus.instance.share(ShareParams(text: summary))),
        ),
      ),
      for (final e in entries.take(200))
        ListTile(
          dense: true,
          leading: Icon(e.income ? Icons.south_west : Icons.north_east, color: e.income ? Colors.greenAccent : Colors.orangeAccent),
          title: Text('${e.income ? '+' : '−'}${formatTl(e.amount)} · ${businessAreas[e.area]}'),
          subtitle: Text('${dateText(e.at)}${e.note.isEmpty ? '' : ' · ${e.note}'}'),
          onLongPress: () => _confirmDelete('Bu kayıt silinsin mi?', () => b.ledger.remove(e)),
        ),
    ]);
  }

  Widget _stock(BusinessBook b) {
    if (b.stock.isEmpty) return _empty('Stok kaydı yok. "stok ekle 12 plaka beyaz sunta" de.');
    final list = [...b.stock]..sort((a, c) => (c.low ? 1 : 0).compareTo(a.low ? 1 : 0));
    return ListView(children: [
      for (final s in list)
        ListTile(
          dense: true,
          leading: Icon(s.low ? Icons.warning_amber : Icons.inventory_2_outlined, color: s.low ? Colors.orangeAccent : null),
          title: Text(s.name),
          subtitle: s.minQty == null ? null : Text('en az ${mmText(s.minQty!)} ${s.unit}'),
          trailing: Text('${mmText(s.qty)} ${s.unit}'),
          onLongPress: () => _confirmDelete('${s.name} stoktan silinsin mi?', () => b.stock.remove(s)),
        ),
    ]);
  }

  Widget _receivables(BusinessBook b) {
    final list = b.receivables.where((r) => area == null || r.area == area).toList()..sort((a, c) => a.due.compareTo(c.due));
    if (list.isEmpty) return _empty('Alacak yok. "fatura hatırlat: Kerem 8 bin 15 ocak" de.');
    final now = DateTime.now();
    return ListView(children: [
      for (final r in list)
        CheckboxListTile(
          dense: true,
          value: r.paid,
          title: Text('${r.who} · ${formatTl(r.amount)}'),
          subtitle: Text('${dateText(r.due)}${!r.paid && r.due.isBefore(now) ? ' · gecikmiş' : ''}'),
          onChanged: (v) {
            if (v == true && !r.paid) {
              r.paid = true;
              b.ledger.add(LedgerEntry(DateTime.now(), true, r.amount, r.area, '${r.who} ödemesi'));
            } else if (v == false && r.paid) {
              r.paid = false;
            }
            s5.changed();
          },
        ),
    ]);
  }

  Widget _prices(BusinessBook b) {
    if (b.prices.isEmpty) return _empty('Tedarikçi fiyatı yok. "fiyat kaydet: Kerem Kereste, beyaz sunta 1850" de.');
    final items = <String>{for (final p in b.prices) BusinessBook.key(p.item)};
    return ListView(children: [
      for (final k in items)
        Builder(builder: (_) {
          final list = b.pricesFor(k);
          if (list.isEmpty) return const SizedBox();
          return ExpansionTile(
            title: Text(list.first.item),
            subtitle: Text('en ucuz ${list.first.supplier}: ${formatTl(list.first.price)}'),
            children: [
              for (final p in list)
                ListTile(dense: true, title: Text(p.supplier), subtitle: Text('kayıt ${dateText(p.at)}'), trailing: Text(formatTl(p.price))),
            ],
          );
        }),
      const Padding(
        padding: EdgeInsets.all(12),
        child: Text('Fiyatlar senin kaydettiğin günkü fiyatlar; güncel olmayabilir.', style: TextStyle(fontSize: 11)),
      ),
    ]);
  }

  Future<void> _confirmDelete(String q, void Function() remove) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(q),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok == true) {
      remove();
      s5.changed();
    }
  }
}

/// FORGE çıktısı, teklif, kâr-zarar gibi uzun metinler için.
class Stage5TextScreen extends StatelessWidget {
  final String title;
  final String text;
  const Stage5TextScreen({super.key, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: [
        IconButton(
          icon: const Icon(Icons.share),
          tooltip: 'Paylaş',
          onPressed: () => SharePlus.instance.share(ShareParams(text: text, subject: title)),
        ),
      ]),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: SelectableText(text, style: const TextStyle(fontSize: 14, height: 1.4)),
      ),
    );
  }
}
