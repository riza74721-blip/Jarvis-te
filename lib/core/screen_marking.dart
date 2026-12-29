import '../comm/turkish_text.dart';

/// Madde 95 — ekranda görsel işaretleme. Sesli komutu çözer; çizimin yeri
/// her zaman erişilebilirlik ağacındaki gerçek bir öğenin sınırlarından
/// gelir, koordinat uydurulmaz. Saf Dart, test edilebilir.
enum MarkShape { box, circle, arrow }

class MarkCommand {
  final String target; // ekranda aranacak yazı
  final MarkShape shape;
  final bool clear;
  const MarkCommand(this.target, this.shape, {this.clear = false});
  String get shapeKey => shape.name;
}

String _fold(String s) => trFold(s)
    .toLowerCase()
    .replaceAll('â', 'a')
    .replaceAll('î', 'i')
    .replaceAll('û', 'u')
    .replaceAll(RegExp(r'[^\w\s]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// "Ayarlar'ı ekranda işaretle", "Gönder düğmesini daire içine al",
/// "ekranda kaydet yazısına ok koy", "işaretleri kaldır".
MarkCommand? parseMarkCommand(String raw) {
  final f = _fold(raw);
  if (RegExp(r'^(isaret(leri|i)?|cizim(leri|i)?) (kaldir|sil|temizle)$').hasMatch(f) ||
      f == 'ekrandaki isaretleri kaldir') {
    return const MarkCommand('', MarkShape.box, clear: true);
  }
  MarkShape? shape;
  String? body;
  final circle = RegExp(r'^(?:ekranda )?(.+?) (?:daire icine al|yuvarlak icine al|etrafini ciz|cember icine al)$').firstMatch(f);
  final arrow = RegExp(r'^(?:ekranda )?(.+?) (?:ok koy|okla goster|ok ile goster)$').firstMatch(f);
  final box = RegExp(r'^(?:ekranda )?(.+?) (?:ekranda )?(?:isaretle|vurgula|ekranda goster)$').firstMatch(f);
  if (circle != null) {
    shape = MarkShape.circle;
    body = circle.group(1);
  } else if (arrow != null) {
    shape = MarkShape.arrow;
    body = arrow.group(1);
  } else if (box != null) {
    shape = MarkShape.box;
    body = box.group(1);
  }
  if (shape == null || body == null) return null;
  final target = _stripTarget(body);
  if (target.length < 2) return null;
  // Kamera, kişi ya da konum gibi ekran dışı şeyleri yakalamasın.
  if (RegExp(r'^(beni|onu|bunu|sunu|kamera|haritada|konumu)$').hasMatch(target)) return null;
  return MarkCommand(target, shape);
}

String _stripTarget(String body) {
  var t = body.trim();
  t = t.replaceAll(RegExp(r' (dugmesi|dugmesini|dugmesine|butonu|butonunu|butonuna|yazisi|yazisini|yazisina|simgesi|simgesini|simgesine|sekmesi|sekmesini|sekmesine|kutusu|kutusunu|kutusuna|alani|alanini|alanina)$'), '');
  // Kesme işaretinden kalan ekler: "ayarlar ı" -> "ayarlar".
  t = t.replaceAll(RegExp(r' (i|ı|u|ü|yi|yu|ni|nu|a|e|ya|ye|na|ne)$'), '');
  return t.trim();
}
