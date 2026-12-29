import 'dart:typed_data';

import '../comm/turkish_text.dart';

/// JARVIS VISION canlı kamera oturumu (Madde 38–48). Saf Dart, test edilebilir:
/// sesli komutları çözer, kareler arası değişikliği ölçer, kısa görsel hafızayı
/// tutar ve ücretli görsel yapay zekâ çağrılarını sınırlar.
///
/// Kurallar:
/// - Her kare yapay zekâya gönderilmez. Yerel değişiklik algılama ve cihaz
///   içi tanıma önce çalışır; buluta yalnızca kullanıcı sorduğunda ya da
///   kullanıcının istediği takip sırasında, aralıklarla ve günlük sınırla gidilir.
/// - Görüntüde olmayan bir şey varmış gibi anlatılmaz, kesin ölçü uydurulmaz.

enum VisionCommandKind {
  open,
  openFront,
  close,
  switchFront,
  switchBack,
  switchWide,
  switchMacro,
  zoomIn,
  zoomOut,
  torchOn,
  torchOff,
  focus,
  describe,
  track,
  watch,
  stopWatch,
  readText,
  scanCode,
  translateText,
  furnitureOn,
  furnitureOff,
  reference,
}

class VisionCommand {
  final VisionCommandKind kind;

  /// İzlenecek şey ("kapıda hareket"), referans ölçünün adı ("kapak").
  final String? target;

  /// Referans ölçü, milimetre.
  final double? valueMm;
  const VisionCommand(this.kind, {this.target, this.valueMm});

  /// Oturum kapalıyken de geçerli olan komutlar.
  bool get opensSession => kind == VisionCommandKind.open || kind == VisionCommandKind.openFront;

  @override
  String toString() => 'VisionCommand($kind, $target, $valueMm)';
}

String _norm(String input) {
  var s = trFold(input).replaceAll(RegExp(r"[’'`´]"), '').replaceAll(RegExp(r'[!?…;:"]'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceFirst(RegExp(r'^(hey |hey )?(jarvis|cervis|carvis)[ ,.]*'), '');
  s = s.replaceFirst(RegExp(r'[ ,.]*(jarvis|cervis)$'), '');
  return s.replaceAll(RegExp(r'[,.]+$'), '').trim();
}

bool _has(String s, List<String> parts) => parts.any(s.contains);

/// Sesli kamera komutunu çözer. Komut değilse null döner (soru olarak işlenir).
VisionCommand? parseVisionCommand(String input) {
  final s = _norm(input);
  if (s.isEmpty) return null;
  final words = s.split(' ').length;

  // Ölçü referansı: "bu kapak 60 santim", "kapağın genişliği 45 cm", "referans 600 mm".
  final ref = parseReferenceMeasure(input);
  if (ref != null) return ref;

  if (_has(s, ['gozlerini kapat', 'canli kamerayi kapat', 'kamera oturumunu kapat', 'kamerayi kapat jarvis'])) {
    return const VisionCommand(VisionCommandKind.close);
  }
  if (_has(s, ['beni gorebiliyor musun', 'beni goruyor musun', 'beni gorebilir misin'])) {
    return const VisionCommand(VisionCommandKind.openFront);
  }
  if (_has(s, ['gozlerini ac', 'etrafa bak', 'etrafina bak', 'canli kamera', 'kamera oturumu', 'canli goruntu', 'gozunu ac'])) {
    return const VisionCommand(VisionCommandKind.open);
  }
  if (_has(s, ['on kameraya gec', 'on kamerayi ac', 'on kamera'])) return const VisionCommand(VisionCommandKind.switchFront);
  if (_has(s, ['arka kameraya gec', 'arka kamerayi ac', 'arka kamera'])) return const VisionCommand(VisionCommandKind.switchBack);
  if (_has(s, ['genis aci', 'genis acili'])) return const VisionCommand(VisionCommandKind.switchWide);
  if (_has(s, ['makro'])) return const VisionCommand(VisionCommandKind.switchMacro);
  if (_has(s, ['mobilyaci modu', 'usta modu', 'mobilya modu'])) {
    return _has(s, ['kapat', 'bitir', 'cik'])
        ? const VisionCommand(VisionCommandKind.furnitureOff)
        : const VisionCommand(VisionCommandKind.furnitureOn);
  }
  if (_has(s, ['feneri ac', 'flasi ac', 'el fenerini ac', 'feneri yak'])) return const VisionCommand(VisionCommandKind.torchOn);
  if (_has(s, ['feneri kapat', 'flasi kapat', 'feneri sondur'])) return const VisionCommand(VisionCommandKind.torchOff);
  if (words <= 4 && _has(s, ['yakinlastir', 'yaklastir', 'zoom yap'])) return const VisionCommand(VisionCommandKind.zoomIn);
  if (words <= 4 && _has(s, ['uzaklastir', 'zoomu azalt'])) return const VisionCommand(VisionCommandKind.zoomOut);
  if (words <= 4 && _has(s, ['odaklan'])) return const VisionCommand(VisionCommandKind.focus);
  if (_has(s, ['takibi birak', 'izlemeyi birak', 'takibi durdur', 'izlemeyi durdur', 'takip etmeyi birak'])) {
    return const VisionCommand(VisionCommandKind.stopWatch);
  }
  final watch = RegExp(r'^(.*?)\s*(bir sey degisirse|degisiklik olursa|hareket olursa|yeri degisirse|degisirse|gelirse|girerse)\s*(soyle|bildir|haber ver|uyar)').firstMatch(s);
  if (watch != null) {
    final what = '${watch.group(1) ?? ''} ${watch.group(2)}'.trim();
    return VisionCommand(VisionCommandKind.watch, target: what);
  }
  if (words <= 5 && _has(s, ['takip et'])) {
    final t = s.replaceAll('takip et', '').replaceAll(RegExp(r'\b(bunu|sunu|su|bu)\b'), '').trim();
    return VisionCommand(VisionCommandKind.track, target: t.isEmpty ? null : t);
  }
  if (_has(s, ['barkodu oku', 'barkod oku', 'qr kodu oku', 'qr oku', 'karekodu oku', 'qr kod'])) {
    return const VisionCommand(VisionCommandKind.scanCode);
  }
  if (_has(s, ['bunu cevir', 'yaziyi cevir', 'yazilani cevir', 'turkceye cevir'])) {
    return const VisionCommand(VisionCommandKind.translateText);
  }
  if (_has(s, ['ne yaziyor', 'yaziyi oku', 'belgeyi oku', 'yazani oku', 'ne yazdigini oku'])) {
    return const VisionCommand(VisionCommandKind.readText);
  }
  if (_has(s, ['neler goruyorsun', 'ne goruyorsun', 'etrafta ne var', 'ne var karsinda', 'neye bakiyorsun'])) {
    return const VisionCommand(VisionCommandKind.describe);
  }
  return null;
}

final _unitRe = RegExp(r'(\d+(?:[.,]\d+)?)\s*(milimetre|mm|santimetre|santim|cm|metre|mt|m)(?![a-z])');

/// "bu kapak 60 santim" → reference(kapak, 600 mm). Kullanıcının verdiği ölçü
/// doğrulanmış kabul edilir; görüntüden çıkarılan ölçüler tahminidir.
VisionCommand? parseReferenceMeasure(String input) {
  final s = _norm(input);
  final m = _unitRe.firstMatch(s);
  if (m == null) return null;
  // Soru değil, bildirim olmalı: "kaç santim", "ne kadar" gibi sorular referans değildir.
  if (_has(s, ['kac ', 'ne kadar', 'olcer misin', 'olc ', 'olcusu ne', ' mi ', ' mu ']) || RegExp(r' (mi|mu)$').hasMatch(s)) return null;
  final num = double.tryParse(m.group(1)!.replaceAll(',', '.'));
  if (num == null || num <= 0) return null;
  final unit = m.group(2)!;
  final mm = switch (unit) {
    'milimetre' || 'mm' => num,
    'santimetre' || 'santim' || 'cm' => num * 10,
    _ => num * 1000,
  };
  var label = s.substring(0, m.start).trim();
  label = label
      .replaceAll(RegExp(r'\b(referans|olcu|bu|su|simdiki|tam olarak|yaklasik|genisligi|yuksekligi|boyu|eni|derinligi|uzunlugu)\b'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (label.isEmpty) label = 'referans';
  // "kapagin" → "kapak" gibi iyelik eklerini kaba olarak kırp.
  label = label.replaceFirst(RegExp(r'(nin|nın|nun|nün|in|un|ın|ün)$'), '');
  if (label.endsWith('g')) label = '${label.substring(0, label.length - 1)}k';
  return VisionCommand(VisionCommandKind.reference, target: label, valueMm: mm);
}

/// Ölçü notu: kullanıcının söylediği (doğrulanmış) ya da tahmini.
class MeasureNote {
  final String label;
  final double mm;
  final bool verified;
  final DateTime at;
  const MeasureNote(this.label, this.mm, {required this.verified, required this.at});

  String get text {
    final v = mm >= 1000 ? '${_fmt(mm / 1000)} m' : (mm % 10 == 0 ? '${_fmt(mm / 10)} cm' : '${_fmt(mm)} mm');
    return '$label: $v (${verified ? 'senin verdiğin ölçü' : 'tahmini'})';
  }
}

String _fmt(double v) {
  final s = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
  return s.replaceAll('.', ',');
}

/// Mobilya ustası modu (Madde 42).
class FurnitureMode {
  bool active = false;
  final List<MeasureNote> references = [];

  void addReference(String label, double mm, DateTime now) {
    references.removeWhere((r) => r.label == label);
    references.add(MeasureNote(label, mm, verified: true, at: now));
    if (references.length > 12) references.removeAt(0);
  }

  void clear() {
    references.clear();
  }

  String promptRules() {
    final b = StringBuffer()
      ..writeln('MOBİLYA USTASI MODU: Kullanıcı mobilyacı. Gerektiğinde şunlara bak: dolap montajı, kapak hizası, '
          'menteşe, ray montajı, malzeme (MDF, suntalam), kenar bandı, kesim listesi, aksesuar, görünen montaj hataları, teknik çizim.')
      ..writeln('ÖLÇÜ KURALI: Görüntüden kesin ölçü verme. Ölçü gerekiyorsa "tahmini" diye belirt ya da kullanıcıdan '
          'bir referans ölçü iste (ör. kapağın genişliği). Tahmini ölçü ile doğrulanmış ölçüyü ayrı söyle.');
    if (references.isNotEmpty) {
      b.writeln('DOĞRULANMIŞ ÖLÇÜLER (kullanıcı söyledi): ${references.map((r) => r.text).join('; ')}.');
    }
    return b.toString().trim();
  }
}

/// Cihaz içi tanımanın bulduğu şeyler (gerçek değerler, uydurma yok).
class LocalFindings {
  final List<DetectedThing> objects;
  final List<String> codes;
  final String text;
  const LocalFindings({this.objects = const [], this.codes = const [], this.text = ''});

  bool get isEmpty => objects.isEmpty && codes.isEmpty && text.trim().isEmpty;

  String promptLine() {
    final parts = <String>[];
    final labeled = objects.where((o) => o.label != null).toList();
    if (labeled.isNotEmpty) {
      parts.add('cihaz içi nesne tespiti: ${labeled.map((o) => '${o.label} (%${(o.confidence! * 100).round()})').join(', ')}');
    }
    if (codes.isNotEmpty) parts.add('okunan kodlar: ${codes.join(' | ')}');
    final t = text.trim();
    if (t.isNotEmpty) parts.add('cihaz içi yazı okuma: "${t.length > 400 ? '${t.substring(0, 400)}…' : t}"');
    return parts.isEmpty ? '' : 'YEREL BULGULAR (${parts.join('; ')}).';
  }
}

/// ML Kit'in temel modelinden gelen bir nesne. Etiket ve güven yalnızca
/// model verdiyse vardır; yoksa ekranda yalnızca çerçeve gösterilir.
class DetectedThing {
  final int? trackingId;
  final String? label;
  final double? confidence;

  /// Görüntü koordinatlarında kutu (0..1 oranları).
  final double left, top, right, bottom;
  const DetectedThing({this.trackingId, this.label, this.confidence, required this.left, required this.top, required this.right, required this.bottom});

  double get cx => (left + right) / 2;
  double get cy => (top + bottom) / 2;
}

/// ML Kit temel nesne modelinin İngilizce kategorileri.
const mlKitCategoriesTr = {
  'Fashion good': 'giyim/aksesuar',
  'Food': 'yiyecek',
  'Home good': 'ev eşyası',
  'Place': 'mekân',
  'Plant': 'bitki',
};

/// Merkeze en yakın nesne (takip için "bunu").
DetectedThing? centralThing(List<DetectedThing> things) {
  DetectedThing? best;
  var bestD = double.infinity;
  for (final t in things) {
    final d = (t.cx - 0.5) * (t.cx - 0.5) + (t.cy - 0.5) * (t.cy - 0.5);
    if (d < bestD) {
      bestD = d;
      best = t;
    }
  }
  return best;
}

/// Kısa süreli görsel hafıza: son gözlemler, soru-cevap sürekliliği için
/// (Madde 40–41). Görüntülerin kendisi saklanmaz, yalnızca metin.
class VisualObservation {
  final DateTime at;
  final String question;
  final String answer;
  const VisualObservation(this.at, this.question, this.answer);
}

class FrameMemory {
  final int max;
  final Duration life;
  final List<VisualObservation> _items = [];
  FrameMemory({this.max = 6, this.life = const Duration(minutes: 10)});

  void add(VisualObservation o) {
    _items.add(o);
    while (_items.length > max) {
      _items.removeAt(0);
    }
  }

  List<VisualObservation> recent(DateTime now) => _items.where((o) => now.difference(o.at) <= life).toList();

  VisualObservation? last(DateTime now) {
    final r = recent(now);
    return r.isEmpty ? null : r.last;
  }

  void clear() => _items.clear();

  String contextPrompt(DateTime now) {
    final r = recent(now);
    if (r.isEmpty) return '';
    final b = StringBuffer('ÖNCEKİ GÖRSEL KONUŞMA (en eski önce; nesnenin adını kullanıcı tekrar söylemeyebilir):\n');
    for (final o in r) {
      final ago = now.difference(o.at).inSeconds;
      b.writeln('- ${ago}s önce kullanıcı: "${o.question}" → sen: "${o.answer}"');
    }
    return b.toString().trim();
  }
}

/// Görsel soru için yapay zekâ istemi.
String buildVisionPrompt({
  required String question,
  required DateTime now,
  FrameMemory? memory,
  FurnitureMode? furniture,
  LocalFindings? findings,
  String? watchContext,
}) {
  final b = StringBuffer()
    ..writeln('Sen JARVIS\'sin; kullanıcının telefon kamerasından gelen canlı görüntüye bakıyorsun.')
    ..writeln('Kullanıcının sorusu: "$question"');
  final ctx = memory?.contextPrompt(now) ?? '';
  if (ctx.isNotEmpty) b.writeln(ctx);
  final f = findings?.promptLine() ?? '';
  if (f.isNotEmpty) b.writeln(f);
  if (watchContext != null && watchContext.isNotEmpty) b.writeln(watchContext);
  if (furniture != null && furniture.active) b.writeln(furniture.promptRules());
  b
    ..writeln('KURALLAR: Yalnızca bu karede gerçekten görüneni anlat. Görüntüde olmayan bir şeyi varmış gibi söyleme. '
        'Emin değilsen "net göremiyorum" de ve ne yapılırsa daha iyi görüneceğini söyle (yaklaştır, ışık, açı). '
        'Kişilerin kim olduğunu tahmin etme. Kısa ve doğal Türkçe konuş, çoğunlukla 1–3 cümle. '
        'Görüntüdeki yazıyı yazıldığı gibi aktar.');
  return b.toString().trim();
}

/// Kareler arası değişiklik ölçümü (Madde 40, 43, 47). Parlaklık ızgarası
/// üzerinde çalışır; görüntü saklanmaz.
class MotionResult {
  final double changedRatio;
  final bool moving;
  final bool alert;
  const MotionResult(this.changedRatio, {this.moving = false, this.alert = false});
}

class MotionDetector {
  final int cellThreshold;
  final double triggerRatio;
  final int confirmFrames;
  final Duration cooldown;
  List<int>? _prev;
  int _streak = 0;
  DateTime? _lastAlert;

  MotionDetector({this.cellThreshold = 18, this.triggerRatio = 0.04, this.confirmFrames = 2, this.cooldown = const Duration(seconds: 20)});

  void reset() {
    _prev = null;
    _streak = 0;
  }

  /// Y düzleminden (NV21/YUV'nin ilk düzlemi) [cols]x[rows] ortalama parlaklık ızgarası.
  static List<int> gridFromLuma(Uint8List y, int width, int height, int rowStride, {int cols = 32, int rows = 24}) {
    final grid = List<int>.filled(cols * rows, 0);
    final cw = width / cols, ch = height / rows;
    for (var gy = 0; gy < rows; gy++) {
      for (var gx = 0; gx < cols; gx++) {
        var sum = 0, n = 0;
        final x0 = (gx * cw).floor(), x1 = ((gx + 1) * cw).floor();
        final y0 = (gy * ch).floor(), y1 = ((gy + 1) * ch).floor();
        final stepX = ((x1 - x0) / 4).ceil().clamp(1, 1 << 20);
        final stepY = ((y1 - y0) / 4).ceil().clamp(1, 1 << 20);
        for (var yy = y0; yy < y1; yy += stepY) {
          final row = yy * rowStride;
          for (var xx = x0; xx < x1; xx += stepX) {
            final i = row + xx;
            if (i < y.length) {
              sum += y[i];
              n++;
            }
          }
        }
        grid[gy * cols + gx] = n == 0 ? 0 : sum ~/ n;
      }
    }
    return grid;
  }

  MotionResult feed(List<int> grid, DateTime now) {
    final prev = _prev;
    _prev = grid;
    if (prev == null || prev.length != grid.length) return const MotionResult(0);
    var changed = 0;
    for (var i = 0; i < grid.length; i++) {
      if ((grid[i] - prev[i]).abs() > cellThreshold) changed++;
    }
    final ratio = changed / grid.length;
    final moving = ratio >= triggerRatio;
    _streak = moving ? _streak + 1 : 0;
    var alert = false;
    if (_streak >= confirmFrames && (_lastAlert == null || now.difference(_lastAlert!) >= cooldown)) {
      alert = true;
      _lastAlert = now;
      _streak = 0;
    }
    return MotionResult(ratio, moving: moving, alert: alert);
  }
}

/// Görsel yapay zekâ çağrı bütçesi (Madde 47).
class VisionBudget {
  final Duration autoMinInterval;
  final int dailyCap;
  DateTime? _lastAuto;
  int _count = 0;
  String _day = '';

  VisionBudget({this.autoMinInterval = const Duration(seconds: 45), this.dailyCap = 80});

  int get usedToday => _count;

  void _roll(DateTime now) {
    final d = '${now.year}-${now.month}-${now.day}';
    if (d != _day) {
      _day = d;
      _count = 0;
    }
  }

  /// Kullanıcı sordu: günlük sınır dışında her zaman izinli.
  bool allowUser(DateTime now) {
    _roll(now);
    return _count < dailyCap;
  }

  /// Takip sırasında kendiliğinden: aralık, günlük sınırın yarısı ve yeterli değişiklik gerekir.
  bool allowAuto(DateTime now, {required double changedRatio, double minChange = 0.04}) {
    _roll(now);
    if (_count >= dailyCap ~/ 2) return false;
    if (changedRatio < minChange) return false;
    if (_lastAuto != null && now.difference(_lastAuto!) < autoMinInterval) return false;
    return true;
  }

  void record(DateTime now, {bool auto = false}) {
    _roll(now);
    _count++;
    if (auto) _lastAuto = now;
  }
}

/// Isınmaya göre kare analizi aralığı (Madde 47). null = analizi duraklat.
Duration? frameIntervalForTemperature(double? celsius) {
  if (celsius == null || celsius <= 0) return const Duration(milliseconds: 500);
  if (celsius < 40) return const Duration(milliseconds: 400);
  if (celsius < 43) return const Duration(milliseconds: 900);
  if (celsius < 46) return const Duration(milliseconds: 2000);
  return null;
}
