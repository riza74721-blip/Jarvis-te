import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ar_furniture.dart';
import '../../core/furniture.dart';
import '../../core/furniture_export.dart';
import '../../core/negotiation.dart' show formatTl;
import '../../core/sheet_optimizer.dart';
import '../../services/stage5_service.dart';

/// Madde 102: ölçü girişi, kesim listesi, plaka yerleşimi, ön ve 3B
/// (patlatılmış) görünüm, maliyet ve dışa aktarma. Bütün sayılar hesap
/// motorundan gelir; fiyatlar yalnızca kullanıcının girdikleri.
class FurnitureScreen extends StatefulWidget {
  const FurnitureScreen({super.key});
  @override
  State<FurnitureScreen> createState() => _FurnitureScreenState();
}

class _FurnitureScreenState extends State<FurnitureScreen> {
  final s5 = Stage5Service.instance;
  FurnitureKind kind = FurnitureKind.baseCabinet;
  final w = TextEditingController(), h = TextEditingController(), d = TextEditingController();
  final doors = TextEditingController(), shelves = TextEditingController(), drawers = TextEditingController(text: '0');
  final qty = TextEditingController(text: '1');
  int selected = 0;
  double explode = 0;
  bool front = false;

  @override
  void initState() {
    super.initState();
    s5.addListener(_refresh);
    _fillDefaults();
  }

  @override
  void dispose() {
    s5.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _fillDefaults() {
    final def = furnitureDefaults[kind]!;
    w.text = mmText(def.$1);
    h.text = mmText(def.$2);
    d.text = mmText(def.$3);
    doors.text = '';
    shelves.text = '';
  }

  double? _n(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.'));

  void _add() {
    final ww = _n(w), hh = _n(h), dd = _n(d);
    if (ww == null || hh == null || dd == null || ww < 100 || hh < 100 || dd < 10) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ölçüleri milimetre olarak gir.')));
      return;
    }
    s5.furniture.items.add(FurnitureSpec(kind, ww, hh, dd,
        doors: int.tryParse(doors.text), shelves: int.tryParse(shelves.text), drawers: int.tryParse(drawers.text) ?? 0,
        quantity: math.max(1, int.tryParse(qty.text) ?? 1)));
    selected = s5.furniture.items.length - 1;
    s5.changed();
  }

  @override
  Widget build(BuildContext context) {
    final p = s5.furniture;
    final t = p.totals();
    if (selected >= t.results.length) selected = math.max(0, t.results.length - 1);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(p.name.isEmpty ? 'Mobilya tasarımı' : p.name),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.ios_share),
              tooltip: 'Dışa aktar',
              enabled: p.items.isNotEmpty,
              onSelected: (k) async {
                final name = await s5.share(k);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(name == null ? 'Dosya hazırlanamadı.' : '$name hazır.')));
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'pdf', child: Text('PDF (kesim listesi ve teklif)')),
                PopupMenuItem(value: 'csv', child: Text('Excel (CSV)')),
                PopupMenuItem(value: 'dxf', child: Text('CAD (DXF plaka yerleşimi)')),
                PopupMenuItem(value: 'obj', child: Text('3B model (OBJ)')),
              ],
            ),
          ],
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Ölçü'),
            Tab(text: 'Kesim'),
            Tab(text: 'Plakalar'),
            Tab(text: 'Maliyet'),
          ]),
        ),
        body: TabBarView(children: [_design(t), _cutList(t), _sheets(t), _cost(t)]),
      ),
    );
  }

  // ── Ölçü ve görünüm ──
  Widget _design(ProjectTotals t) {
    final p = s5.furniture;
    Widget num(String label, TextEditingController c) => SizedBox(
          width: 92,
          child: TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: label, isDense: true)),
        );
    return ListView(padding: const EdgeInsets.all(12), children: [
      DropdownButton<FurnitureKind>(
        value: kind,
        isExpanded: true,
        items: [for (final k in FurnitureKind.values) DropdownMenuItem(value: k, child: Text(furnitureNames[k]!))],
        onChanged: (k) => setState(() {
          kind = k!;
          _fillDefaults();
        }),
      ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        num('Genişlik mm', w),
        num('Yükseklik mm', h),
        num('Derinlik mm', d),
        num('Kapak', doors),
        num('Raf', shelves),
        num('Çekmece', drawers),
        num('Adet', qty),
      ]),
      const SizedBox(height: 8),
      FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Projeye ekle ve hesapla')),
      const Text('Kapak ve raf boş kalırsa ölçüye göre seçilir. Sesle de söyleyebilirsin: "alt dolap 80x72x56 2 kapaklı".',
          style: TextStyle(fontSize: 11)),
      const Divider(),
      for (var i = 0; i < p.items.length; i++)
        ListTile(
          dense: true,
          selected: i == selected,
          title: Text(p.items[i].title),
          subtitle: Text('${t.results[i].partCount} parça${t.results[i].notes.isEmpty ? '' : ' · ${t.results[i].notes.first}'}'),
          onTap: () => setState(() => selected = i),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              p.items.removeAt(i);
              s5.changed();
            },
          ),
        ),
      if (t.results.isNotEmpty) ...[
        Row(children: [
          ChoiceChip(label: const Text('3B'), selected: !front, onSelected: (_) => setState(() => front = false)),
          const SizedBox(width: 8),
          ChoiceChip(label: const Text('Ön görünüş'), selected: front, onSelected: (_) => setState(() => front = true)),
          if (!front)
            Expanded(
              child: Slider(value: explode, max: 1, label: 'Patlatma', onChanged: (v) => setState(() => explode = v)),
            ),
        ]),
        AspectRatio(
          aspectRatio: 1.1,
          child: Card(
            child: CustomPaint(painter: _AssemblyPainter(t.results[selected], explode: explode * 250, front: front)),
          ),
        ),
        const Text('Çizim ölçeklidir; renkler: gövde gri, kapak mavi, arkalık açık.', style: TextStyle(fontSize: 11)),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => _openAr(p.items[selected], t.results[selected]),
          icon: const Icon(Icons.view_in_ar),
          label: const Text('Odada göster (AR)'),
        ),
      ],
    ]);
  }

  /// ARCore varsa seçili ürünü gerçek ölçüde odaya koyar; yoksa nedenini söyler.
  Future<void> _openAr(FurnitureSpec spec, FurnitureResult r) async {
    final messenger = ScaffoldMessenger.of(context);
    final support = arSupportFrom(await s5.arAvailability());
    String msg;
    if (support == ArSupport.unsupported) {
      msg = arResultText('unsupported');
    } else if (support == ArSupport.unknown) {
      msg = 'ARCore desteğini şu an kontrol edemedim, AR açılmadı.';
    } else {
      final code = await s5.openAr(arPayloadFor(spec, r));
      msg = code == 'closed' ? 'AR kapandı. Yerleşim ARCore ölçümüne dayanır; kesimden önce metreyle doğrula.' : arResultText(code);
    }
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── Kesim listesi ──
  Widget _cutList(ProjectTotals t) {
    if (t.results.isEmpty) return const Center(child: Text('Projede ürün yok.'));
    final rows = <DataRow>[];
    for (final part in t.allParts) {
      rows.add(DataRow(cells: [
        DataCell(Text(part.name)),
        DataCell(Text(mmText(part.length))),
        DataCell(Text(mmText(part.width))),
        DataCell(Text('${part.qty}')),
        DataCell(Text('${boardNames[part.board]} ${mmText(part.thickness)}')),
        DataCell(Text('${part.bandLong}U ${part.bandShort}K')),
      ]));
    }
    return ListView(padding: const EdgeInsets.all(8), children: [
      Text('Boy: damar yönü. Bant: uzun (U) ve kısa (K) kenar sayısı.', style: Theme.of(context).textTheme.bodySmall),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(columnSpacing: 14, headingRowHeight: 34, dataRowMinHeight: 30, dataRowMaxHeight: 36, columns: const [
          DataColumn(label: Text('Parça')),
          DataColumn(label: Text('Boy'), numeric: true),
          DataColumn(label: Text('En'), numeric: true),
          DataColumn(label: Text('Adet'), numeric: true),
          DataColumn(label: Text('Malzeme')),
          DataColumn(label: Text('Bant')),
        ], rows: rows),
      ),
      const Divider(),
      for (final e in t.bandMeters.entries)
        ListTile(dense: true, title: Text(e.key == 'kalin' ? 'Kapak bandı' : 'Gövde bandı'), trailing: Text('${mmText(e.value)} m')),
      const Divider(),
      for (final a in t.accessories.values)
        ListTile(dense: true, title: Text(a.name), trailing: Text('${mmText(a.qty)} ${a.unit}')),
      for (final r in t.results)
        for (final n in r.notes) ListTile(dense: true, leading: const Icon(Icons.info_outline, size: 18), title: Text(n)),
    ]);
  }

  // ── Plakalar ──
  Widget _sheets(ProjectTotals t) {
    if (t.layouts.isEmpty) return const Center(child: Text('Plakaya yerleşecek parça yok.'));
    final m = s5.furniture.settings;
    return ListView(padding: const EdgeInsets.all(8), children: [
      Text('Plaka ${mmText(m.sheetLength)}×${mmText(m.sheetWidth)} mm, testere payı ${mmText(m.kerf)} mm, '
          'kenar kırpma ${mmText(m.trim)} mm. ${m.bodyGrain ? 'Damarlı: parçalar döndürülmedi.' : 'Damarsız: parçalar döndürülebilir.'}',
          style: Theme.of(context).textTheme.bodySmall),
      for (final e in t.layouts.entries) ...[
        const SizedBox(height: 8),
        Text('${boardNames[e.key]}: ${e.value.sheetCount} plaka, doluluk %${(e.value.utilization * 100).round()}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        if (e.value.tooBig.isNotEmpty)
          Text('Plakaya sığmayan: ${e.value.tooBig.map((x) => x.label).join(', ')}', style: const TextStyle(color: Colors.redAccent)),
        for (var i = 0; i < e.value.sheetCount; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: AspectRatio(
              aspectRatio: e.value.sheetLength / e.value.sheetWidth,
              child: CustomPaint(painter: _SheetPainter(e.value, i)),
            ),
          ),
      ],
    ]);
  }

  // ── Maliyet ──
  Widget _cost(ProjectTotals t) {
    final p = s5.furniture;
    if (t.results.isEmpty) return const Center(child: Text('Projede ürün yok.'));
    final keys = <(String, String, String)>[
      for (final b in t.layouts.keys) ('plaka:$b', '${boardNames[b]} plakası', 'plaka'),
      for (final b in t.bandMeters.keys) ('bant:$b', b == 'kalin' ? 'Kapak bandı' : 'Gövde bandı', 'metre'),
      for (final a in t.accessories.values) (accessoryPriceKey(a.name), a.name, a.unit),
      ('iscilik', 'İşçilik', 'ünite'),
    ];
    final c = costReport(t, p.prices);
    return ListView(padding: const EdgeInsets.all(8), children: [
      const Text('Birim fiyatları sen girersin; JARVIS fiyat uydurmaz.', style: TextStyle(fontSize: 12)),
      for (final k in keys)
        ListTile(
          dense: true,
          title: Text(k.$2),
          subtitle: Text('birim: ${k.$3}'),
          trailing: SizedBox(
            width: 110,
            child: TextFormField(
              key: ValueKey('${k.$1}:${p.prices[k.$1]}'),
              initialValue: p.prices[k.$1] == null ? '' : mmText(p.prices[k.$1]!),
              keyboardType: TextInputType.number,
              textAlign: TextAlign.end,
              decoration: const InputDecoration(suffixText: 'TL', isDense: true, hintText: 'fiyat'),
              onFieldSubmitted: (v) {
                final n = double.tryParse(v.replaceAll(',', '.'));
                if (n == null) {
                  p.prices.remove(k.$1);
                } else {
                  p.prices[k.$1] = n;
                }
                s5.changed();
              },
            ),
          ),
        ),
      const Divider(),
      ListTile(
        title: Text('Bilinen maliyet: ${formatTl(c.known)}'),
        subtitle: Text(c.complete ? 'Bütün kalemlerin fiyatı var.' : '${c.missing.length} kalemin fiyatı yok, toplam eksik.'),
      ),
      Row(children: [
        Expanded(
          child: TextFormField(
            key: ValueKey('mk:${p.markup}'),
            initialValue: p.markup == null ? '' : mmText(p.markup!),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Kâr payı %', isDense: true),
            onFieldSubmitted: (v) {
              p.markup = double.tryParse(v.replaceAll(',', '.'));
              s5.changed();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            key: ValueKey('cu:${p.customer}'),
            initialValue: p.customer,
            decoration: const InputDecoration(labelText: 'Müşteri', isDense: true),
            onFieldSubmitted: (v) {
              p.customer = v.trim();
              s5.changed();
            },
          ),
        ),
      ]),
      CheckboxListTile(
        dense: true,
        value: p.vat != null,
        title: const Text('KDV %20 ekle'),
        onChanged: (v) {
          p.vat = v == true ? 20 : null;
          s5.changed();
        },
      ),
      FilledButton(
        onPressed: p.markup == null
            ? null
            : () {
                p.lastQuote = quoteText(customer: p.customer, totals: t, cost: c, markupPct: p.markup!, vatPct: p.vat);
                s5.changed();
              },
        child: const Text('Taslak teklif oluştur'),
      ),
      if (p.lastQuote != null) Card(child: Padding(padding: const EdgeInsets.all(12), child: SelectableText(p.lastQuote!))),
    ]);
  }
}

const _boardColors = {
  'govde': Color(0xFFB0B7C0),
  'kapak': Color(0xFF4FA3D9),
  'arkalik': Color(0xFFE3D9C6),
  'ayri': Color(0xFFC9A06B),
};

class _AssemblyPainter extends CustomPainter {
  final FurnitureResult r;
  final double explode;
  final bool front;
  _AssemblyPainter(this.r, {required this.explode, required this.front});

  @override
  void paint(Canvas canvas, Size size) {
    if (r.boxes.isEmpty) return;
    const k = 0.45; // derinlik çarpanı (eğik izdüşüm)
    Offset pt(double x, double y, double z, double depth) =>
        front ? Offset(x, -y) : Offset(x + (depth - z) * k * 0.8, -y - (depth - z) * k * 0.6);
    final depth = r.spec.depth;
    final boxes = [
      for (final b in r.boxes)
        (b, b.x + b.ex * explode, b.y + b.ey * explode, b.z + b.ez * explode),
    ];
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (final (b, x, y, z) in boxes) {
      for (final c in [
        pt(x, y, z, depth), pt(x + b.sx, y + b.sy, z, depth), pt(x, y, z + b.sz, depth), pt(x + b.sx, y + b.sy, z + b.sz, depth),
      ]) {
        minX = math.min(minX, c.dx);
        maxX = math.max(maxX, c.dx);
        minY = math.min(minY, c.dy);
        maxY = math.max(maxY, c.dy);
      }
    }
    final scale = math.min((size.width - 24) / (maxX - minX), (size.height - 24) / (maxY - minY));
    Offset tr(Offset o) => Offset(12 + (o.dx - minX) * scale, 12 + (o.dy - minY) * scale);
    boxes.sort((a, b) => (a.$4 + a.$1.sz).compareTo(b.$4 + b.$1.sz));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.black54;
    for (final (b, x, y, z) in boxes) {
      final fill = Paint()..color = _boardColors[b.board] ?? Colors.grey;
      final zf = z + b.sz;
      final faces = <List<Offset>>[
        if (!front) [pt(x, y + b.sy, zf, depth), pt(x + b.sx, y + b.sy, zf, depth), pt(x + b.sx, y + b.sy, z, depth), pt(x, y + b.sy, z, depth)],
        if (!front) [pt(x + b.sx, y, zf, depth), pt(x + b.sx, y, z, depth), pt(x + b.sx, y + b.sy, z, depth), pt(x + b.sx, y + b.sy, zf, depth)],
        [pt(x, y, zf, depth), pt(x + b.sx, y, zf, depth), pt(x + b.sx, y + b.sy, zf, depth), pt(x, y + b.sy, zf, depth)],
      ];
      for (var i = 0; i < faces.length; i++) {
        final path = Path()..addPolygon(faces[i].map(tr).toList(), true);
        final shade = !front && i < 2 ? (i == 0 ? 0.88 : 0.75) : 1.0;
        canvas.drawPath(path, Paint()..color = Color.lerp(Colors.black, fill.color, shade)!);
        canvas.drawPath(path, stroke);
      }
    }
    if (front && explode == 0) {
      final tp = TextPainter(
          text: TextSpan(
              text: '${mmText(r.spec.width)} × ${mmText(r.spec.height)} mm', style: const TextStyle(fontSize: 11, color: Colors.white70)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(12, size.height - tp.height - 2));
    }
  }

  @override
  bool shouldRepaint(_AssemblyPainter o) => o.r != r || o.explode != explode || o.front != front;
}

class _SheetPainter extends CustomPainter {
  final SheetLayout l;
  final int sheet;
  _SheetPainter(this.l, this.sheet);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / l.sheetLength;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF3A3F47));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.black;
    for (final p in l.onSheet(sheet)) {
      final rect = Rect.fromLTWH((p.x + l.trim) * s, (p.y + l.trim) * s, p.w * s, p.h * s);
      canvas.drawRect(rect, Paint()..color = p.rotated ? const Color(0xFFD9C9A3) : const Color(0xFFEDE3CC));
      canvas.drawRect(rect, edge);
      final tp = TextPainter(
          text: TextSpan(text: '${p.label}\n${mmText(p.w)}×${mmText(p.h)}',
              style: const TextStyle(fontSize: 8, color: Colors.black87)),
          textDirection: TextDirection.ltr,
          maxLines: 2)
        ..layout(maxWidth: math.max(0, rect.width - 2));
      if (tp.height < rect.height && rect.width > 18) tp.paint(canvas, rect.topLeft + const Offset(2, 1));
    }
  }

  @override
  bool shouldRepaint(_SheetPainter o) => o.l != l || o.sheet != sheet;
}
