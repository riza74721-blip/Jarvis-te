import 'camera_center.dart';
import 'negotiation.dart';
import 'spatial_memory.dart';
import 'vision_session.dart';

/// Canlı kameranın yönlendiricinin gördüğü yüzü. Gerçeği LiveVisionService;
/// testlerde sahtesi kullanılır.
abstract class VisionPort {
  bool get isOpen;
  FurnitureMode get furniture;
  Future<String> open({bool front = false});
  Future<String> close();
  Future<String> switchFront();
  Future<String> switchBack();
  Future<String> switchWide();
  Future<String> switchMacro();
  Future<String> zoomBy(double factor);
  Future<String> setTorch(bool on);
  Future<String> focusCenter();
  String track();
  String startWatch(String? target);
  String stopWatch();
  Future<String> ask(String question);
  Future<String?> readTextLocal();
  String scanCodes();
}

/// Söylenen ve ekranda gösterilen ayrı olabilir (pazarlık hesabı kulaklık
/// yoksa yalnızca ekranda gösterilir, Madde 82).
class Stage3Reply {
  final String speak;
  final String display;
  final bool openScreen;
  final bool openCameras;
  const Stage3Reply(this.speak, {String? display, this.openScreen = false, this.openCameras = false}) : display = display ?? speak;
}

/// Aşama 3 komutları: canlı kamera, mobilyacı ölçüleri, eşyaların yeri,
/// pazarlık hesabı. Komut değilse null döner ve eski akış devam eder.
class Stage3Router {
  final VisionPort vision;
  final SpatialMemory places;
  final NegotiationState negotiation;
  final Future<bool> Function() headset;
  final CameraCenter? cameras;
  final Future<String> Function(CameraSource)? lookAtCamera;
  final DateTime Function() clock;

  Stage3Router(
      {required this.vision,
      required this.places,
      required this.negotiation,
      required this.headset,
      this.cameras,
      this.lookAtCamera,
      DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  Future<Stage3Reply?> handle(String text) async {
    // 1) Eşyaların yeri.
    final rem = parseRemember(text);
    if (rem != null) return _remember(rem);
    final forget = parseSpatialForget(text);
    if (forget != null) {
      final ok = await places.forget(forget.itemPhrase);
      return Stage3Reply(ok ? '${forget.itemPhrase} için kaydı sildim.' : '${forget.itemPhrase} için bir kaydım yoktu.');
    }
    final recall = parseRecall(text);
    if (recall != null) {
      final it = places.find(recall.itemPhrase);
      if (it != null) return Stage3Reply(SpatialMemory.answer(it, clock()));
      // Kayıt yoksa genel soruya bırak ("İstanbul nerede" gibi).
    }

    // 2) Pazarlık hesabı.
    final neg = negotiation.handle(text);
    if (neg != null) return _negotiationReply(neg);

    // 3) Kamera komutları.
    final cmd = parseVisionCommand(text);
    if (cmd != null) {
      final r = await _vision(cmd);
      if (r != null) return r;
    }

    // 4) Kamera merkezi: yalnızca kayıtlı bir kameranın adı geçerse.
    final cc = parseCameraCommand(text);
    if (cc != null && cameras != null) {
      if (cc.kind == CameraCmdKind.list) {
        return Stage3Reply(cameras!.items.isEmpty
            ? 'Henüz kamera eklemedin. Kamera merkezinde "Kamera ekle" ile kendi kameranın görüntü adresini girebilirsin.'
            : '${cameras!.items.length} kameran var.', openCameras: true);
      }
      final cam = cameras!.find(cc.name!);
      if (cam != null && lookAtCamera != null) return Stage3Reply(await lookAtCamera!(cam));
    }
    return null;
  }

  /// Kamera açıkken, başka hiçbir modülün almadığı görsel soru.
  Future<Stage3Reply?> visualFallback(String text) async {
    if (!vision.isOpen || !looksVisual(text)) return null;
    return Stage3Reply(await vision.ask(text));
  }

  Future<Stage3Reply> _remember(RememberRequest r) async {
    final now = clock();
    if (r.location != null) {
      await places.remember(r.itemPhrase, r.location!, now, source: 'söz');
      return Stage3Reply('Tamam, ${r.itemPhrase} ${r.location} olarak not ettim.');
    }
    if (!vision.isOpen) {
      return const Stage3Reply('Yeri göremiyorum, kamera kapalı. Yeri söyler misin, ya da "gözlerini aç" de, kamerayla bakayım.');
    }
    final where = (await vision.ask(
            'Kullanıcı "${r.itemPhrase}" nesnesini şu an kamerada gösterdiği yere koyduğunu söylüyor. '
            'Nesnenin ve yerin görüntüde nerede olduğunu kısa bir yer tarifiyle yaz (ör. "tezgâhın sol tarafı, mavi kutunun yanı"). '
            'Yalnızca yer tarifini yaz. Göremiyorsan sadece "göremiyorum" yaz.'))
        .trim();
    final f = where.toLowerCase();
    if (f.isEmpty || f.contains('göremiyorum') || f.contains('goremiyorum') || f.startsWith('görüntüyü yorumlayamadım')) {
      return const Stage3Reply('Görüntüde yeri net seçemedim. Nesneyi kameraya biraz daha yakın göster ya da yeri söyle.');
    }
    final place = where.replaceAll(RegExp(r'[.]+$'), '');
    await places.remember(r.itemPhrase, place, now, source: 'kamera');
    return Stage3Reply('Not ettim: ${r.itemPhrase}, $place.');
  }

  Future<Stage3Reply> _negotiationReply(NegotiationResult r) async {
    final private = switch (r.ask) {
      NegotiationAsk.minPrice || NegotiationAsk.priceCheck || NegotiationAsk.maxDiscount || NegotiationAsk.installment || NegotiationAsk.status => true,
      _ => false,
    };
    if (!private || await headset()) return Stage3Reply(r.text);
    return Stage3Reply('Hesap ekranda. Kulaklık takarsan sesli de söylerim.', display: r.text);
  }

  Future<Stage3Reply?> _vision(VisionCommand c) async {
    final open = vision.isOpen;
    switch (c.kind) {
      case VisionCommandKind.open:
        return Stage3Reply(await vision.open(), openScreen: true);
      case VisionCommandKind.openFront:
        return Stage3Reply(await vision.open(front: true), openScreen: true);
      case VisionCommandKind.close:
        return Stage3Reply(await vision.close());
      case VisionCommandKind.switchFront:
        return open ? Stage3Reply(await vision.switchFront()) : Stage3Reply(await vision.open(front: true), openScreen: true);
      case VisionCommandKind.switchBack:
        return open ? Stage3Reply(await vision.switchBack()) : Stage3Reply(await vision.open(), openScreen: true);
      case VisionCommandKind.switchWide:
        if (!open) await vision.open();
        return Stage3Reply(await vision.switchWide(), openScreen: !open);
      case VisionCommandKind.switchMacro:
        if (!open) return _needCamera;
        return Stage3Reply(await vision.switchMacro());
      case VisionCommandKind.zoomIn:
        return open ? Stage3Reply(await vision.zoomBy(1.5)) : _needCamera;
      case VisionCommandKind.zoomOut:
        return open ? Stage3Reply(await vision.zoomBy(1 / 1.5)) : _needCamera;
      case VisionCommandKind.torchOn:
      case VisionCommandKind.torchOff:
        // Kamera kapalıysa telefonun normal fener komutu çalışsın.
        if (!open) return null;
        return Stage3Reply(await vision.setTorch(c.kind == VisionCommandKind.torchOn));
      case VisionCommandKind.focus:
        return open ? Stage3Reply(await vision.focusCenter()) : _needCamera;
      case VisionCommandKind.track:
        return open ? Stage3Reply(vision.track()) : _needCamera;
      case VisionCommandKind.watch:
        return open ? Stage3Reply(vision.startWatch(c.target)) : _needCamera;
      case VisionCommandKind.stopWatch:
        return open ? Stage3Reply(vision.stopWatch()) : null;
      case VisionCommandKind.describe:
        // Kamera kapalıyken "ne görüyorsun" eskisi gibi ekran / tek fotoğraf.
        if (!open) return null;
        return Stage3Reply(await vision.ask('Neler görüyorsun? Önemli olanları kısaca anlat.'));
      case VisionCommandKind.readText:
        if (!open) return null;
        final local = await vision.readTextLocal();
        if (local != null) {
          final t = local.length > 300 ? '${local.substring(0, 300)}…' : local;
          return Stage3Reply('Şunu okuyorum: $t', display: 'Cihaz içinde okunan yazı:\n$local');
        }
        return Stage3Reply(await vision.ask('Görüntüdeki yazıyı aynen oku. Okunmuyorsa okunmadığını söyle.'));
      case VisionCommandKind.translateText:
        if (!open) return null;
        return Stage3Reply(await vision.ask('Görüntüdeki yazıyı önce olduğu gibi kısaca yaz, sonra Türkçeye çevir. Okunmuyorsa söyle.'));
      case VisionCommandKind.scanCode:
        if (!open) return null;
        return Stage3Reply(vision.scanCodes());
      case VisionCommandKind.furnitureOn:
        vision.furniture.active = true;
        return Stage3Reply(open
            ? 'Mobilyacı modu açık. Ölçüleri tahmin olarak söylerim; bildiğin bir ölçüyü söylersen (ör. "bu kapak 60 santim") ona göre hesaplarım.'
            : 'Mobilyacı modu açık. "Gözlerini aç" dersen kamerayla bakarım.');
      case VisionCommandKind.furnitureOff:
        vision.furniture.active = false;
        vision.furniture.clear();
        return const Stage3Reply('Mobilyacı modunu kapattım, ölçü notlarını sildim.');
      case VisionCommandKind.reference:
        if (!open && !vision.furniture.active) return null;
        vision.furniture.addReference(c.target ?? 'referans', c.valueMm ?? 0, clock());
        final cm = (c.valueMm ?? 0) / 10;
        return Stage3Reply('Not ettim: ${c.target} ${cm == cm.roundToDouble() ? cm.toStringAsFixed(0) : cm.toStringAsFixed(1)} cm. Bunu doğrulanmış ölçü sayacağım.');
    }
  }

  static const _needCamera = Stage3Reply('Önce gözlerimi açmam gerek. "Gözlerini aç" de.');
}

/// Kamera açıkken bir cümle görsel soru mu? Yalnızca görüntüye işaret eden
/// sözcükler varsa evet (başka komutları kameraya kaptırmamak için).
bool looksVisual(String text) {
  final s = ' ${text.toLowerCase().replaceAll('ı', 'i').replaceAll('ş', 's').replaceAll('ç', 'c').replaceAll('ğ', 'g').replaceAll('ö', 'o').replaceAll('ü', 'u').replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')} ';
  const cues = [
    ' bu ', ' bunu ', ' bunun ', ' buna ', ' su ', ' sunu ', ' sunun ', ' suna ', ' burada ', ' surada ', ' burasi ',
    ' elimde ', ' elimdeki ', ' onumde ', ' karsimda ', ' kamerada ', ' goruntude ', ' goruyor ', ' gorunuyor ',
    ' bak ', ' bakar misin ', ' hangisi ', ' renk', ' kac tane ', ' nasil takacagim ', ' nasil takarim ', ' dogru mu ', ' oldu mu ',
  ];
  return cues.any(s.contains);
}
