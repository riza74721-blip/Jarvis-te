import 'turkish_text.dart';

/// Sesli WhatsApp komutunun türü.
enum WaCommandType {
  /// "Elif'e mesaj at" (içerik yok → sor), "Kerem'e napıyorsun yaz"
  send,
  /// "Elif'e müsait misin diye sor"
  ask,
  /// "Babama birazdan geleceğimi söyle" (dolaylı anlatım → yeniden yazılır)
  tell,
  /// "Elif ile sohbeti aç"
  open,
  /// "Kerem'in son mesajını oku"
  readLast,
  /// "Elif'e benim tarzımda cevap hazırla"
  draftMyStyle,
  /// "Son konuşmayı özetle"
  summarize,
  /// "Elif ile konuşmayı devral"
  takeover,
  /// "Konuşmayı bana geri ver"
  giveBack,
}

class WaCommand {
  final WaCommandType type;
  final String? contactName;
  /// Kullanıcının söylediği içerik (ham). [send] için olduğu gibi gönderilir;
  /// [ask]/[tell] için birinci ağızdan mesaja çevrilmesi gerekir.
  final String? content;
  const WaCommand(this.type, {this.contactName, this.content});
  @override
  String toString() => 'WaCommand($type, $contactName, $content)';
}

/// Türkçe WhatsApp komutlarını çözümler. Eşleşmezse null döner.
class WhatsAppCommandParser {
  static final _apo = "[’'`´]?";
  static final _name = "([A-Za-zÇĞİÖŞÜçğıöşüâîû]+(?:\\s[A-ZÇĞİÖŞÜ][a-zçğıöşü]+)?)";

  static WaCommand? parse(String input) {
    var t = input.trim().replaceAll(RegExp(r'[.!?]+$'), '').trim();
    t = t.replaceFirst(RegExp(r'^(hey\s+)?jarvis[,\s]+', caseSensitive: false), '');
    final f = trFold(t);
    final mentionsWa = f.contains('whatsapp') || f.contains('watsap') || f.contains('vatsap');
    t = t.replaceAll(RegExp(r"\s*(whatsapp|watsap|vatsap)('?(tan|dan|ta|da|a|e))?\s*", caseSensitive: false), ' ').trim();

    if (RegExp(r'(konusmayi|sohbeti)\s+(bana\s+)?geri\s+ver|ben\s+devraliyorum|kontrolu\s+bana\s+ver')
        .hasMatch(trFold(t))) {
      return const WaCommand(WaCommandType.giveBack);
    }
    if (RegExp(r'son\s+(konusmayi|sohbeti|mesajlasmayi)\s+ozetle').hasMatch(trFold(t))) {
      final m = RegExp('$_name$_apo(?:ile|la|le|yla|yle)\\s', caseSensitive: false).firstMatch(t);
      return WaCommand(WaCommandType.summarize, contactName: m?.group(1));
    }

    RegExpMatch? m;
    // X ile konuşmayı devral
    m = RegExp('^$_name$_apo\\s*(?:ile|la|le|yla|yle)?\\s+(?:konuşmayı|sohbeti|konusmayi)\\s+devral', caseSensitive: false).firstMatch(t);
    if (m != null) return WaCommand(WaCommandType.takeover, contactName: m.group(1));
    // X ile sohbeti aç / X'in sohbetini aç
    m = RegExp('^$_name$_apo\\s*(?:ile|la|le|yla|yle|in|ın|un|ün|nin|nın)?\\s+(?:sohbeti|sohbetini|konuşmayı|konuşmasını|mesajlaşmayı)\\s+aç', caseSensitive: false).firstMatch(t);
    if (m != null) return WaCommand(WaCommandType.open, contactName: m.group(1));
    // X'in son mesajını oku
    m = RegExp('^$_name$_apo(?:in|ın|un|ün|nin|nın|nun|nün)?\\s+son\\s+mesaj(?:ını|ini|ları|larını)?\\s+(?:oku|söyle|ne)', caseSensitive: false).firstMatch(t);
    if (m != null) return WaCommand(WaCommandType.readLast, contactName: m.group(1));
    // X'e benim tarzımda cevap hazırla
    m = RegExp('^$_name$_apo(?:a|e|ya|ye)?\\s+(?:benim\\s+tarzımda|benim\\s+gibi|benim\\s+ağzımdan)\\s+(?:bir\\s+)?(?:cevap|yanıt|mesaj)\\s+(?:hazırla|yaz)(.*)\$', caseSensitive: false).firstMatch(t);
    if (m != null) {
      return WaCommand(WaCommandType.draftMyStyle, contactName: m.group(1), content: _clean(m.group(2)));
    }
    // X'e ... diye sor
    m = RegExp('^$_name$_apo(?:a|e|ya|ye)\\s+(.+?)\\s+diye\\s+sor\$', caseSensitive: false).firstMatch(t);
    if (m != null) return WaCommand(WaCommandType.ask, contactName: m.group(1), content: _clean(m.group(2)));
    // X'e ... (diye) yaz / gönder / at
    m = RegExp('^$_name$_apo(?:a|e|ya|ye)\\s+(.+?)\\s+(?:diye\\s+)?(?:yaz|gönder|yolla|at)\$', caseSensitive: false).firstMatch(t);
    if (m != null) {
      final body = _clean(m.group(2));
      if (body == null || RegExp(r'^(bir\s+)?(mesaj|msj|whatsapp)$').hasMatch(trFold(body))) {
        return WaCommand(WaCommandType.send, contactName: m.group(1));
      }
      return WaCommand(WaCommandType.send, contactName: m.group(1), content: body);
    }
    // X'e ... söyle / ilet (dolaylı anlatım)
    m = RegExp('^$_name$_apo(?:a|e|ya|ye)\\s+(.+?)\\s+(?:diye\\s+)?(?:söyle|ilet|haber\\s+ver)\$', caseSensitive: false).firstMatch(t);
    if (m != null) return WaCommand(WaCommandType.tell, contactName: m.group(1), content: _clean(m.group(2)));
    // X'e mesaj at / mesaj yaz (içeriksiz)
    m = RegExp('^$_name$_apo(?:a|e|ya|ye)\\s+(?:bir\\s+)?(?:mesaj|msj)\\s*(?:at|yaz|gönder|yolla)?\$', caseSensitive: false).firstMatch(t);
    if (m != null) return WaCommand(WaCommandType.send, contactName: m.group(1));
    if (mentionsWa) {
      m = RegExp('^$_name$_apo(?:a|e|ya|ye)\\s+(.+)\$', caseSensitive: false).firstMatch(t);
      if (m != null) return WaCommand(WaCommandType.send, contactName: m.group(1), content: _clean(m.group(2)));
    }
    return null;
  }

  static String? _clean(String? s) {
    if (s == null) return null;
    final c = s.trim().replaceAll(RegExp(r'^[,:"“]+|[,"”]+$'), '').trim();
    return c.isEmpty ? null : c;
  }

  /// Dolaylı anlatımı birinci ağızdan kısa mesaja çeviren yerel kurallar.
  /// "birazdan geleceğimi" → "birazdan geliyorum"; "müsait mi" → "müsait misin".
  /// Kural yetmezse çağıran taraf yapay zekâyla yeniden yazar.
  static String? localFirstPerson(WaCommandType type, String content) {
    var c = content.trim();
    if (type == WaCommandType.ask) {
      c = c.replaceFirst(RegExp(r'\s+mi(sin)?$|\s+mı(sın)?$'), (RegExp(r'ı(sın)?$').hasMatch(c) ? ' mısın' : ' misin'));
      if (!c.endsWith('?')) c = '$c?';
      return c;
    }
    if (type == WaCommandType.tell) {
      final rules = <RegExp, String>{
        RegExp(r'(\S+)eceğimi$'): r'$1iyorum',
        RegExp(r'(\S+)acağımı$'): r'$1ıyorum',
        RegExp(r'(\S+)diğimi$'): r'$1dim',
        RegExp(r'(\S+)dığımı$'): r'$1dım',
      };
      for (final e in rules.entries) {
        final m = e.key.firstMatch(c);
        if (m != null) {
          var root = m.group(1)!;
          // gel+eceğimi → geliyorum ; yap+acağımı → yapıyorum
          final verb = e.value.replaceAll(r'$1', root);
          return c.replaceRange(m.start, m.end, _fixVowel(verb));
        }
      }
      return null; // yapay zekâ yeniden yazsın
    }
    return c;
  }

  static String _fixVowel(String v) => v
      .replaceAll('eyiyorum', 'iyorum')
      .replaceAll('ayıyorum', 'ıyorum')
      .replaceAll('eiyorum', 'iyorum')
      .replaceAll('aıyorum', 'ıyorum');
}
