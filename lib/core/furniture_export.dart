import 'furniture.dart';
import 'negotiation.dart' show formatTl;

/// Madde 102 — dışa aktarma: Excel (CSV), DXF (plaka yerleşimi), OBJ (3B
/// model) ve teklif metni. PDF ayrıca furniture_pdf.dart içinde.

String _csvCell(String s) => s.contains(';') || s.contains('"') ? '"${s.replaceAll('"', '""')}"' : s;

/// Excel'in Türkçe ayarlarıyla açılan noktalı virgüllü CSV (UTF-8 BOM).
String cutListCsv(ProjectTotals t, {String project = ''}) {
  final b = StringBuffer('\uFEFF');
  if (project.isNotEmpty) b.writeln('Proje;${_csvCell(project)}');
  b.writeln('Ürün;Parça;Boy (mm, damar yönü);En (mm);Adet;Malzeme;Kalınlık (mm);Bantlı uzun kenar;Bantlı kısa kenar');
  for (final r in t.results) {
    for (final p in r.parts) {
      b.writeln(
        [
          _csvCell(r.spec.title),
          _csvCell(p.name),
          mmText(p.length),
          mmText(p.width),
          '${p.qty * r.spec.quantity}',
          boardNames[p.board] ?? p.board,
          mmText(p.thickness),
          '${p.bandLong}',
          '${p.bandShort}',
        ].join(';'),
      );
    }
  }
  b.writeln();
  b.writeln('Malzeme;Plaka sayısı;Doluluk');
  for (final e in t.layouts.entries) {
    b.writeln('${boardNames[e.key]};${e.value.sheetCount};%${(e.value.utilization * 100).round()}');
  }
  b.writeln();
  b.writeln('Bant;Metre');
  for (final e in t.bandMeters.entries) {
    b.writeln('${e.key == 'kalin' ? 'Kapak bandı' : 'Gövde bandı'};${mmText(e.value)}');
  }
  b.writeln();
  b.writeln('Aksesuar;Miktar;Birim');
  for (final a in t.accessories.values) {
    b.writeln('${_csvCell(a.name)};${mmText(a.qty)};${a.unit}');
  }
  return b.toString();
}

/// AutoCAD R12 uyumlu en sade DXF: her plaka alt alta, parçalar dikdörtgen ve yazı.
String layoutDxf(ProjectTotals t) {
  final b = StringBuffer('0\nSECTION\n2\nENTITIES\n');
  void line(double x1, double y1, double x2, double y2, String layer) {
    b.write(
      '0\nLINE\n8\n$layer\n10\n${x1.toStringAsFixed(1)}\n20\n${y1.toStringAsFixed(1)}\n30\n0.0\n'
      '11\n${x2.toStringAsFixed(1)}\n21\n${y2.toStringAsFixed(1)}\n31\n0.0\n',
    );
  }

  void rect(double x, double y, double w, double h, String layer) {
    line(x, y, x + w, y, layer);
    line(x + w, y, x + w, y + h, layer);
    line(x + w, y + h, x, y + h, layer);
    line(x, y + h, x, y, layer);
  }

  void text(double x, double y, double size, String s, String layer) {
    final ascii = s
        .replaceAll('ı', 'i')
        .replaceAll('İ', 'I')
        .replaceAll('ş', 's')
        .replaceAll('Ş', 'S')
        .replaceAll('ğ', 'g')
        .replaceAll('Ğ', 'G')
        .replaceAll('ü', 'u')
        .replaceAll('Ü', 'U')
        .replaceAll('ö', 'o')
        .replaceAll('Ö', 'O')
        .replaceAll('ç', 'c')
        .replaceAll('Ç', 'C')
        .replaceAll('â', 'a')
        .replaceAll('×', 'x');
    b.write('0\nTEXT\n8\n$layer\n10\n${x.toStringAsFixed(1)}\n20\n${y.toStringAsFixed(1)}\n30\n0.0\n40\n$size\n1\n$ascii\n');
  }

  var offsetY = 0.0;
  for (final e in t.layouts.entries) {
    final l = e.value;
    for (var i = 0; i < l.sheetCount; i++) {
      rect(0, offsetY, l.sheetLength, l.sheetWidth, 'PLAKA');
      text(0, offsetY + l.sheetWidth + 30, 40, '${boardNames[e.key]} plaka ${i + 1}/${l.sheetCount}', 'YAZI');
      for (final p in l.onSheet(i)) {
        final x = l.trim + p.x, y = offsetY + l.trim + p.y;
        rect(x, y, p.w, p.h, 'PARCA');
        text(x + 10, y + 10, 25, '${p.label} ${mmText(p.w)}x${mmText(p.h)}', 'YAZI');
      }
      offsetY += l.sheetWidth + 300;
    }
  }
  b.write('0\nENDSEC\n0\nEOF\n');
  return b.toString();
}

/// Bir ürünün 3B modeli (Wavefront OBJ, mm). [explode] mm cinsinden patlatma.
String assemblyObj(FurnitureResult r, {double explode = 0}) =>
    _obj([r], explode: explode, header: '# JARVIS mobilya modeli: ${r.spec.title}\n# Birim: mm\n');

/// Projedeki bütün ürünler yan yana, aralarında 200 mm boşlukla. Köşe
/// numaraları dosya boyunca sürer, böylece tek dosya geçerli kalır.
String projectObj(ProjectTotals t, {double explode = 0}) =>
    _obj(t.results, explode: explode, header: '# JARVIS mobilya projesi\n# Birim: mm\n');

String _obj(List<FurnitureResult> results, {required double explode, required String header}) {
  final b = StringBuffer(header);
  var base = 1;
  var shift = 0.0;
  for (final r in results) {
    if (results.length > 1) b.writeln('g ${r.spec.title.replaceAll(' ', '_')}');
    for (final x in r.boxes) {
      final ox = shift + x.x + x.ex * explode, oy = x.y + x.ey * explode, oz = x.z + x.ez * explode;
      b.writeln('o ${x.label.replaceAll(' ', '_')}');
      for (final c in [
        [0, 0, 0],
        [1, 0, 0],
        [1, 1, 0],
        [0, 1, 0],
        [0, 0, 1],
        [1, 0, 1],
        [1, 1, 1],
        [0, 1, 1],
      ]) {
        b.writeln(
          'v ${(ox + c[0] * x.sx).toStringAsFixed(1)} ${(oy + c[1] * x.sy).toStringAsFixed(1)} '
          '${(oz + c[2] * x.sz).toStringAsFixed(1)}',
        );
      }
      for (final f in [
        [1, 4, 3, 2],
        [5, 6, 7, 8],
        [1, 2, 6, 5],
        [2, 3, 7, 6],
        [3, 4, 8, 7],
        [4, 1, 5, 8],
      ]) {
        b.writeln('f ${f.map((i) => base + i - 1).join(' ')}');
      }
      base += 8;
    }
    shift += r.spec.width + 200;
  }
  return b.toString();
}

/// Taslak müşteri teklifi. Fiyat, kullanıcının girdiği maliyet ve kâr payından.
String quoteText({
  required String customer,
  required ProjectTotals totals,
  required CostReport cost,
  required double markupPct,
  double? vatPct,
  DateTime? date,
}) {
  final d = date ?? DateTime.now();
  final b = StringBuffer(
    'TEKLİF (taslak)\n${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}\n',
  );
  if (customer.isNotEmpty) b.writeln('Sayın $customer,');
  b.writeln();
  for (final r in totals.results) {
    b.writeln('- ${r.spec.quantity} adet ${r.spec.title} mm');
  }
  b.writeln();
  if (!cost.complete) {
    b.writeln('Fiyat eksik: ${cost.missing.map((l) => l.label).join(', ')}. Bu kalemler fiyata dahil değil.');
  }
  final net = cost.known * (1 + markupPct / 100);
  b.writeln('Fiyat: ${formatTl(net)}${vatPct == null ? ' (KDV hariç)' : ''}');
  if (vatPct != null) b.writeln('KDV %${vatPct.toStringAsFixed(0)} dahil: ${formatTl(net * (1 + vatPct / 100))}');
  b.writeln();
  b.writeln('Bu teklif taslaktır; geçerlilik ve son fiyat teklif sahibinin onayıyla kesinleşir.');
  return b.toString();
}
