import 'dart:async';

import 'comm_repository.dart';
import 'contact_profile.dart';
import 'reply_engine.dart';
import 'turkish_text.dart';
import 'whatsapp_controller.dart';

/// Tek bir aktif konuşma. Her konuşmanın kendi hafızası, sırası, modu ve
/// bekleyen cevabı vardır; başka konuşmaya hiçbir şey sızmaz.
class Conversation {
  final String key;
  final String displayName;
  final String platform;
  final List<ChatLine> history = [];
  final List<String> privateInstructions = [];
  CommMode mode;
  bool paused = false;
  /// Kullanıcı bu sohbeti açtı/izliyor: yalnızca o zaman taslak üretilir
  /// (her gelen mesaj için yapay zekâ çağrılmaz).
  bool watching = false;
  bool takenOverByUser = false;
  bool ended = false;
  DateTime startedAt;
  DateTime lastMessageAt;
  /// Cevapsız giden mesaj sayısı (karşı taraf cevap vermezse yazmayı keser).
  int unansweredOutgoing = 0;
  String summary = '';
  DraftResult? pendingDraft;
  Timer? pendingTimer;
  DateTime? pendingAt;
  final List<DateTime> autoSentTimes = [];

  Conversation({required this.key, required this.displayName, this.platform = 'WhatsApp', this.mode = CommMode.assistant, DateTime? now})
      : startedAt = now ?? DateTime.now(),
        lastMessageAt = now ?? DateTime.now();

  String get lastMessage => history.isEmpty ? '' : history.last.text;
  bool get hasPending => pendingDraft != null;
  bool get autoActive => mode == CommMode.autoReply && !paused && !takenOverByUser && !ended;
}

/// Rıza'nın canlı yönlendirme komutları. Karşı tarafa ASLA gönderilmez.
enum SteerType { sayThis, warmer, cooler, dontSay, holdReply, handOver, resume, pause, end, shorter }

class SteerCommand {
  final SteerType type;
  final String? contactName;
  final String? text;
  const SteerCommand(this.type, {this.contactName, this.text});
  @override
  String toString() => 'Steer($type, $contactName, $text)';
}

class SteerParser {
  static final _n = "([A-Za-zÇĞİÖŞÜçğıöşü]+)[’'`]?(?:a|e|ya|ye)?";
  static SteerCommand? parse(String input) {
    var t = input.trim().replaceFirst(RegExp(r'^(hey\s+)?jarvis[,\s]+', caseSensitive: false), '').trim();
    final f = trFold(t);
    var m = RegExp('^$_n\\s+şunu\\s+söyle\\s*[:,]?\\s*(.+)\$', caseSensitive: false).firstMatch(t);
    if (m != null) return SteerCommand(SteerType.sayThis, contactName: m.group(1), text: m.group(2)!.trim());
    m = RegExp(r'^şunu\s+söyle\s*[:,]?\s*(.+)$', caseSensitive: false).firstMatch(t);
    if (m != null) return SteerCommand(SteerType.sayThis, text: m.group(1)!.trim());
    if (RegExp(r'(biraz\s+)?(daha\s+)?samimi\s+(konus|ol|yaz)').hasMatch(f)) return const SteerCommand(SteerType.warmer);
    if (RegExp(r'(daha\s+)?(mesafeli|resmi|ciddi)\s+(konus|ol|yaz)').hasMatch(f)) return const SteerCommand(SteerType.cooler);
    if (RegExp(r'(daha\s+)?kisa\s+(konus|yaz|tut)').hasMatch(f)) return const SteerCommand(SteerType.shorter);
    if (RegExp(r'^(bunu|onu)\s+soyleme').hasMatch(f) || f == 'gonderme' || f == 'bunu gonderme') {
      return const SteerCommand(SteerType.dontSay);
    }
    if (RegExp(r'(simdi|su an)\s+cevap\s+verme|bekle\s+cevap\s+verme|cevap\s+verme').hasMatch(f)) {
      return const SteerCommand(SteerType.holdReply);
    }
    if (RegExp(r'(sohbeti|konusmayi)\s+bana\s+(devret|birak|ver)|ben\s+devraliyorum|bana\s+birak').hasMatch(f)) {
      return const SteerCommand(SteerType.handOver);
    }
    if (RegExp(r'(sohbete|konusmaya)\s+devam\s+et|devam\s+ettir').hasMatch(f)) return const SteerCommand(SteerType.resume);
    if (RegExp(r'(sohbeti|konusmayi)\s+(duraklat|beklet)').hasMatch(f)) return const SteerCommand(SteerType.pause);
    if (RegExp(r'(sohbeti|konusmayi)\s+(bitir|kapat|sonlandir)').hasMatch(f)) return const SteerCommand(SteerType.end);
    return null;
  }
}

typedef Sender = Future<bool> Function(String key, String text);
typedef PrivateNotify = void Function(String message);

/// Birden fazla konuşmayı aynı anda, birbirinden bağımsız yürütür.
class ConversationEngine {
  final CommRepository repo;
  final ReplyEngine replies;
  final Sender send;
  final PrivateNotify notifyOwner;
  final SendLedger ledger;
  final DateTime Function() now;
  /// Otomatik cevabı tamamen açıp kapatan ana anahtar (varsayılan kapalı).
  bool autoReplyMaster;
  Duration autoReplyDelay;
  int maxAutoPerHour;
  int maxUnanswered;
  void Function()? onChanged;

  /// Merkezî yetki kapısı (tüm görevler durdurulduysa false döner).
  bool Function()? authorityGate;

  final Map<String, Conversation> conversations = {};
  String? focusedKey;

  ConversationEngine({
    required this.repo,
    required this.replies,
    required this.send,
    required this.notifyOwner,
    SendLedger? ledger,
    DateTime Function()? now,
    this.autoReplyMaster = false,
    this.autoReplyDelay = const Duration(seconds: 20),
    this.maxAutoPerHour = 6,
    this.maxUnanswered = 2,
  })  : ledger = ledger ?? SendLedger(),
        now = now ?? DateTime.now;

  Conversation open(String key, String displayName, {String platform = 'WhatsApp', CommMode? mode, bool? watch}) {
    final c = conversations.putIfAbsent(key, () => Conversation(key: key, displayName: displayName, platform: platform, now: now()));
    if (mode != null) c.mode = mode;
    if (watch != null) c.watching = watch;
    c.ended = false;
    focusedKey = key;
    onChanged?.call();
    return c;
  }

  List<Conversation> get active => conversations.values.where((c) => !c.ended).toList();

  /// Karşı taraftan mesaj geldi.
  Future<void> onIncoming(String key, String displayName, String text, {String platform = 'WhatsApp'}) async {
    final prevFocus = focusedKey;
    final c = open(key, displayName, platform: platform);
    // İzlenmeyen bir sohbetten gelen mesaj odağı değiştirmez.
    focusedKey = (c.watching || prevFocus == null) ? key : prevFocus;
    c.history.add(ChatLine(text, false));
    c.lastMessageAt = now();
    c.unansweredOutgoing = 0;
    // Kullanıcı yeni mesajla araya girdiyse bekleyen cevap yeniden değerlendirilir.
    _cancelPending(c);
    final cp = repo.profileFor(key, displayName);
    if (c.paused || c.takenOverByUser) {
      onChanged?.call();
      return;
    }
    if (c.mode == CommMode.autoReply) {
      if (!_autoAllowed(c, cp)) {
        notifyOwner('${c.displayName} yazdı. Otomatik cevap bu kişi için kapalı, taslak hazırlamadım.');
        onChanged?.call();
        return;
      }
      final d = await replies.draft(cp: cp, mode: CommMode.autoReply, recent: c.history,
          instruction: c.privateInstructions.isEmpty ? null : c.privateInstructions.join('; '));
      if (d.noReply || d.parts.isEmpty) {
        onChanged?.call();
        return;
      }
      _schedule(c, d);
    } else if ((c.mode == CommMode.assistant || c.mode == CommMode.jarvis) && c.watching) {
      final d = await replies.draft(cp: cp, mode: c.mode, recent: c.history,
          instruction: c.privateInstructions.isEmpty ? null : c.privateInstructions.join('; '));
      c.pendingDraft = d.noReply ? null : d;
      notifyOwner(d.noReply
          ? '${c.displayName} yazdı: "$text". Bence cevap gerekmiyor.'
          : '${c.displayName} yazdı: "$text". Taslak: "${d.text}". Göndermemi istersen söyle.');
    }
    onChanged?.call();
  }

  bool _autoAllowed(Conversation c, ContactProfile cp) {
    if (!autoReplyMaster || !cp.autoReplyAllowed || !c.autoActive) return false;
    if (authorityGate != null && !authorityGate!()) return false;
    if (c.unansweredOutgoing >= maxUnanswered) return false;
    final hourAgo = now().subtract(const Duration(hours: 1));
    c.autoSentTimes.removeWhere((t) => t.isBefore(hourAgo));
    return c.autoSentTimes.length < maxAutoPerHour;
  }

  void _schedule(Conversation c, DraftResult d) {
    c.pendingDraft = d;
    c.pendingAt = now().add(autoReplyDelay);
    c.pendingTimer = Timer(autoReplyDelay, () => flushPending(c.key));
  }

  void _cancelPending(Conversation c) {
    c.pendingTimer?.cancel();
    c.pendingTimer = null;
    c.pendingDraft = null;
    c.pendingAt = null;
  }

  /// Bekleyen otomatik cevabı gönderir (zamanlayıcı ya da test çağırır).
  Future<bool> flushPending(String key) async {
    final c = conversations[key];
    if (c == null || c.pendingDraft == null) return false;
    final cp = repo.profileFor(key, c.displayName);
    if (c.mode == CommMode.autoReply && !_autoAllowed(c, cp)) {
      _cancelPending(c);
      return false;
    }
    final d = c.pendingDraft!;
    _cancelPending(c);
    var ok = true;
    for (final part in d.parts) {
      ok = await _sendOnce(c, part) && ok;
    }
    if (c.mode == CommMode.autoReply) c.autoSentTimes.add(now());
    onChanged?.call();
    return ok;
  }

  Future<bool> _sendOnce(Conversation c, String text) async {
    if (ledger.wasRecentlySent(c.key, text)) return false;
    ledger.record(c.key, text);
    final ok = await send(c.key, text);
    if (ok) {
      c.history.add(ChatLine(text, true));
      c.unansweredOutgoing++;
      c.lastMessageAt = now();
    }
    return ok;
  }

  /// Kullanıcı kendisi bir mesaj yazdı/gönderdi: o konuşmada otomatik cevap HEMEN durur.
  void onOwnerTyped(String key) {
    final c = conversations[key];
    if (c == null) return;
    _cancelPending(c);
    if (c.mode == CommMode.autoReply || c.mode == CommMode.jarvis) {
      c.takenOverByUser = true;
      notifyOwner('${c.displayName} sohbetini sen devraldın, otomatik cevabı durdurdum.');
    }
    onChanged?.call();
  }

  void onOwnerSent(String key, String text) {
    final c = conversations[key];
    if (c == null) return;
    onOwnerTyped(key);
    c.history.add(ChatLine(text, true));
  }

  /// Rıza'nın yönlendirme komutu. Döndürülen metin YALNIZCA Rıza'ya söylenir.
  Future<String> steer(SteerCommand cmd, {String? Function(String name)? resolveKey}) async {
    Conversation? c;
    if (cmd.contactName != null) {
      final k = resolveKey?.call(cmd.contactName!);
      c = k == null
          ? conversations.values.where((x) => trFold(x.displayName).startsWith(trFold(cmd.contactName!))).firstOrNull
          : conversations[k];
    }
    c ??= focusedKey == null ? null : conversations[focusedKey];
    if (c == null) return 'Hangi sohbetten bahsettiğini bilmiyorum. Önce bir sohbet aç.';
    final cp = repo.profileFor(c.key, c.displayName);
    switch (cmd.type) {
      case SteerType.sayThis:
        final text = cmd.text ?? '';
        if (text.isEmpty) return 'Ne söyleyeyim?';
        final out = '$jarvisTag $text';
        final ok = await _sendOnce(c, out);
        onChanged?.call();
        return ok ? 'Söyledim. Cevabını bekliyorum.' : 'Gönderemedim, sohbeti açık tutuyorum.';
      case SteerType.warmer:
        cp.sliders.intimacy = StyleSliders.clamp(cp.sliders.intimacy + 0.25);
        c.privateInstructions.add('biraz daha samimi ol');
        return 'Tamam, biraz daha samimi.';
      case SteerType.cooler:
        cp.sliders.intimacy = StyleSliders.clamp(cp.sliders.intimacy - 0.25);
        c.privateInstructions.add('daha mesafeli ol');
        return 'Anlaşıldı, mesafeyi koruyorum.';
      case SteerType.shorter:
        cp.sliders.length = StyleSliders.clamp(cp.sliders.length - 0.25);
        return 'Kısa keserim.';
      case SteerType.dontSay:
        final had = c.hasPending;
        _cancelPending(c);
        return had ? 'İptal ettim, gönderilmedi.' : 'Bekleyen bir mesaj yoktu.';
      case SteerType.holdReply:
        _cancelPending(c);
        c.paused = true;
        onChanged?.call();
        return 'Pekâlâ. Cevap vermiyorum.';
      case SteerType.handOver:
        _cancelPending(c);
        c.takenOverByUser = true;
        onChanged?.call();
        return 'Sohbet sende.';
      case SteerType.resume:
        c.paused = false;
        c.takenOverByUser = false;
        onChanged?.call();
        return 'Devam ediyorum.';
      case SteerType.pause:
        _cancelPending(c);
        c.paused = true;
        onChanged?.call();
        return 'Duraklattım.';
      case SteerType.end:
        _cancelPending(c);
        c.ended = true;
        onChanged?.call();
        return 'Sohbeti bitirdim.';
    }
  }

  /// "Konuşmayı devral": JARVIS (MOD 3) bu sohbette cevap verir. Kişi izni yoksa reddeder.
  String takeOver(String key, String displayName) {
    final cp = repo.profileFor(key, displayName);
    if (!cp.autoReplyAllowed) {
      return '$displayName için otomatik cevap izni kapalı. İletişim ve Kişilik ayarlarından açabilirsin.';
    }
    if (!autoReplyMaster) return 'Otomatik yanıt ana anahtarı kapalı. Ayarlardan açman gerekiyor.';
    final c = open(key, displayName, mode: CommMode.autoReply, watch: true);
    c.takenOverByUser = false;
    c.paused = false;
    return '$displayName ile konuşmayı devraldım. Kendimi JARVIS olarak tanıtacağım.';
  }

  String giveBack([String? key]) {
    final c = conversations[key ?? focusedKey ?? ''];
    if (c == null) return 'Devraldığım bir sohbet yok.';
    _cancelPending(c);
    c.takenOverByUser = true;
    c.mode = CommMode.assistant;
    onChanged?.call();
    return 'Sohbet sende.';
  }

  void setMode(String key, CommMode mode) {
    final c = conversations[key];
    if (c == null) return;
    c.mode = mode;
    if (mode != CommMode.autoReply) _cancelPending(c);
    onChanged?.call();
  }
}
