import 'furniture.dart';

/// AR (madde 111) için saf mantık: mobilya kutularını AR ekranına giden
/// sayılara çevirir ve ARCore sonuçlarını Türkçe cümleye döker.
///
/// Ölçek bilerek değiştirilemez: sanal dolap, tasarımdaki gerçek mm ölçüsüyle
/// gösterilir. ARCore'un ölçümü yaklaşıktır; kesim için metreyle doğrulanır.

class ArPayload {
  /// Her kutu 6 sayı: x, y, z, sx, sy, sz (mm, köşe = sol-alt-arka).
  final List<double> boxes;

  /// Her kutu için malzeme: 0 gövde, 1 kapak, 2 arkalık.
  final List<int> boards;
  final double width, height, depth;
  final String label;
  const ArPayload(this.boxes, this.boards, this.width, this.height, this.depth, this.label);

  int get count => boards.length;

  Map<String, Object> toArgs() =>
      {'boxes': boxes, 'boards': boards, 'width': width, 'depth': depth, 'label': label};
}

/// Üst dolap duvara asılır: AR'da yaygın montaj yüksekliğinde (alt kenar
/// zeminden 1450 mm) gösterilir. Bu bir varsayımdır ve etikette yazar.
double arLiftFor(FurnitureKind k) => k == FurnitureKind.wallCabinet ? 1450 : 0;

int _boardCode(String board) => board == 'kapak' ? 1 : (board == 'arkalik' ? 2 : 0);

/// Kutuları AR'a hazırlar. Arkalık tasarımda gövdenin arkasında (z < 0) durur;
/// AR'da modeli zemine ve duvar önüne oturtmak için hepsi z ≥ 0 olacak şekilde
/// kaydırılır. Boyutsuz kutular atlanır.
ArPayload arPayloadFor(FurnitureSpec spec, FurnitureResult r) {
  var minX = double.infinity, minY = double.infinity, minZ = double.infinity;
  var maxX = -double.infinity, maxZ = -double.infinity, maxY = -double.infinity;
  final used = r.boxes.where((b) => b.sx > 0 && b.sy > 0 && b.sz > 0).toList();
  for (final b in used) {
    if (b.x < minX) minX = b.x;
    if (b.y < minY) minY = b.y;
    if (b.z < minZ) minZ = b.z;
    if (b.x + b.sx > maxX) maxX = b.x + b.sx;
    if (b.y + b.sy > maxY) maxY = b.y + b.sy;
    if (b.z + b.sz > maxZ) maxZ = b.z + b.sz;
  }
  if (used.isEmpty) {
    minX = minY = minZ = 0;
    maxX = spec.width;
    maxY = spec.height;
    maxZ = spec.depth;
  }
  final lift = arLiftFor(spec.kind);
  final boxes = <double>[];
  final boards = <int>[];
  for (final b in used) {
    boxes.addAll([b.x - minX, b.y - minY + lift, b.z - minZ, b.sx, b.sy, b.sz]);
    boards.add(_boardCode(b.board));
  }
  final w = maxX - minX, h = maxY - minY, d = maxZ - minZ;
  final name = furnitureNames[spec.kind] ?? 'Mobilya';
  final label = '$name ${w.round()}×${h.round()}×${d.round()} mm'
      '${lift > 0 ? ' · zeminden ${lift.round()} mm yukarıda (varsayılan)' : ''}';
  return ArPayload(boxes, boards, w, h, d, label);
}

/// ARCore'un `checkAvailability` sonucu.
enum ArSupport { ready, needsInstall, unsupported, unknown }

ArSupport arSupportFrom(String? code) {
  switch (code) {
    case 'SUPPORTED_INSTALLED':
      return ArSupport.ready;
    case 'SUPPORTED_APK_TOO_OLD':
    case 'SUPPORTED_NOT_INSTALLED':
      return ArSupport.needsInstall;
    case 'UNSUPPORTED_DEVICE_NOT_CAPABLE':
      return ArSupport.unsupported;
    default:
      // UNKNOWN_CHECKING, UNKNOWN_TIMED_OUT, UNKNOWN_ERROR, null
      return ArSupport.unknown;
  }
}

/// AR ekranı kapandığında dönen kodu Türkçe cümleye çevirir.
String arResultText(String? code) {
  switch (code) {
    case 'closed':
      return 'AR ekranını kapattım.';
    case 'unsupported':
      return 'Bu telefon ARCore desteklemiyor, bu yüzden odada gösteremiyorum. 3B görünüm mobilya ekranında duruyor.';
    case 'declined':
      return 'ARCore kurulumunu onaylamadığın için AR açılmadı.';
    case 'not_installed':
    case 'arcore_old':
      return 'AR için Google Play Hizmetleri (ARCore) kurulu ya da güncel değil. Play Store\'dan güncelleyip tekrar dene.';
    case 'sdk_old':
      return 'Uygulamadaki ARCore sürümü bu telefona göre eski kaldı; AR açılmadı.';
    case 'no_camera':
      return 'Kamera izni olmadan AR açamam.';
    case 'camera_busy':
      return 'Kamera başka bir yerde kullanılıyor; AR açılmadı. Kamerayı kullanan ekranı kapatıp tekrar dene.';
    default:
      if (code != null && code.startsWith('error:')) return 'AR açılırken bir hata oldu, odada gösteremedim.';
      return 'AR ekranından bir sonuç gelmedi.';
  }
}
