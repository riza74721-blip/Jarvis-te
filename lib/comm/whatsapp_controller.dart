import 'dart:async';

import '../models/screen_node.dart';
import 'contact_resolver.dart';
import 'turkish_text.dart';

/// WhatsApp denetleyicisinin cihazla konuştuğu arayüz. Gerçek cihazda
/// [AndroidDevicePort], testlerde sahte uygulama kullanılır.
abstract class WaDevicePort {
  /// Sohbeti bildirime bağlı kalmadan doğrudan açar (api.whatsapp.com/send).
  Future<bool> openChat(String phoneDigits, {String? prefill, required String package});
  Future<List<ScreenNode>> dumpScreen();
  Future<bool> clickAt(int x, int y);
  Future<bool> typeText(String text);
  Future<bool> isAccessibilityOn();
  Future<List<String>> installedWhatsAppPackages();
  Future<void> wait(Duration d);
}

enum WaOutcome {
  /// Mesaj gönderildi ve ekranda giden balon olarak doğrulandı.
  sentVerified,
  /// Gönder'e basıldı ama ekranda doğrulanamadı: "gönderildi" denmez.
  sentUnverified,
  /// Sohbet açıldı, mesaj yazıldı, onay bekleniyor.
  draftReady,
  chatOpened,
  wrongChat,
  notInstalled,
  accessibilityOff,
  failed,
  duplicateBlocked,
  /// Kullanıcı kutudaki metni değiştirmiş; ayrıntıda yeni metin var.
  textChanged,
}

class WaResult {
  final WaOutcome outcome;
  final String detail;
  const WaResult(this.outcome, [this.detail = '']);
  bool get ok => outcome == WaOutcome.sentVerified || outcome == WaOutcome.draftReady || outcome == WaOutcome.chatOpened;
}

/// Aynı mesajın aynı kişiye kısa sürede iki kez gitmesini önler.
class SendLedger {
  final Duration window;
  final DateTime Function() now;
  final Map<String, DateTime> _sent = {};
  SendLedger({this.window = const Duration(minutes: 3), DateTime Function()? now})
      : now = now ?? DateTime.now;

  String _key(String phone, String body) => '$phone|${trFold(body).replaceAll(RegExp(r'\s+'), ' ').trim()}';

  bool wasRecentlySent(String phone, String body) {
    final t = _sent[_key(phone, body)];
    return t != null && now().difference(t) < window;
  }

  void record(String phone, String body) {
    _sent[_key(phone, body)] = now();
    _sent.removeWhere((_, t) => now().difference(t) > window * 4);
  }
}

/// Bir sohbet ekranında okunan mesaj.
class ChatLine {
  final String text;
  final bool fromMe;
  const ChatLine(this.text, this.fromMe);
  @override
  String toString() => '${fromMe ? "Ben" : "O"}: $text';
}

/// WhatsApp'ta sohbet açma, alıcı doğrulama, onaylı gönderme ve son
/// mesajları okuma. Bildirimlere bağlı değildir: sohbeti numarayla açar ve
/// erişilebilirlik ağacından ekranı okur.
class WhatsAppController {
  final WaDevicePort device;
  final SendLedger ledger;
  WhatsAppController(this.device, {SendLedger? ledger}) : ledger = ledger ?? SendLedger();

  static const packages = ['com.whatsapp', 'com.whatsapp.w4b'];

  String? _openPackage;
  PhoneContact? _openContact;
  String? _pendingBody;

  PhoneContact? get openContact => _openContact;
  String? get pendingBody => _pendingBody;

  /// Sohbeti açar ve başlıktaki adın/numaranın [contact] olduğunu doğrular.
  Future<WaResult> openChat(PhoneContact contact, {String? prefill}) async {
    if (!await device.isAccessibilityOn()) return const WaResult(WaOutcome.accessibilityOff);
    final installed = await device.installedWhatsAppPackages();
    final pkg = packages.firstWhere(installed.contains, orElse: () => '');
    if (pkg.isEmpty) return const WaResult(WaOutcome.notInstalled);
    final phone = normalizePhone(contact.phones.first);
    final opened = await device.openChat(phone, prefill: prefill, package: pkg);
    if (!opened) return const WaResult(WaOutcome.failed, 'WhatsApp açılamadı');
    _openPackage = pkg;
    _pendingBody = null;
    _openContact = null;
    for (var i = 0; i < 8; i++) {
      await device.wait(const Duration(milliseconds: 600));
      final nodes = await device.dumpScreen();
      final v = verifyHeader(nodes, contact, pkg);
      if (v == true) {
        _openContact = contact;
        return const WaResult(WaOutcome.chatOpened);
      }
      if (v == false) {
        final header = _headerText(nodes, pkg);
        return WaResult(WaOutcome.wrongChat, header ?? '');
      }
    }
    return const WaResult(WaOutcome.failed, 'Sohbet ekranı doğrulanamadı');
  }

  /// true = doğru kişi, false = başka bir sohbet, null = henüz belli değil.
  static bool? verifyHeader(List<ScreenNode> nodes, PhoneContact contact, String pkg) {
    final header = _headerText(nodes, pkg);
    if (header == null) return null;
    final h = trFold(header);
    if (h == trFold(contact.displayName)) return true;
    final digits = header.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 7) {
      return contact.phones.any((p) => normalizePhone(p).endsWith(digits) || digits.endsWith(normalizePhone(p)));
    }
    // WhatsApp kişi adını kısaltabilir ("Elif Yılmaz" → "Elif Yılmaz…")
    final cut = h.replaceAll('…', '').replaceAll('...', '').trim();
    if (cut.length >= 4 && trFold(contact.displayName).startsWith(cut)) return true;
    return false;
  }

  static String? _headerText(List<ScreenNode> nodes, String pkg) {
    for (final n in nodes) {
      if (n.viewId == '$pkg:id/conversation_contact_name' && n.text.isNotEmpty) return n.text;
    }
    return null;
  }

  static ScreenNode? _entry(List<ScreenNode> nodes, String pkg) {
    for (final n in nodes) {
      if (n.viewId == '$pkg:id/entry') return n;
    }
    for (final n in nodes) {
      if (n.isEditable && (n.packageName.isEmpty || n.packageName == pkg)) return n;
    }
    return null;
  }

  static ScreenNode? _sendButton(List<ScreenNode> nodes, String pkg) {
    for (final n in nodes) {
      if (n.viewId == '$pkg:id/send') return n;
    }
    for (final n in nodes) {
      final d = trFold(n.contentDescription);
      if (n.isClickable && (d == 'gonder' || d == 'send')) return n;
    }
    return null;
  }

  /// Mesajı yazar ama GÖNDERMEZ. Gönderim yalnızca [confirmSend] ile olur.
  Future<WaResult> prepare(PhoneContact contact, String body) async {
    if (body.trim().isEmpty) return const WaResult(WaOutcome.failed, 'Boş mesaj');
    final r = await openChat(contact, prefill: body);
    if (r.outcome != WaOutcome.chatOpened) return r;
    final pkg = _openPackage!;
    var nodes = await device.dumpScreen();
    var entry = _entry(nodes, pkg);
    if (entry == null) return const WaResult(WaOutcome.failed, 'Mesaj kutusu bulunamadı');
    if (trFold(entry.text).trim() != trFold(body).trim()) {
      await device.typeText(body);
      await device.wait(const Duration(milliseconds: 300));
      nodes = await device.dumpScreen();
      entry = _entry(nodes, pkg);
      if (entry == null || trFold(entry.text).trim() != trFold(body).trim()) {
        return const WaResult(WaOutcome.failed, 'Mesaj kutuya yazılamadı');
      }
    }
    _pendingBody = body;
    return const WaResult(WaOutcome.draftReady);
  }

  /// Kullanıcı açıkça "gönder" dedikten sonra çağrılır. Gönderimden önce
  /// alıcıyı ve metni yeniden doğrular, sonra giden balonu kontrol eder.
  Future<WaResult> confirmSend({bool allowDuplicate = false}) async {
    final contact = _openContact;
    final body = _pendingBody;
    final pkg = _openPackage;
    if (contact == null || body == null || pkg == null) {
      return const WaResult(WaOutcome.failed, 'Bekleyen mesaj yok');
    }
    final phone = normalizePhone(contact.phones.first);
    if (!allowDuplicate && ledger.wasRecentlySent(phone, body)) {
      return const WaResult(WaOutcome.duplicateBlocked);
    }
    var nodes = await device.dumpScreen();
    if (verifyHeader(nodes, contact, pkg) != true) {
      _pendingBody = null;
      return WaResult(WaOutcome.wrongChat, _headerText(nodes, pkg) ?? 'sohbet ekranı kapalı');
    }
    final entry = _entry(nodes, pkg);
    if (entry == null) {
      _pendingBody = null;
      return const WaResult(WaOutcome.failed, 'Mesaj kutusu bulunamadı, göndermedim');
    }
    if (trFold(entry.text).trim() != trFold(body).trim()) {
      // Kullanıcı kutudaki metni değiştirmiş: sormadan göndermez.
      final edited = entry.text.trim();
      _pendingBody = null;
      if (edited.isEmpty || trFold(edited) == 'mesaj' || trFold(edited) == 'message') {
        return const WaResult(WaOutcome.failed, 'Mesaj kutusu boşalmış, göndermedim');
      }
      return WaResult(WaOutcome.textChanged, edited);
    }
    final send = _sendButton(nodes, pkg);
    if (send == null) return const WaResult(WaOutcome.failed, 'Gönder düğmesi bulunamadı');
    // Önce kayda geçir: dokunma başarılı olup doğrulama düşse bile ikinci kez gitmesin.
    ledger.record(phone, body);
    _pendingBody = null;
    final tapped = await device.clickAt(send.centerX, send.centerY);
    if (!tapped) return const WaResult(WaOutcome.failed, 'Gönder düğmesine basılamadı');
    for (var i = 0; i < 6; i++) {
      await device.wait(const Duration(milliseconds: 500));
      nodes = await device.dumpScreen();
      final e = _entry(nodes, pkg);
      final mine = readChat(nodes, pkg).where((l) => l.fromMe).toList();
      final emptied = e == null || e.text.trim().isEmpty || trFold(e.text) == 'mesaj' || trFold(e.text) == 'message';
      // Kutunun boşalması + en alttaki giden balonun bu metin olması = gitti.
      if (emptied && mine.isNotEmpty && trFold(mine.last.text).trim() == trFold(body).trim()) {
        return const WaResult(WaOutcome.sentVerified);
      }
    }
    return const WaResult(WaOutcome.sentUnverified);
  }

  /// Kullanıcının kutuda düzenlediği metni yeni taslak olarak kabul eder
  /// (gönderim yine ayrıca [confirmSend] ister).
  void adoptEdited(String text) {
    if (_openContact != null && text.trim().isNotEmpty) _pendingBody = text.trim();
  }

  /// Ekrandaki WhatsApp sohbetinin başlığı (açık değilse null).
  Future<String?> currentHeader() async {
    final nodes = await device.dumpScreen();
    for (final p in packages) {
      final h = _headerText(nodes, p);
      if (h != null) return h;
    }
    return null;
  }

  /// Kullanıcı "gönderme" dediğinde bekleyen taslağı bırakır (WhatsApp'ta durur).
  void cancelPending() => _pendingBody = null;

  /// Açık sohbetteki mesajları okur. Giden balonlar ekranın sağında durur.
  static List<ChatLine> readChat(List<ScreenNode> nodes, String pkg) {
    final texts = nodes.where((n) => n.viewId == '$pkg:id/message_text' && n.text.isNotEmpty).toList();
    if (texts.isEmpty) return const [];
    var screenW = 0;
    for (final n in nodes) {
      if (n.right > screenW) screenW = n.right;
    }
    final mid = screenW / 2;
    texts.sort((a, b) => a.top.compareTo(b.top));
    return [
      for (final t in texts) ChatLine(t.text, ((t.left + t.right) / 2) > mid && t.left > screenW * 0.15),
    ];
  }

  Future<List<ChatLine>> readOpenChat() async {
    final pkg = _openPackage ?? packages.first;
    return readChat(await device.dumpScreen(), pkg);
  }

  /// Kişinin son gelen mesajı (bildirim gerekmez).
  Future<String?> readLastIncoming(PhoneContact contact) async {
    final r = await openChat(contact);
    if (r.outcome != WaOutcome.chatOpened) return null;
    final lines = await readOpenChat();
    final incoming = lines.where((l) => !l.fromMe).toList();
    return incoming.isEmpty ? null : incoming.last.text;
  }
}
