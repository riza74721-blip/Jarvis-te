import 'dart:math' as math;

import '../comm/turkish_text.dart';
import 'sheet_optimizer.dart';

/// Madde 102 — mobilya hesap motoru. Bütün ölçüler milimetre. Parça
/// ölçüleri malzeme kalınlığı, kapak boşlukları, testere payı, damar yönü
/// ve kenar bandı ile hesaplanır. Fiyat uydurulmaz: birim fiyatı
/// kullanıcı girmediyse maliyette "fiyat yok" denir.

enum FurnitureKind { baseCabinet, wallCabinet, wardrobe, bathroomCabinet, tvUnit, hallCabinet, interiorDoor }

const furnitureNames = {
  FurnitureKind.baseCabinet: 'Mutfak alt dolabı',
  FurnitureKind.wallCabinet: 'Mutfak üst dolabı',
  FurnitureKind.wardrobe: 'Gardırop',
  FurnitureKind.bathroomCabinet: 'Banyo dolabı',
  FurnitureKind.tvUnit: 'TV ünitesi',
  FurnitureKind.hallCabinet: 'Vestiyer',
  FurnitureKind.interiorDoor: 'İç kapı',
};

/// Varsayılan ölçüler (genişlik, yükseklik, derinlik). İç kapıda derinlik = duvar kalınlığı.
const furnitureDefaults = {
  FurnitureKind.baseCabinet: (600.0, 720.0, 560.0),
  FurnitureKind.wallCabinet: (600.0, 720.0, 320.0),
  FurnitureKind.wardrobe: (1500.0, 2400.0, 600.0),
  FurnitureKind.bathroomCabinet: (800.0, 600.0, 450.0),
  FurnitureKind.tvUnit: (1800.0, 450.0, 400.0),
  FurnitureKind.hallCabinet: (900.0, 1900.0, 350.0),
  FurnitureKind.interiorDoor: (900.0, 2100.0, 150.0),
};

/// Plaka türleri. 'ayri' plakadan kesilmeyen (hazır alınan / ayrı üretilen) parçalar.
const boardNames = {'govde': 'Gövde', 'arkalik': 'Arkalık', 'kapak': 'Kapak', 'ayri': 'Ayrı malzeme'};

class MaterialSettings {
  final double bodyThickness;
  final double backThickness;
  final double frontThickness;
  final double sheetLength;
  final double sheetWidth;
  final double kerf;
  final double trim;
  final double doorGap;
  final double reveal;

  /// Damarlı (ahşap desenli) malzemede parçalar döndürülmez.
  final bool bodyGrain;
  final bool frontGrain;
  final double bodyBand; // mm
  final double frontBand; // mm

  const MaterialSettings({
    this.bodyThickness = 18,
    this.backThickness = 8,
    this.frontThickness = 18,
    this.sheetLength = 2800,
    this.sheetWidth = 2100,
    this.kerf = 4,
    this.trim = 10,
    this.doorGap = 3,
    this.reveal = 2,
    this.bodyGrain = false,
    this.frontGrain = false,
    this.bodyBand = 0.8,
    this.frontBand = 1,
  });

  MaterialSettings copyWith({
    double? bodyThickness,
    double? backThickness,
    double? frontThickness,
    double? sheetLength,
    double? sheetWidth,
    double? kerf,
    double? trim,
    bool? bodyGrain,
    bool? frontGrain,
    double? bodyBand,
    double? frontBand,
  }) =>
      MaterialSettings(
        bodyThickness: bodyThickness ?? this.bodyThickness,
        backThickness: backThickness ?? this.backThickness,
        frontThickness: frontThickness ?? this.frontThickness,
        sheetLength: sheetLength ?? this.sheetLength,
        sheetWidth: sheetWidth ?? this.sheetWidth,
        kerf: kerf ?? this.kerf,
        trim: trim ?? this.trim,
        doorGap: doorGap,
        reveal: reveal,
        bodyGrain: bodyGrain ?? this.bodyGrain,
        frontGrain: frontGrain ?? this.frontGrain,
        bodyBand: bodyBand ?? this.bodyBand,
        frontBand: frontBand ?? this.frontBand,
      );

  Map<String, dynamic> toJson() => {
        'bt': bodyThickness,
        'kt': backThickness,
        'ft': frontThickness,
        'sl': sheetLength,
        'sw': sheetWidth,
        'kerf': kerf,
        'trim': trim,
        'bg': bodyGrain,
        'fg': frontGrain,
        'bb': bodyBand,
        'fb': frontBand,
      };

  static MaterialSettings fromJson(dynamic j) {
    if (j is! Map) return const MaterialSettings();
    double d(String k, double v) => (j[k] as num?)?.toDouble() ?? v;
    return MaterialSettings(
      bodyThickness: d('bt', 18),
      backThickness: d('kt', 8),
      frontThickness: d('ft', 18),
      sheetLength: d('sl', 2800),
      sheetWidth: d('sw', 2100),
      kerf: d('kerf', 4),
      trim: d('trim', 10),
      bodyGrain: j['bg'] == true,
      frontGrain: j['fg'] == true,
      bodyBand: d('bb', 0.8),
      frontBand: d('fb', 1),
    );
  }
}

class FurnitureSpec {
  final FurnitureKind kind;
  final double width;
  final double height;
  final double depth;

  /// null = otomatik.
  final int? doors;
  final int? shelves;
  final int drawers;
  final int quantity;
  const FurnitureSpec(this.kind, this.width, this.height, this.depth,
      {this.doors, this.shelves, this.drawers = 0, this.quantity = 1});

  String get title => '${furnitureNames[kind]} ${mmText(width)}×${mmText(height)}×${mmText(depth)}';

  Map<String, dynamic> toJson() => {
        'k': kind.name,
        'w': width,
        'h': height,
        'd': depth,
        if (doors != null) 'doors': doors,
        if (shelves != null) 'shelves': shelves,
        'drawers': drawers,
        'q': quantity,
      };

  static FurnitureSpec? fromJson(dynamic j) {
    if (j is! Map) return null;
    final k = FurnitureKind.values.where((e) => e.name == j['k']).firstOrNull;
    if (k == null) return null;
    return FurnitureSpec(k, (j['w'] as num).toDouble(), (j['h'] as num).toDouble(), (j['d'] as num).toDouble(),
        doors: j['doors'] as int?, shelves: j['shelves'] as int?, drawers: (j['drawers'] as int?) ?? 0,
        quantity: (j['q'] as int?) ?? 1);
  }
}

/// 3B görünüm için bir parçanın yerleşimi (x genişlik, y yükseklik, z derinlik; z=0 arka).
class AssemblyBox {
  final String label;
  final String board;
  final double x, y, z, sx, sy, sz;

  /// Patlatılmış görünümde parçanın kaydırılacağı yön.
  final double ex, ey, ez;
  const AssemblyBox(this.label, this.board, this.x, this.y, this.z, this.sx, this.sy, this.sz,
      [this.ex = 0, this.ey = 0, this.ez = 0]);
}

class FurniturePart {
  final String name;

  /// Damar yönündeki ölçü.
  final double length;
  final double width;
  final int qty;
  final String board;
  final double thickness;

  /// Bantlanan uzun / kısa kenar sayısı (0..2).
  final int bandLong;
  final int bandShort;

  /// 'ince' (gövde) | 'kalin' (kapak) | '' bant yok.
  final String bandKind;
  const FurniturePart(this.name, this.length, this.width, this.qty, this.board, this.thickness,
      {this.bandLong = 0, this.bandShort = 0, this.bandKind = ''});

  /// Bant metrajı (mm): kenar uzunluğu + her kenar için 30 mm fire.
  double get bandMm => qty * (bandLong * (length + 30) + bandShort * (width + 30));
}

class Accessory {
  final String name;
  final double qty;
  final String unit;
  const Accessory(this.name, this.qty, [this.unit = 'adet']);
}

class FurnitureResult {
  final FurnitureSpec spec;
  final List<FurniturePart> parts;
  final List<Accessory> accessories;
  final List<AssemblyBox> boxes;
  final List<String> notes;
  const FurnitureResult(this.spec, this.parts, this.accessories, this.boxes, this.notes);

  int get partCount => parts.fold(0, (a, p) => a + p.qty);
}

String mmText(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1).replaceAll('.', ',');
}

int hingesFor(double doorHeight) => doorHeight <= 900
    ? 2
    : doorHeight <= 1600
        ? 3
        : doorHeight <= 2000
            ? 4
            : 5;

/// Çekmece rayı boyu: derinlikten 50 mm eksik, 50'nin katına yuvarlanır (250–600).
double railLength(double depth) => math.min(600, math.max(250, ((depth - 50) / 50).floor() * 50.0));

class _Builder {
  final MaterialSettings m;
  final FurnitureSpec s;
  final parts = <FurniturePart>[];
  final acc = <String, double>{};
  final units = <String, String>{};
  final boxes = <AssemblyBox>[];
  final notes = <String>[];
  _Builder(this.m, this.s);

  double get t => m.bodyThickness;

  void part(String name, double length, double width, int qty, String board,
      {int bandLong = 0, int bandShort = 0, double? thickness}) {
    if (qty <= 0 || length <= 0 || width <= 0) return;
    final th = thickness ?? (board == 'arkalik' ? m.backThickness : board == 'kapak' ? m.frontThickness : t);
    final kind = bandLong + bandShort == 0 ? '' : (board == 'kapak' ? 'kalin' : 'ince');
    parts.add(FurniturePart(name, length, width, qty, board, th,
        bandLong: bandLong, bandShort: bandShort, bandKind: kind));
  }

  void add(String name, double qty, [String unit = 'adet']) {
    if (qty <= 0) return;
    acc[name] = (acc[name] ?? 0) + qty;
    units[name] = unit;
  }

  void box(String label, String board, double x, double y, double z, double sx, double sy, double sz,
          [double ex = 0, double ey = 0, double ez = 0]) =>
      boxes.add(AssemblyBox(label, board, x, y, z, sx, sy, sz, ex, ey, ez));

  /// Yan, alt, üst ve arkalık. [rails] true ise üst tabla yerine iki kuşak.
  void carcass({required double bottomY, bool rails = false, bool top = true}) {
    final w = s.width, h = s.height, d = s.depth;
    final inner = w - 2 * t;
    part('Yan', h, d, 2, 'govde', bandLong: 1);
    box('Yan', 'govde', 0, 0, 0, t, h, d, -1);
    box('Yan', 'govde', w - t, 0, 0, t, h, d, 1);
    part('Alt tabla', inner, d, 1, 'govde', bandLong: 1);
    box('Alt tabla', 'govde', t, bottomY, 0, inner, t, d, 0, -1);
    if (rails) {
      part('Üst kuşak', inner, 100, 2, 'govde', bandLong: 1);
      box('Üst kuşak', 'govde', t, h - t, d - 100, inner, t, 100, 0, 1);
      box('Üst kuşak', 'govde', t, h - t, 0, inner, t, 100, 0, 1);
    } else if (top) {
      part('Üst tabla', inner, d, 1, 'govde', bandLong: 1);
      box('Üst tabla', 'govde', t, h - t, 0, inner, t, d, 0, 1);
    }
    final backH = h - bottomY - 4;
    part('Arkalık', w - 4, backH, 1, 'arkalik');
    box('Arkalık', 'arkalik', 2, bottomY + 2, -m.backThickness, w - 4, backH, m.backThickness, 0, 0, -1);
    add('Konfirmat vidası', (rails ? 3 : (top ? 2 : 1)) * 4.0);
  }

  void shelves(int count, double width, double x0, double yFrom, double yTo) {
    if (count <= 0) return;
    final sd = s.depth - 20;
    part('Raf', width - 2, sd, count, 'govde', bandLong: 1);
    for (var i = 1; i <= count; i++) {
      final y = yFrom + (yTo - yFrom) * i / (count + 1);
      box('Raf', 'govde', x0 + 1, y, 0, width - 2, t, sd, 0, 0, 0.6);
    }
    add('Raf pimi', 4.0 * count);
  }

  /// Kapakları [y0..y1] aralığına yerleştirir (tam bindirme).
  void doors(int n, double y0, double y1, {String name = 'Kapak'}) {
    if (n <= 0) return;
    final w = s.width;
    final dw = (w - 2 * m.reveal - m.doorGap * (n - 1)) / n;
    final dh = (y1 - y0) - 2 * m.reveal;
    if (dh <= 0) return;
    part(name, dh, dw, n, 'kapak', bandLong: 2, bandShort: 2);
    for (var i = 0; i < n; i++) {
      box(name, 'kapak', m.reveal + i * (dw + m.doorGap), y0 + m.reveal, s.depth, dw, dh, m.frontThickness, 0, 0, 1.6);
    }
    add('Menteşe', (hingesFor(dh) * n).toDouble());
    add('Kulp', n.toDouble());
  }

  /// Çekmece önleri [y1]'den aşağı doğru, her biri [frontH] yüksekliğinde.
  double drawers(int count, double topY, double frontH) {
    if (count <= 0) return topY;
    final w = s.width;
    final fw = w - 2 * m.reveal;
    part('Çekmece önü', frontH - m.doorGap, fw, count, 'kapak', bandLong: 2, bandShort: 2);
    var y = topY;
    for (var i = 0; i < count; i++) {
      y -= frontH;
      box('Çekmece önü', 'kapak', m.reveal, y + m.doorGap / 2, s.depth, fw, frontH - m.doorGap, m.frontThickness, 0, 0, 1.6);
    }
    add('Çekmece rayı (${mmText(railLength(s.depth))} mm, takım)', count.toDouble());
    add('Kulp', count.toDouble());
    notes.add('Çekmece kutusu ölçüsü seçilen raya göre değişir; kutular listeye eklenmedi.');
    return y;
  }
}

int _autoDoors(double width, double maxDoor) => math.max(1, (width / maxDoor).ceil());

FurnitureResult buildFurniture(FurnitureSpec s, {MaterialSettings m = const MaterialSettings()}) {
  final b = _Builder(m, s);
  final t = m.bodyThickness;
  switch (s.kind) {
    case FurnitureKind.baseCabinet:
      b.carcass(bottomY: 0, rails: true);
      var top = s.height;
      if (s.drawers > 0) {
        final doorsLeft = s.doors ?? 0;
        final frontH = doorsLeft == 0 ? s.height / s.drawers : 170.0;
        top = b.drawers(s.drawers, s.height, frontH);
        if (doorsLeft > 0) b.doors(doorsLeft, 0, top);
        b.shelves(s.shelves ?? 0, s.width - 2 * t, t, t, top);
      } else {
        final n = s.doors ?? _autoDoors(s.width, 600);
        b.doors(n, 0, top);
        b.shelves(s.shelves ?? 1, s.width - 2 * t, t, t, s.height - t);
      }
      b.add('Mutfak ayağı', s.width > 900 ? 6 : 4);
      b.add('Tezgâh (ayrı malzeme)', s.width / 1000, 'metre');
      b.notes.add('Tezgâh, ayak ve süpürgelik plakaya dahil değil; tezgâh derinliği genelde 600 mm alınır.');
    case FurnitureKind.wallCabinet:
      b.carcass(bottomY: 0);
      b.doors(s.doors ?? _autoDoors(s.width, 600), 0, s.height);
      b.shelves(s.shelves ?? 1, s.width - 2 * t, t, t, s.height - t);
      b.add('Dolap asma aparatı', 2);
    case FurnitureKind.bathroomCabinet:
      b.carcass(bottomY: 0);
      b.doors(s.doors ?? _autoDoors(s.width, 500), 0, s.height);
      b.shelves(s.shelves ?? 1, s.width - 2 * t, t, t, s.height - t);
      b.notes.add('Banyo için suya dayanıklı malzeme ve tüm kenarlarda bant önerilir; lavabo kesimi listede yok.');
      b.add('Dolap asma aparatı', 2);
    case FurnitureKind.tvUnit:
      b.carcass(bottomY: 0);
      final sections = s.width > 1200 ? 2 : 1;
      if (sections == 2) {
        b.part('Orta dikme', s.height - 2 * t, s.depth - m.backThickness, 1, 'govde', bandLong: 1);
        b.box('Orta dikme', 'govde', s.width / 2 - t / 2, t, 0, t, s.height - 2 * t, s.depth, 0, 0, 0.4);
        b.add('Konfirmat vidası', 4);
      }
      if (s.drawers > 0) {
        b.drawers(s.drawers, s.height, s.height);
      } else {
        b.doors(s.doors ?? _autoDoors(s.width, 600), 0, s.height);
      }
      b.add('Mobilya ayağı', s.width > 1500 ? 6 : 4);
    case FurnitureKind.wardrobe:
    case FurnitureKind.hallCabinet:
      final plinth = 100.0;
      b.carcass(bottomY: plinth);
      b.part('Baza', s.width - 2 * t, plinth, 1, 'govde', bandLong: 1);
      b.box('Baza', 'govde', t, 0, s.depth - 40 - t, s.width - 2 * t, plinth, t, 0, -1);
      final inner = s.width - 2 * t;
      final sections = s.kind == FurnitureKind.wardrobe ? math.max(1, (inner / 1000).ceil()) : (s.width > 700 ? 2 : 1);
      final secW = (inner - (sections - 1) * t) / sections;
      final innerH = s.height - plinth - 2 * t;
      if (sections > 1) {
        b.part('Ara dikme', innerH, s.depth - 20, sections - 1, 'govde', bandLong: 1);
        for (var i = 1; i < sections; i++) {
          b.box('Ara dikme', 'govde', t + i * secW + (i - 1) * t, plinth + t, 0, t, innerH, s.depth - 20, 0, 0, 0.4);
        }
        b.add('Konfirmat vidası', 4.0 * (sections - 1));
      }
      for (var i = 0; i < sections; i++) {
        final x0 = t + i * (secW + t);
        final perSection = s.shelves ?? (s.kind == FurnitureKind.wardrobe ? 1 : 2);
        if (s.kind == FurnitureKind.wardrobe) {
          // Üstte sabit raf, altında askı.
          b.shelves(perSection, secW, x0, s.height - t - 450, s.height - t);
          b.add('Askı borusu', secW / 1000, 'metre');
          b.add('Askı borusu taşıyıcısı', 2);
        } else {
          b.shelves(perSection, secW, x0, plinth + t, plinth + t + 500);
        }
      }
      if (s.kind == FurnitureKind.hallCabinet) b.add('Askı kancası', 4);
      b.doors(s.doors ?? _autoDoors(s.width, s.kind == FurnitureKind.wardrobe ? 500 : 450), plinth, s.height);
      b.notes.add('Baza 100 mm, kapaklar bazanın üstünden başlar.');
    case FurnitureKind.interiorDoor:
      const frame = 40.0;
      final w = s.width, h = s.height, wall = s.depth;
      final leafW = w - 2 * frame - 6;
      final leafH = h - frame - 3 - 10;
      b.part('Kasa dikmesi', h, wall, 2, 'ayri', thickness: frame);
      b.part('Kasa başlığı', w, wall, 1, 'ayri', thickness: frame);
      b.part('Kapı kanadı', leafH, leafW, 1, 'ayri', thickness: 40);
      b.part('Pervaz dikmesi (45°)', h + 70, 70, 4, 'ayri', thickness: 10);
      b.part('Pervaz başlığı (45°)', w + 140, 70, 2, 'ayri', thickness: 10);
      b.box('Kasa dikmesi', 'ayri', 0, 0, 0, frame, h, wall, -1);
      b.box('Kasa dikmesi', 'ayri', w - frame, 0, 0, frame, h, wall, 1);
      b.box('Kasa başlığı', 'ayri', frame, h - frame, 0, w - 2 * frame, frame, wall, 0, 1);
      b.box('Kapı kanadı', 'ayri', frame + 3, 10, wall / 2 - 20, leafW, leafH, 40, 0, 0, 1.6);
      b.add('Kapı menteşesi', 3);
      b.add('Kilit ve kol takımı', 1, 'takım');
      b.add('Kapı contası', (2 * h + w) / 1000, 'metre');
      b.notes.add('Kanat: duvar boşluğundan kasa (40 mm), yan boşluk 3 mm, üst 3 mm, alt 10 mm düşülerek hesaplandı.');
      b.notes.add('İç kapı parçaları plakadan kesilmiyor; optimizasyona girmez.');
  }
  final accessories = [for (final e in b.acc.entries) Accessory(e.key, e.value, b.units[e.key] ?? 'adet')];
  return FurnitureResult(s, b.parts, accessories, b.boxes, b.notes);
}

// ── Proje toplamları ───────────────────────────────────────────────────────

class ProjectTotals {
  final List<FurnitureResult> results;
  final Map<String, SheetLayout> layouts; // plaka türü → yerleşim
  final Map<String, double> bandMeters; // 'ince' | 'kalin' → metre
  final Map<String, Accessory> accessories;
  const ProjectTotals(this.results, this.layouts, this.bandMeters, this.accessories);

  List<FurniturePart> get allParts => [
        for (final r in results)
          for (final p in r.parts)
            FurniturePart(p.name, p.length, p.width, p.qty * r.spec.quantity, p.board, p.thickness,
                bandLong: p.bandLong, bandShort: p.bandShort, bandKind: p.bandKind),
      ];

  int get sheetCount => layouts.values.fold(0, (a, l) => a + l.sheetCount);
}

ProjectTotals projectTotals(List<FurnitureSpec> specs, MaterialSettings m) {
  final results = [for (final s in specs) buildFurniture(s, m: m)];
  final byBoard = <String, List<SheetPart>>{};
  final bands = <String, double>{};
  final acc = <String, Accessory>{};
  for (final r in results) {
    for (final p in r.parts) {
      final qty = p.qty * r.spec.quantity;
      if (p.bandKind.isNotEmpty) bands[p.bandKind] = (bands[p.bandKind] ?? 0) + p.bandMm * r.spec.quantity / 1000;
      if (p.board == 'ayri') continue;
      final grain = p.board == 'kapak' ? m.frontGrain : (p.board == 'govde' ? m.bodyGrain : false);
      for (var i = 0; i < qty; i++) {
        byBoard.putIfAbsent(p.board, () => []).add(SheetPart(p.name, p.length, p.width, canRotate: !grain));
      }
    }
    for (final a in r.accessories) {
      final prev = acc[a.name];
      acc[a.name] = Accessory(a.name, (prev?.qty ?? 0) + a.qty * r.spec.quantity, a.unit);
    }
  }
  final layouts = <String, SheetLayout>{
    for (final e in byBoard.entries)
      e.key: optimizeSheets(e.value, sheetLength: m.sheetLength, sheetWidth: m.sheetWidth, kerf: m.kerf, trim: m.trim),
  };
  return ProjectTotals(
      results, layouts, {for (final e in bands.entries) e.key: (e.value * 10).ceil() / 10}, acc);
}

// ── Maliyet (yalnızca kullanıcının girdiği fiyatlarla) ──────────────────────

class CostLine {
  final String label;
  final double qty;
  final String unit;
  final double? unitPrice;
  const CostLine(this.label, this.qty, this.unit, this.unitPrice);
  double? get total => unitPrice == null ? null : unitPrice! * qty;
}

class CostReport {
  final List<CostLine> lines;
  const CostReport(this.lines);
  double get known => lines.fold(0.0, (a, l) => a + (l.total ?? 0));
  List<CostLine> get missing => lines.where((l) => l.unitPrice == null).toList();
  bool get complete => missing.isEmpty;
}

/// Fiyat anahtarı: "plaka:govde", "bant:ince", "aksesuar:menteşe" (katlanmış), "iscilik".
String accessoryPriceKey(String name) {
  final base = trFold(name).replaceAll(RegExp(r'\s*\(.*\)'), '').trim();
  return 'aksesuar:$base';
}

CostReport costReport(ProjectTotals t, Map<String, double> prices) {
  final lines = <CostLine>[];
  for (final e in t.layouts.entries) {
    lines.add(CostLine('${boardNames[e.key]} plakası', e.value.sheetCount.toDouble(), 'plaka', prices['plaka:${e.key}']));
  }
  for (final e in t.bandMeters.entries) {
    lines.add(CostLine(e.key == 'kalin' ? 'Kapak bandı' : 'Gövde bandı', e.value, 'metre', prices['bant:${e.key}']));
  }
  for (final a in t.accessories.values) {
    lines.add(CostLine(a.name, a.qty, a.unit, prices[accessoryPriceKey(a.name)]));
  }
  final labor = prices['iscilik'];
  if (labor != null) {
    final units = t.results.fold<int>(0, (a, r) => a + r.spec.quantity);
    lines.add(CostLine('İşçilik', units.toDouble(), 'ünite', labor));
  }
  return CostReport(lines);
}

// ── Konuşmadan ölçü ve tür çıkarma ─────────────────────────────────────────

FurnitureKind? parseFurnitureKind(String folded) {
  if (RegExp(r'ust dolap|duvar dolab').hasMatch(folded)) return FurnitureKind.wallCabinet;
  if (RegExp(r'alt dolap|mutfak dolab|tezgah alti').hasMatch(folded)) return FurnitureKind.baseCabinet;
  if (RegExp(r'gardirop|elbise dolab').hasMatch(folded)) return FurnitureKind.wardrobe;
  if (RegExp(r'banyo dolab|lavabo dolab').hasMatch(folded)) return FurnitureKind.bathroomCabinet;
  if (RegExp(r'tv unite|televizyon unite|tv sehpa').hasMatch(folded)) return FurnitureKind.tvUnit;
  if (RegExp(r'vestiyer|portmanto|ayakkabilik').hasMatch(folded)) return FurnitureKind.hallCabinet;
  if (RegExp(r'ic kapi|oda kapisi|kapi kasa').hasMatch(folded)) return FurnitureKind.interiorDoor;
  return null;
}

/// Ölçüyü mm'ye çevirir. "mm" yazılmadıysa 300'den küçük sayılar cm kabul edilir.
double _toMm(String n, String? unit) {
  final v = double.parse(n.replaceAll(',', '.'));
  if (unit != null && unit.startsWith('mm')) return v;
  if (unit != null && unit.startsWith('cm')) return v * 10;
  if (unit != null && (unit == 'm' || unit.startsWith('metre'))) return v * 1000;
  return v < 300 ? v * 10 : v;
}

int? _countBefore(String f, String word) {
  final m = RegExp('(\\d+|bir|iki|uc|dort|bes|alti)\\s*$word').firstMatch(f);
  if (m == null) return null;
  const words = {'bir': 1, 'iki': 2, 'uc': 3, 'dort': 4, 'bes': 5, 'alti': 6};
  return int.tryParse(m.group(1)!) ?? words[m.group(1)];
}

/// "alt dolap 80x72x56 2 kapaklı", "gardırop genişlik 180 yükseklik 240 derinlik 60".
FurnitureSpec? parseFurnitureSpec(String text) {
  final f = trFold(text);
  final kind = parseFurnitureKind(f);
  if (kind == null) return null;
  final def = furnitureDefaults[kind]!;
  double? w, h, d;
  const num = r'(\d+(?:[.,]\d+)?)\s*(mm|cm|m|metre)?';
  final triple = RegExp('$num\\s*[x*]\\s*$num(?:\\s*[x*]\\s*$num)?').firstMatch(f);
  if (triple != null) {
    w = _toMm(triple.group(1)!, triple.group(2));
    h = _toMm(triple.group(3)!, triple.group(4));
    if (triple.group(5) != null) d = _toMm(triple.group(5)!, triple.group(6));
  }
  double? labeled(List<String> keys) {
    for (final k in keys) {
      final m = RegExp('$k\\w*\\s*(?:i|u)?\\s*:?\\s*$num').firstMatch(f) ?? RegExp('$num\\s*$k').firstMatch(f);
      if (m != null) return _toMm(m.group(1)!, m.group(2));
    }
    return null;
  }

  w = labeled(['genislik', 'en ']) ?? w;
  h = labeled(['yukseklik', 'boy ']) ?? h;
  d = labeled(['derinlik', 'duvar kalinligi']) ?? d;
  final doors = _countBefore(f, 'kapak');
  final shelves = _countBefore(f, 'raf');
  final drawers = _countBefore(f, 'cekmece') ?? 0;
  final qty = _countBefore(f, 'adet') ?? 1;
  return FurnitureSpec(kind, w ?? def.$1, h ?? def.$2, d ?? def.$3,
      doors: doors, shelves: shelves, drawers: drawers, quantity: qty);
}

/// Bir sonucun kısa sesli özeti (fiyat içermez).
String furnitureSummary(FurnitureResult r, ProjectTotals t) {
  final b = StringBuffer('${r.spec.title}: ${r.partCount} parça');
  final sheets = t.layouts.entries.map((e) => '${boardNames[e.key]!.toLowerCase()} ${e.value.sheetCount} plaka').join(', ');
  if (sheets.isNotEmpty) b.write(', $sheets');
  final band = t.bandMeters.values.fold(0.0, (a, v) => a + v);
  if (band > 0) b.write(', bant ${mmText(band)} metre');
  b.write('. Kesim listesi ve plaka yerleşimi ekranda.');
  return b.toString();
}

// ── Kayıtlı proje ──────────────────────────────────────────────────────────

class FurnitureProject {
  String name;
  String customer;
  final List<FurnitureSpec> items;
  MaterialSettings settings;
  final Map<String, double> prices;
  double? markup;
  double? vat;
  String? lastQuote;
  FurnitureProject({this.name = '', this.customer = '', List<FurnitureSpec>? items, this.settings = const MaterialSettings(),
      Map<String, double>? prices, this.markup, this.vat, this.lastQuote})
      : items = items ?? [],
        prices = prices ?? {};

  ProjectTotals totals() => projectTotals(items, settings);

  Map<String, dynamic> toJson() => {
        'n': name,
        'c': customer,
        'i': items.map((e) => e.toJson()).toList(),
        's': settings.toJson(),
        'p': prices,
        if (markup != null) 'm': markup,
        if (vat != null) 'v': vat,
        if (lastQuote != null) 'q': lastQuote,
      };

  static FurnitureProject fromJson(dynamic j) {
    if (j is! Map) return FurnitureProject();
    return FurnitureProject(
      name: j['n'] as String? ?? '',
      customer: j['c'] as String? ?? '',
      items: [for (final e in (j['i'] as List? ?? const [])) FurnitureSpec.fromJson(e)].whereType<FurnitureSpec>().toList(),
      settings: MaterialSettings.fromJson(j['s']),
      prices: {
        for (final e in ((j['p'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toDouble()
      },
      markup: (j['m'] as num?)?.toDouble(),
      vat: (j['v'] as num?)?.toDouble(),
      lastQuote: j['q'] as String?,
    );
  }
}

/// "plaka fiyatı 1850", "kapak bandı 20 lira", "menteşe 45 tl" → (anahtar, fiyat).
({String key, String label, double price})? parsePriceSetting(String text) {
  final f = trFold(text).replaceAll('fiyati', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final m = RegExp(r'^(?:jarvis )?(.+?)\s+(?:birim\s+)?(?:metresi\s+|tanesi\s+|adedi\s+|plakasi\s+)?(\d+(?:[.,]\d+)?)\s*(?:bin)?\s*(?:lira|tl)?$')
      .firstMatch(f);
  if (m == null) return null;
  var name = m.group(1)!.trim();
  var price = double.parse(m.group(2)!.replaceAll('.', '').replaceAll(',', '.'));
  if (RegExp(r'\d\s*bin').hasMatch(f)) price *= 1000;
  if (name.length < 3 || name.length > 40) return null;
  if (RegExp(r'kapak (plaka|mdf|lam)').hasMatch(name)) return (key: 'plaka:kapak', label: 'Kapak plakası', price: price);
  if (name.contains('arkalik')) return (key: 'plaka:arkalik', label: 'Arkalık plakası', price: price);
  if (RegExp(r'^(govde )?(plaka|sunta|mdf|yonga)').hasMatch(name) || name == 'govde') {
    return (key: 'plaka:govde', label: 'Gövde plakası', price: price);
  }
  if (RegExp(r'kapak bandi|kalin bant|2 mm bant|1 mm bant').hasMatch(name)) {
    return (key: 'bant:kalin', label: 'Kapak bandı', price: price);
  }
  if (RegExp(r'^(govde )?(bant|pvc)|ince bant').hasMatch(name)) return (key: 'bant:ince', label: 'Gövde bandı', price: price);
  if (name.startsWith('iscilik')) return (key: 'iscilik', label: 'İşçilik (ünite başı)', price: price);
  const known = [
    'mentese', 'kulp', 'cekmece rayi', 'mutfak ayagi', 'mobilya ayagi', 'raf pimi', 'konfirmat vidasi',
    'aski borusu tasiyicisi', 'aski borusu', 'dolap asma aparati', 'aski kancasi', 'kapi mentesesi', 'kilit ve kol takimi',
    'kapi contasi', 'tezgah',
  ];
  for (final k in known) {
    final kf = trFold(k);
    if (name.startsWith(kf.split(' ').first)) {
      final full = known.where((e) => name.startsWith(trFold(e))).firstOrNull ?? k;
      return (key: 'aksesuar:${trFold(full)}', label: full, price: price);
    }
  }
  return null;
}
