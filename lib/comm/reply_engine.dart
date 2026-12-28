import 'dart:math';

import 'comm_repository.dart';
import 'contact_profile.dart';
import 'jarvis_persona.dart';
import 'style_transformer.dart';
import 'turkish_text.dart';
import 'whatsapp_controller.dart';

/// JARVIS'in iletişimdeki davranış biçimleri. Kullanıcı mod seçmek zorunda
/// değildir (Madde 93): JARVIS bağlama göre [decide] ile kendisi seçer.
/// Kim otomatik cevap alabilir sorusu ise yalnızca kullanıcının iznidir.
enum CommMode {
  /// Rıza'nın tarzında taslak; Rıza okur, düzenler, gönderir.
  assistant,
  /// JARVIS kendi kişiliğiyle, "[Jarvis]" etiketiyle konuşur.
  jarvis,
  /// Yalnızca izinli kişilere, yapay zekâ olduğu açıkça belli otomatik cevap.
  autoReply,
  /// Aynı JARVIS'in daha eleştirel, karanlık değerlendirme biçimi (ayrı kimlik değil).
  prime,
}

const commModeLabels = {
  CommMode.assistant: 'Senin tarzınla taslak',
  CommMode.jarvis: 'JARVIS kendi adına konuşuyor',
  CommMode.autoReply: 'Otomatik yanıt (izinli kişi)',
  CommMode.prime: 'Eleştirel değerlendirme',
};

/// Bağlamdan davranış seçimi (Madde 93).
CommMode decideMode({
  bool critique = false,
  bool jarvisSpeaksForItself = false,
  bool autoTakeover = false,
}) {
  if (critique) return CommMode.prime;
  if (autoTakeover) return CommMode.autoReply;
  if (jarvisSpeaksForItself) return CommMode.jarvis;
  return CommMode.assistant;
}

const jarvisTag = '[Jarvis]';

class DraftResult {
  final List<String> parts;
  final bool noReply;
  final String? stickerCategory;
  final List<StickerItem> stickerOptions;
  final String? usedAddress;
  final String raw;
  const DraftResult({
    required this.parts,
    this.noReply = false,
    this.stickerCategory,
    this.stickerOptions = const [],
    this.usedAddress,
    this.raw = '',
  });
  String get text => parts.join('\n');
}

typedef AiCall = Future<String> Function(List<Map<String, String>> messages);

/// Kişiye özel cevap üretir: yerel profil + aynı kişiden birkaç ilgili örnek
/// + son konuşma. Bütün arşiv yapay zekâya gönderilmez (maliyet ve gizlilik).
class ReplyEngine {
  final CommRepository repo;
  final AiCall ai;
  final PersonaMemory memory;
  final AboutOwner owner;
  final Random rnd;
  ReplyEngine(this.repo, this.ai, {PersonaMemory? memory, AboutOwner? owner, int? seed})
      : memory = memory ?? PersonaMemory(),
        owner = owner ?? AboutOwner(),
        rnd = seed == null ? Random() : Random(seed);

  Future<List<Map<String, String>>> buildMessages({
    required ContactProfile cp,
    required CommMode mode,
    required List<ChatLine> recent,
    String? incoming,
    String? instruction,
  }) async {
    final sys = StringBuffer();
    if (mode == CommMode.assistant) {
      sys.writeln('Görev: Rıza\'nın ağzından, ONUN yazışma tarzıyla tek bir WhatsApp cevabı yaz. Sen JARVIS değilsin, Rıza gibi yazıyorsun.');
      sys.writeln('Kurallar:');
      sys.writeln('- Rehberdeki kayıt adını ("${cp.displayName}") mesajın içinde KULLANMA. Hitap gerekiyorsa yalnızca Rıza\'nın gerçekten kullandığı hitapları kullan, her mesajda değil.');
      sys.writeln('- Emoji ekleme (aşağıdaki oranda kullanıyorsa o kadar). Her mesajı küfürlü yapma; küfür oranı aşağıda.');
      sys.writeln('- Her mesajı soruyla bitirme. Gereksiz açıklama yapma. Olay, duygu ya da söz uydurma.');
      sys.writeln('- Kısa cevap uygunsa tek kelime yeter. Cevap gerekmiyorsa yalnızca CEVAP_YOK yaz.');
      sys.writeln('- Çıkartma daha uygunsa son satıra "ÇIKARTMA: <kategori>" ekle. Kategoriler: ${stickerCategories.take(12).join(', ')}.');
      if (cp.isCustomer) {
        sys.writeln('- Bu kişi MÜŞTERİ: profesyonel, doğru Türkçe yaz; argo, küfür, yazım hatası yok; fiyat ve ölçüleri asla uydurma, bilinmiyorsa "kontrol edip dönüyorum" de.');
      }
      sys.writeln('\nRıza\'nın bu kişiyle yazışma tarzı (gerçek mesajlardan sayıldı):');
      sys.writeln(cp.style.messageCount > 0 ? cp.style.summary() : repo.global.summary());
      final terms = cp.usableAddressTerms();
      if (terms.isNotEmpty) sys.writeln('Bu kişiye kullandığı hitaplar: ${terms.take(5).join(', ')}');
      if (cp.bannedTerms.isNotEmpty) sys.writeln('Asla kullanma: ${cp.bannedTerms.join(', ')}');
      if (cp.insideJokes.isNotEmpty) sys.writeln('Ortak şakalar (gerekirse, nadiren): ${cp.insideJokes.join(' | ')}');
      if (cp.notes.isNotEmpty) sys.writeln('Bu kişiyle ilgili notlar (yarım konular, sözler, sorular): ${cp.notes.join(' | ')}');
      sys.writeln(_sliderHints(cp.sliders));
    } else if (mode == CommMode.prime) {
      sys.writeln(JarvisPersona.prime);
      sys.writeln('Görev: Bu konuşma hakkında Rıza\'ya özel, kısa ve eleştirel değerlendirme yap. Karşı tarafa mesaj yazmıyorsun.');
    } else {
      sys.writeln(JarvisPersona.personality);
      sys.writeln('Görev: Rıza\'nın yerine değil, KENDİ adına (JARVIS olarak) ${mode == CommMode.autoReply ? 'Rıza meşgulken' : ''} karşı tarafa kısa bir mesaj yaz.');
      sys.writeln('Mesajın başına $jarvisTag yazılacak; sen yazma. Yapay zekâ olduğunu gizleme. Rıza adına söz verme, randevu kabul etme, para konuşma.');
      sys.writeln('Karşı tarafı baskılama; cevap gelmiyorsa ısrar etme. Gerekmiyorsa yalnızca CEVAP_YOK yaz.');
      sys.writeln(owner.promptSection());
      sys.writeln(memory.promptSection());
    }

    final msgs = <Map<String, String>>[{'role': 'system', 'content': sys.toString()}];
    if (mode == CommMode.assistant) {
      final ex = await repo.examplesFor(cp.key, incoming ?? (recent.isEmpty ? '' : recent.last.text));
      for (final e in ex) {
        msgs.add({'role': 'user', 'content': 'Karşı taraf: ${e.$1}'});
        msgs.add({'role': 'assistant', 'content': e.$2});
      }
      for (final a in cp.approvedExamples.reversed.take(3)) {
        msgs.add({'role': 'user', 'content': '(Rıza\'nın onayladığı bir cevap örneği)'});
        msgs.add({'role': 'assistant', 'content': a});
      }
    }
    final convo = StringBuffer('Son konuşma (eskiden yeniye):\n');
    for (final l in recent.length > 12 ? recent.sublist(recent.length - 12) : recent) {
      convo.writeln('${l.fromMe ? (mode == CommMode.assistant ? 'Rıza' : 'Rıza/JARVIS') : 'Karşı taraf'}: ${l.text}');
    }
    if (incoming != null) convo.writeln('Karşı taraf (yeni): $incoming');
    if (instruction != null && instruction.trim().isNotEmpty) {
      convo.writeln('\nRıza\'nın özel talimatı (karşı tarafa SÖYLEME, sadece uygula): $instruction');
    }
    convo.writeln(mode == CommMode.prime ? '\nDeğerlendirmen:' : '\nYalnızca gönderilecek mesajı yaz:');
    msgs.add({'role': 'user', 'content': convo.toString()});
    return msgs;
  }

  static String _sliderHints(StyleSliders s) {
    final h = <String>[];
    if (s.length < 0.8) h.add('normalinden daha kısa yaz');
    if (s.length > 1.2) h.add('biraz daha uzun yazabilirsin');
    if (s.intimacy < 0.8) h.add('daha mesafeli ol');
    if (s.intimacy > 1.2) h.add('biraz daha samimi ol');
    if (s.humor > 1.2) h.add('biraz daha esprili ol');
    if (s.humor < 0.8) h.add('espri yapma');
    if (s.slang < 0.7) h.add('argo ve küfür kullanma');
    return h.isEmpty ? '' : 'Ayar: ${h.join(', ')}.';
  }

  Future<DraftResult> draft({
    required ContactProfile cp,
    required CommMode mode,
    List<ChatLine> recent = const [],
    String? incoming,
    String? instruction,
  }) async {
    final msgs = await buildMessages(cp: cp, mode: mode, recent: recent, incoming: incoming, instruction: instruction);
    final raw = (await ai(msgs)).trim();
    return postProcess(raw, cp, mode);
  }

  /// Model çıktısını temizler, kişi kurallarını uygular, tarza çevirir.
  DraftResult postProcess(String raw, ContactProfile cp, CommMode mode) {
    var text = raw.replaceAll(RegExp(r'^["“”]+|["“”]+$'), '').trim();
    text = text.replaceFirst(RegExp(r'^(Rıza|Riza|JARVIS|Jarvis|Cevap|Mesaj)\s*:\s*', caseSensitive: false), '');
    text = text.replaceAll(jarvisTag, '').trim();
    String? sticker;
    final sm = RegExp(r'(?:^|\n)\s*Ç[Iİı]KARTMA\s*:\s*(.+)$', caseSensitive: false).firstMatch(text);
    if (sm != null) {
      sticker = sm.group(1)!.trim();
      text = text.substring(0, sm.start).trim();
    }
    if (trFold(text) == 'cevap_yok' || trFold(text) == 'cevap yok') {
      return DraftResult(parts: const [], noReply: true, raw: raw);
    }
    if (mode != CommMode.assistant) text = JarvisPersona.scrubRobotic(text);
    if (mode == CommMode.prime) return DraftResult(parts: [text], raw: raw);

    // Rehberdeki kayıt adını mesajdan çıkar (hitap olarak öğrenilmediyse).
    final usable = cp.usableAddressTerms().map(trFold).toSet();
    final nameWords = cp.displayName.split(RegExp(r'\s+')).where((w) => w.length >= 3);
    for (final w in [cp.displayName, ...nameWords]) {
      if (usable.contains(trFold(w))) continue;
      text = text.replaceAll(RegExp('(^|[\\s,])${RegExp.escape(w)}[’\']?\\w*(?=[\\s,.!?]|\$)', caseSensitive: false), r'$1');
    }
    // Hitabı her mesajda kullanma: öğrenilen hitap oranına göre çıkar.
    String? usedAddress;
    for (final t in cp.usableAddressTerms()) {
      final re = RegExp('(^|[\\s,])${RegExp.escape(t)}(?=[\\s,.!?]|\$)', caseSensitive: false);
      if (re.hasMatch(text)) {
        final rate = cp.style.messageCount == 0 ? 0.3 : cp.style.addressRate;
        if (rnd.nextDouble() > rate * 1.3) {
          text = text.replaceAll(re, r'$1');
        } else {
          usedAddress = t;
        }
      }
    }
    text = text.replaceAll(RegExp(r'\s+([,.!?])'), r'$1').replaceAll(RegExp(r'^[,\s]+'), '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (text.isEmpty && sticker == null) return DraftResult(parts: const [], noReply: true, raw: raw);

    List<String> parts;
    if (mode == CommMode.assistant) {
      parts = text.isEmpty ? const [] : StyleTransformer(seed: rnd.nextInt(1 << 30)).transform(text, cp);
    } else {
      parts = text.isEmpty ? const [] : ['$jarvisTag $text'];
    }
    final opts = sticker == null ? <StickerItem>[] : repo.stickerSuggestions(cp.key, category: _matchCategory(sticker));
    return DraftResult(
      parts: parts,
      stickerCategory: sticker == null ? null : _matchCategory(sticker),
      stickerOptions: opts,
      usedAddress: usedAddress,
      raw: raw,
    );
  }

  static String _matchCategory(String s) {
    final f = trFold(s);
    for (final c in stickerCategories) {
      if (f.contains(trFold(c)) || trFold(c).contains(f)) return c;
    }
    return 'Tepki';
  }
}
