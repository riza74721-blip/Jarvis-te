import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Dışa aktarılmış bir sohbet mesajı.
class ChatMessage {
  final DateTime? time;
  final String sender;
  final String text;
  final bool isMedia;
  final bool isSticker;
  final String? stickerFile;
  const ChatMessage({
    required this.time,
    required this.sender,
    required this.text,
    this.isMedia = false,
    this.isSticker = false,
    this.stickerFile,
  });

  Map<String, dynamic> toJson() => {
        't': time?.millisecondsSinceEpoch,
        's': sender,
        'x': text,
        if (isMedia) 'm': 1,
        if (isSticker) 'k': 1,
        if (stickerFile != null) 'f': stickerFile,
      };
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        time: j['t'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['t'] as int),
        sender: j['s'] as String? ?? '',
        text: j['x'] as String? ?? '',
        isMedia: j['m'] == 1,
        isSticker: j['k'] == 1,
        stickerFile: j['f'] as String?,
      );
}

class ChatExport {
  final List<ChatMessage> messages;
  /// Sohbetin adı (ZIP adından, örn. "WhatsApp Sohbeti - Elif").
  final String? chatName;
  /// ZIP içindeki çıkartma dosyaları (STK-*.webp).
  final Map<String, Uint8List> stickers;
  const ChatExport(this.messages, {this.chatName, this.stickers = const {}});

  /// Katılımcı → mesaj sayısı, çoktan aza.
  Map<String, int> get participants {
    final m = <String, int>{};
    for (final x in messages) {
      if (x.sender.isEmpty) continue;
      m[x.sender] = (m[x.sender] ?? 0) + 1;
    }
    final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return {for (final x in e) x.key: x.value};
  }

  List<ChatMessage> by(String sender) => messages.where((m) => m.sender == sender).toList();
}

/// WhatsApp (Android ve iOS), JSON ve yapıştırılmış metin dışa aktarımlarını okur.
class ChatExportParser {
  static final _invisible = RegExp('[\u200e\u200f\u202a-\u202e\u2066-\u2069\ufeff]');

  // Android: "28.12.2026 14:05 - Ad: metin" / "12/28/26, 2:05 PM - Ad: metin"
  static final _android = RegExp(
      r'^(\d{1,2})[./](\d{1,2})[./](\d{2,4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([AaPp]\.?\s?[Mm]\.?|ÖÖ|ÖS)?\s+[-–]\s+(.*)$');
  // iOS: "[28.12.2026 14:05:33] Ad: metin"
  static final _ios = RegExp(
      r'^\[(\d{1,2})[./](\d{1,2})[./](\d{2,4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([AaPp]\.?\s?[Mm]\.?)?\]\s+(.*)$');

  static final _media = RegExp(
      r'^<?(medya dahil edilmedi|media omitted|görsel dahil edilmedi|image omitted|video omitted|video dahil edilmedi|audio omitted|ses dahil edilmedi|gif omitted|gif dahil edilmedi|document omitted|belge dahil edilmedi|kişi kartı dahil edilmedi|contact card omitted)>?$',
      caseSensitive: false);
  static final _stickerOmitted = RegExp(r'^<?(sticker omitted|çıkartma dahil edilmedi|çıkartma atlandı)>?$', caseSensitive: false);
  static final _attached = RegExp(r'^(?:<attached:\s*)?((?:STK|IMG|VID|PTT|AUD|DOC)-[\w-]+\.\w+)>?\s*(?:\((?:file attached|dosya ekli)\))?$', caseSensitive: false);
  static final _deleted = RegExp(r'^(bu mesaj silindi|this message was deleted|you deleted this message|bu mesajı sildiniz)\.?$', caseSensitive: false);

  /// Ham metni ayrıştırır. Biçim tanınmazsa ve [pastedAsOwner] verildiyse her
  /// boş olmayan satır o kişinin mesajı sayılır (kullanıcının yapıştırdığı kendi yazıları).
  static ChatExport parseText(String raw, {String? chatName, String? pastedAsOwner}) {
    final lines = const LineSplitter().convert(raw.replaceAll(_invisible, ''));
    final out = <ChatMessage>[];
    DateTime? curTime;
    String? curSender;
    StringBuffer? curText;
    var matched = 0;

    void flush() {
      if (curSender != null && curText != null) {
        out.add(_classify(curTime, curSender!, curText.toString().trim()));
      }
      curSender = null;
      curText = null;
    }

    for (final line in lines) {
      final m = _ios.firstMatch(line) ?? _android.firstMatch(line);
      if (m != null) {
        matched++;
        flush();
        curTime = _time(m);
        final rest = m.group(8)!;
        final colon = _senderColon(rest);
        if (colon < 0) {
          // Sistem satırı ("Mesajlar uçtan uca şifrelidir", "X gruba katıldı")
          continue;
        }
        curSender = rest.substring(0, colon).trim();
        curText = StringBuffer(rest.substring(colon + 1).trim());
      } else if (curText != null) {
        curText!.write('\n$line');
      }
    }
    flush();

    if (matched == 0 && pastedAsOwner != null) {
      for (final l in lines) {
        final t = l.trim();
        if (t.isNotEmpty) out.add(_classify(null, pastedAsOwner, t));
      }
    }
    return ChatExport(out.where((m) => m.text.isNotEmpty || m.isSticker).toList(), chatName: chatName);
  }

  /// "Ad Soyad: metin" içinde gönderen ile metni ayıran iki nokta. Saat
  /// biçimleri ("14:05") ve URL'ler ("https:") gönderen sayılmaz.
  static int _senderColon(String rest) {
    final i = rest.indexOf(': ');
    if (i <= 0 || i > 60) return rest.endsWith(':') && rest.length < 60 ? rest.length - 1 : -1;
    final name = rest.substring(0, i);
    if (name.contains('http')) return -1;
    return i;
  }

  static DateTime? _time(RegExpMatch m) {
    try {
      var a = int.parse(m.group(1)!), b = int.parse(m.group(2)!);
      var y = int.parse(m.group(3)!);
      if (y < 100) y += 2000;
      var h = int.parse(m.group(4)!);
      final min = int.parse(m.group(5)!);
      final sec = int.tryParse(m.group(6) ?? '') ?? 0;
      final ap = (m.group(7) ?? '').toLowerCase();
      if (ap.startsWith('p') || ap == 'ös') { if (h < 12) h += 12; }
      if ((ap.startsWith('a') || ap == 'öö') && h == 12) h = 0;
      // Gün/ay sırası: 12'den büyük olan gündür; ABD biçiminde (AM/PM) ay öndedir.
      int day = a, month = b;
      if (a <= 12 && b > 12) { month = a; day = b; }
      else if (ap.isNotEmpty && a <= 12 && b <= 12 && m.group(0)!.contains('/')) { month = a; day = b; }
      return DateTime(y, month, day, h, min, sec);
    } catch (_) {
      return null;
    }
  }

  static ChatMessage _classify(DateTime? t, String sender, String text) {
    final s = text.trim();
    if (_stickerOmitted.hasMatch(s)) {
      return ChatMessage(time: t, sender: sender, text: '', isSticker: true);
    }
    final att = _attached.firstMatch(s);
    if (att != null) {
      final f = att.group(1)!;
      final st = f.toUpperCase().startsWith('STK');
      return ChatMessage(time: t, sender: sender, text: '', isSticker: st, isMedia: !st, stickerFile: st ? f : null);
    }
    if (_media.hasMatch(s) || _deleted.hasMatch(s) || s == 'null') {
      return ChatMessage(time: t, sender: sender, text: '', isMedia: true);
    }
    return ChatMessage(time: t, sender: sender, text: s);
  }

  /// JSON: [{"sender"/"from"/"author", "text"/"message"/"body", "time"/"date"}]
  /// ya da {"messages": [...]}.
  static ChatExport parseJson(String raw, {String? chatName}) {
    var data = jsonDecode(raw);
    if (data is Map && data['messages'] is List) data = data['messages'];
    if (data is! List) throw const FormatException('JSON bir mesaj listesi değil');
    final out = <ChatMessage>[];
    for (final e in data) {
      if (e is! Map) continue;
      final sender = '${e['sender'] ?? e['from'] ?? e['author'] ?? e['name'] ?? ''}'.trim();
      var text = e['text'] ?? e['message'] ?? e['body'] ?? e['content'] ?? '';
      if (text is List) text = text.map((x) => x is Map ? (x['text'] ?? '') : '$x').join();
      final tv = e['time'] ?? e['date'] ?? e['timestamp'];
      DateTime? t;
      if (tv is int) {
        t = DateTime.fromMillisecondsSinceEpoch(tv < 100000000000 ? tv * 1000 : tv);
      } else if (tv is String) {
        t = DateTime.tryParse(tv);
      }
      if (sender.isEmpty) continue;
      out.add(_classify(t, sender, '$text'));
    }
    return ChatExport(out, chatName: chatName);
  }

  /// WhatsApp'ın "Sohbeti dışa aktar" ZIP'i: içindeki .txt'yi ve STK çıkartmalarını okur.
  static ChatExport parseZip(Uint8List bytes, {String? fileName}) {
    final arch = ZipDecoder().decodeBytes(bytes);
    String? txt;
    final stickers = <String, Uint8List>{};
    for (final f in arch.files) {
      if (!f.isFile) continue;
      final name = f.name.split('/').last;
      if (name.toLowerCase().endsWith('.txt') && txt == null) {
        txt = utf8.decode(f.content, allowMalformed: true);
      } else if (name.toUpperCase().startsWith('STK-') && name.toLowerCase().endsWith('.webp')) {
        stickers[name] = Uint8List.fromList(f.content);
      }
    }
    if (txt == null) throw const FormatException('ZIP içinde sohbet metni (.txt) yok');
    final parsed = parseText(txt, chatName: _chatNameFrom(fileName));
    return ChatExport(parsed.messages, chatName: parsed.chatName, stickers: stickers);
  }

  /// Dosya adına göre biçimi seçer.
  static ChatExport parseFile(String fileName, Uint8List bytes) {
    final n = fileName.toLowerCase();
    if (n.endsWith('.zip') || (bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4b)) {
      return parseZip(bytes, fileName: fileName);
    }
    final text = utf8.decode(bytes, allowMalformed: true);
    if (n.endsWith('.json') || text.trimLeft().startsWith('[') || text.trimLeft().startsWith('{')) {
      return parseJson(text, chatName: _chatNameFrom(fileName));
    }
    return parseText(text, chatName: _chatNameFrom(fileName));
  }

  static String? _chatNameFrom(String? fileName) {
    if (fileName == null) return null;
    final base = fileName.split('/').last.replaceAll(RegExp(r'\.(zip|txt|json)$', caseSensitive: false), '');
    final m = RegExp(r'(?:WhatsApp\s+(?:Sohbeti|Chat)\s*(?:-|with|ile)\s*)(.+)$', caseSensitive: false).firstMatch(base);
    return (m?.group(1) ?? base).trim();
  }
}
