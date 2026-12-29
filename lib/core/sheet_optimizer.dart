/// Madde 102 — plaka optimizasyonu. MaxRects (en kısa kenar uyumu) ile
/// parçaları plakalara yerleştirir. Testere payı her parçanın sağına ve
/// üstüne eklenir; plaka kenarlarından kırpma payı düşülür. Damarlı
/// malzemede parça döndürülmez (boy, plakanın uzun kenarı yönünde kalır).

class SheetPart {
  final String label;

  /// Damar yönündeki ölçü (mm). Plakanın uzun kenarı boyunca yerleşir.
  final double length;
  final double width;
  final bool canRotate;
  const SheetPart(this.label, this.length, this.width, {this.canRotate = true});
}

class Placement {
  final String label;
  final int sheet;

  /// Plakanın kırpılmış köşesinden itibaren (mm). x uzun kenar boyunca.
  final double x;
  final double y;

  /// Plakadaki yerleşik ölçüler (döndürüldüyse length ↔ width).
  final double w;
  final double h;
  final bool rotated;
  const Placement(this.label, this.sheet, this.x, this.y, this.w, this.h, this.rotated);
}

class SheetLayout {
  final double sheetLength;
  final double sheetWidth;
  final double kerf;
  final double trim;
  final int sheetCount;
  final List<Placement> placements;
  final List<SheetPart> tooBig;
  final double partArea;
  const SheetLayout(this.sheetLength, this.sheetWidth, this.kerf, this.trim, this.sheetCount, this.placements,
      this.tooBig, this.partArea);

  List<Placement> onSheet(int i) => placements.where((p) => p.sheet == i).toList();

  /// Kullanılan plakaların parça ile dolu oranı (0..1). Gerçek hesap.
  double get utilization => sheetCount == 0 ? 0 : partArea / (sheetCount * sheetLength * sheetWidth);

  double sheetUtilization(int i) =>
      onSheet(i).fold<double>(0, (a, p) => a + p.w * p.h) / (sheetLength * sheetWidth);
}

class _Rect {
  double x, y, w, h;
  _Rect(this.x, this.y, this.w, this.h);
  bool contains(_Rect o) => o.x >= x - 1e-6 && o.y >= y - 1e-6 && o.x + o.w <= x + w + 1e-6 && o.y + o.h <= y + h + 1e-6;
}

class _Bin {
  final List<_Rect> free;
  _Bin(double w, double h) : free = [_Rect(0, 0, w, h)];

  /// En kısa kenar uyumu skoru; sığmazsa null.
  ({_Rect at, double score, double longScore})? fit(double w, double h) {
    ({_Rect at, double score, double longScore})? best;
    for (final r in free) {
      if (w <= r.w + 1e-6 && h <= r.h + 1e-6) {
        final ls = (r.w - w).abs() < (r.h - h).abs() ? (r.w - w).abs() : (r.h - h).abs();
        final ll = (r.w - w).abs() > (r.h - h).abs() ? (r.w - w).abs() : (r.h - h).abs();
        if (best == null || ls < best.score || (ls == best.score && ll < best.longScore)) {
          best = (at: _Rect(r.x, r.y, w, h), score: ls, longScore: ll);
        }
      }
    }
    return best;
  }

  void place(_Rect used) {
    final next = <_Rect>[];
    for (final r in free) {
      final overlaps = used.x < r.x + r.w && used.x + used.w > r.x && used.y < r.y + r.h && used.y + used.h > r.y;
      if (!overlaps) {
        next.add(r);
        continue;
      }
      if (used.x > r.x) next.add(_Rect(r.x, r.y, used.x - r.x, r.h));
      if (used.x + used.w < r.x + r.w) next.add(_Rect(used.x + used.w, r.y, r.x + r.w - used.x - used.w, r.h));
      if (used.y > r.y) next.add(_Rect(r.x, r.y, r.w, used.y - r.y));
      if (used.y + used.h < r.y + r.h) next.add(_Rect(r.x, used.y + used.h, r.w, r.y + r.h - used.y - used.h));
    }
    // İçerilen boş alanları at.
    final pruned = <_Rect>[];
    for (var i = 0; i < next.length; i++) {
      var inside = false;
      for (var j = 0; j < next.length; j++) {
        if (i != j && next[j].contains(next[i]) && !(next[i].contains(next[j]) && j > i)) {
          inside = true;
          break;
        }
      }
      if (!inside && next[i].w > 1e-6 && next[i].h > 1e-6) pruned.add(next[i]);
    }
    free
      ..clear()
      ..addAll(pruned);
  }
}

SheetLayout optimizeSheets(
  List<SheetPart> parts, {
  double sheetLength = 2800,
  double sheetWidth = 2100,
  double kerf = 4,
  double trim = 10,
}) {
  // Testere payı: her parça kerf kadar büyütülür, kullanılabilir alan da kerf kadar.
  final usableW = sheetLength - 2 * trim + kerf;
  final usableH = sheetWidth - 2 * trim + kerf;
  final sorted = [...parts]..sort((a, b) {
      final ma = a.length > a.width ? a.length : a.width;
      final mb = b.length > b.width ? b.length : b.width;
      final c = mb.compareTo(ma);
      return c != 0 ? c : (b.length * b.width).compareTo(a.length * a.width);
    });
  final bins = <_Bin>[];
  final placements = <Placement>[];
  final tooBig = <SheetPart>[];
  var area = 0.0;

  for (final p in sorted) {
    final w = p.length + kerf, h = p.width + kerf;
    final fitsStraight = w <= usableW + 1e-6 && h <= usableH + 1e-6;
    final fitsRotated = p.canRotate && h <= usableW + 1e-6 && w <= usableH + 1e-6;
    if (!fitsStraight && !fitsRotated) {
      tooBig.add(p);
      continue;
    }
    var placed = false;
    for (var i = 0; i < bins.length && !placed; i++) {
      final a = fitsStraight ? bins[i].fit(w, h) : null;
      final b = fitsRotated ? bins[i].fit(h, w) : null;
      final useB = b != null && (a == null || b.score < a.score);
      final pick = useB ? b : a;
      if (pick != null) {
        bins[i].place(pick.at);
        placements.add(Placement(p.label, i, pick.at.x, pick.at.y, pick.at.w - kerf, pick.at.h - kerf, useB));
        placed = true;
      }
    }
    if (!placed) {
      final bin = _Bin(usableW, usableH);
      bins.add(bin);
      final rotate = !fitsStraight;
      final r = _Rect(0, 0, rotate ? h : w, rotate ? w : h);
      bin.place(r);
      placements.add(Placement(p.label, bins.length - 1, 0, 0, r.w - kerf, r.h - kerf, rotate));
    }
    area += p.length * p.width;
  }
  return SheetLayout(sheetLength, sheetWidth, kerf, trim, bins.length, placements, tooBig, area);
}
