import '../comm/turkish_text.dart';

/// Akıllı bildirim yönetimi (Madde 107). Saf Dart, test edilebilir.
///
/// - Doğrulama kodu, şifre ve banka bildirimleri hiçbir zaman sesli okunmaz;
///   ekranda da kodu gizlenmiş olarak görünür.
/// - Özel mesajlar yalnızca kulaklık bağlıyken sesli okunur.
/// - Sessiz saatlerde hiçbir şey kendiliğinden sesli okunmaz.
enum NoticeClass { secret, personal, other }

enum NoticeAction { speak, showOnly }

class QuietHours {
  final bool enabled;
  final int startHour; // 0-23
  final int endHour; // 0-23
  const QuietHours({this.enabled = false, this.startHour = 23, this.endHour = 8});

  bool contains(DateTime t) {
    if (!enabled || startHour == endHour) return false;
    final h = t.hour;
    return startHour < endHour ? (h >= startHour && h < endHour) : (h >= startHour || h < endHour);
  }

  Map<String, dynamic> toJson() => {'on': enabled, 's': startHour, 'e': endHour};

  factory QuietHours.fromJson(Map<String, dynamic>? j) => j == null
      ? const QuietHours()
      : QuietHours(
          enabled: j['on'] == true,
          startHour: ((j['s'] as num?)?.toInt() ?? 23).clamp(0, 23),
          endHour: ((j['e'] as num?)?.toInt() ?? 8).clamp(0, 23),
        );
}

final _codeRe = RegExp(r'(?<!\d)\d{4,8}(?!\d)');

class NotificationPolicy {
  static NoticeClass classify(String text) {
    final f = trFold(text);
    const secretCues = [
      'dogrulama kodu', 'onay kodu', 'guvenlik kodu', 'tek kullanimlik', 'sifreniz', 'sifre', 'parola', 'otp',
      'verification code', 'one-time', 'kodunuz', 'kodu:', 'kod:', 'iban', 'kart numarasi', 'hesabiniza',
      'harcama yapildi', 'odeme onay', 'para transferi', 'havale', 'eft', '3d secure', 'pin',
    ];
    if (secretCues.any(f.contains)) return NoticeClass.secret;
    // "kod" kelimesi ve 4-8 haneli sayı birlikteyse doğrulama kodu sayılır.
    if (f.contains('kod') && _codeRe.hasMatch(f)) return NoticeClass.secret;
    const personalCues = ['mesaj', 'yazdi', 'whatsapp', 'aradi', 'cevapsiz', 'sesli mesaj', ':'];
    if (personalCues.any(f.contains)) return NoticeClass.personal;
    return NoticeClass.other;
  }

  /// Ekranda gösterilecek hali: gizli bildirimlerde rakamlar gizlenir.
  static String displayText(String text) {
    if (classify(text) != NoticeClass.secret) return text;
    return text.replaceAll(_codeRe, '••••');
  }

  /// Kendiliğinden gelen bir bildirim sesli okunsun mu?
  static NoticeAction decide(String text, {required bool headset, required QuietHours quiet, DateTime? now}) {
    final c = classify(text);
    if (c == NoticeClass.secret) return NoticeAction.showOnly;
    if (quiet.contains(now ?? DateTime.now())) return NoticeAction.showOnly;
    if (c == NoticeClass.personal && !headset) return NoticeAction.showOnly;
    return NoticeAction.speak;
  }

  /// Kullanıcı "ne kaçırdım / bildirimleri özetle" dediğinde söylenecek cevap.
  /// Kulaklık yoksa yalnızca sayı ve kimden geldiği söylenir; içerik okunmaz.
  static String summary(List<String> notices, {required bool headset, int maxItems = 3}) {
    if (notices.isEmpty) return 'Yeni bildirim yok.';
    final secretCount = notices.where((n) => classify(n) == NoticeClass.secret).length;
    final readable = notices.where((n) => classify(n) != NoticeClass.secret).toList();
    final b = StringBuffer('${notices.length} bildirim var.');
    if (secretCount > 0) b.write(' $secretCount tanesi kod ya da banka bildirimi; onları sesli okumuyorum.');
    if (readable.isEmpty) return b.toString();
    if (!headset) {
      final senders = <String, int>{};
      for (final n in readable) {
        final s = senderOf(n);
        if (s != null) senders[s] = (senders[s] ?? 0) + 1;
      }
      if (senders.isNotEmpty) {
        final parts = senders.entries.take(maxItems).map((e) => '${e.key} ${e.value}').join(', ');
        b.write(' Gönderenler: $parts.');
      }
      b.write(' İçerikleri kulaklık takılı değilken okumuyorum; ekranda görebilirsin.');
      return b.toString();
    }
    for (final n in readable.take(maxItems)) {
      b.write(' $n');
      if (!RegExp(r'[.!?]$').hasMatch(n.trim())) b.write('.');
    }
    if (readable.length > maxItems) b.write(' Kalan ${readable.length - maxItems} tanesi ekranda.');
    return b.toString();
  }

  /// "Elif: ..." ya da "Elif'ten mesaj" biçimlerinden gönderen adı.
  static String? senderOf(String notice) {
    final t = notice.trim();
    final colon = RegExp(r"^([^:]{1,30}):").firstMatch(t);
    if (colon != null) return colon.group(1)!.trim();
    final from = RegExp(r"^([A-ZÇĞİÖŞÜ][\wçğıöşü]+)(?:'[a-zçğıöşü]+)? ").firstMatch(t);
    return from?.group(1);
  }
}

/// "ne kaçırdım", "bildirimleri özetle" gibi istekler.
bool isNoticeSummaryRequest(String input) {
  final f = trFold(input).replaceAll(RegExp(r'[.!?,]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return RegExp(r'^(jarvis )?(ne kacirdim|neler kacirdim|bildirimleri (ozetle|oku|soyle)|bildirim(ler)?im var mi|'
          r'yeni bildirim var mi|bildirim ozeti|kim yazdi|kimler yazdi)$')
      .hasMatch(f);
}
