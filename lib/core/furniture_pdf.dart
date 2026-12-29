import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'furniture.dart';
import 'negotiation.dart' show formatTl;

/// Madde 102 — PDF: teklif ve özet, kesim listesi, plaka yerleşimi.
/// Türkçe harfler için DejaVu Sans yazı tipi dışarıdan verilir.
Future<Uint8List> furniturePdf({
  required ByteData font,
  required ByteData boldFont,
  required String project,
  required ProjectTotals totals,
  CostReport? cost,
  String? quote,
}) async {
  final theme = pw.ThemeData.withFont(base: pw.Font.ttf(font), bold: pw.Font.ttf(boldFont));
  final doc = pw.Document(theme: theme, title: project, author: 'JARVIS', creator: 'AZRION Studios JARVIS');
  final small = const pw.TextStyle(fontSize: 9);

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(28),
    build: (_) => [
      pw.Text(project.isEmpty ? 'Mobilya projesi' : project, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      for (final r in totals.results) pw.Text('${r.spec.quantity} adet ${r.spec.title} mm'),
      if (quote != null) ...[pw.SizedBox(height: 12), pw.Text(quote)],
      pw.SizedBox(height: 14),
      pw.Text('Kesim listesi', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.TableHelper.fromTextArray(
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        cellStyle: small,
        headers: ['Ürün', 'Parça', 'Boy', 'En', 'Adet', 'Malzeme', 'Kal.', 'Bant U/K'],
        data: [
          for (final r in totals.results)
            for (final p in r.parts)
              [
                r.spec.title,
                p.name,
                mmText(p.length),
                mmText(p.width),
                '${p.qty * r.spec.quantity}',
                boardNames[p.board] ?? p.board,
                mmText(p.thickness),
                '${p.bandLong}/${p.bandShort}',
              ],
        ],
      ),
      pw.SizedBox(height: 10),
      for (final e in totals.layouts.entries)
        pw.Text('${boardNames[e.key]}: ${e.value.sheetCount} plaka '
            '(${mmText(e.value.sheetLength)}×${mmText(e.value.sheetWidth)}), doluluk %${(e.value.utilization * 100).round()}'),
      for (final e in totals.bandMeters.entries)
        pw.Text('${e.key == 'kalin' ? 'Kapak bandı' : 'Gövde bandı'}: ${mmText(e.value)} m'),
      pw.SizedBox(height: 8),
      pw.Text('Aksesuarlar', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      for (final a in totals.accessories.values) pw.Text('${a.name}: ${mmText(a.qty)} ${a.unit}', style: small),
      if (cost != null) ...[
        pw.SizedBox(height: 10),
        pw.Text('Maliyet (girdiğin birim fiyatlarla)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        for (final l in cost.lines)
          pw.Text('${l.label}: ${mmText(l.qty)} ${l.unit} × ${l.unitPrice == null ? 'fiyat yok' : formatTl(l.unitPrice!)}'
              '${l.total == null ? '' : ' = ${formatTl(l.total!)}'}', style: small),
        pw.Text('Bilinen toplam: ${formatTl(cost.known)}${cost.complete ? '' : ' (eksik fiyat var)'}'),
      ],
    ],
  ));

  for (final e in totals.layouts.entries) {
    final l = e.value;
    for (var i = 0; i < l.sheetCount; i++) {
      final placed = l.onSheet(i);
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) {
          const maxW = 790.0, maxH = 480.0;
          final scale = (maxW / l.sheetLength) < (maxH / l.sheetWidth) ? maxW / l.sheetLength : maxH / l.sheetWidth;
          return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('${boardNames[e.key]} plaka ${i + 1}/${l.sheetCount} — doluluk %${(l.sheetUtilization(i) * 100).round()}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.SizedBox(
              width: l.sheetLength * scale,
              height: l.sheetWidth * scale,
              child: pw.Stack(children: [
                pw.Container(decoration: pw.BoxDecoration(border: pw.Border.all(width: 1))),
                for (final p in placed)
                  pw.Positioned(
                    left: (l.trim + p.x) * scale,
                    // PDF'te y aşağı doğru; plakanın sol alt köşesi başlangıç.
                    top: (l.sheetWidth - l.trim - p.y - p.h) * scale,
                    child: pw.Container(
                      width: p.w * scale,
                      height: p.h * scale,
                      decoration: pw.BoxDecoration(color: PdfColors.grey200, border: pw.Border.all(width: 0.5)),
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text('${p.label}\n${mmText(p.rotated ? p.h : p.w)}×${mmText(p.rotated ? p.w : p.h)}',
                          style: const pw.TextStyle(fontSize: 6)),
                    ),
                  ),
              ]),
            ),
          ]);
        },
      ));
    }
  }
  return doc.save();
}
