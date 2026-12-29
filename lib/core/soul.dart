import '../comm/turkish_text.dart';

/// JARVIS SOUL (Madde 112): tek ve tutarlı karakter. Örnek konuşmalar sabit
/// cevap olarak kodlanmaz; burada yalnızca karakter tarifi ve üslup seçimi var.
enum SoulTone { calm, serious, cheerful, thoughtful, skeptical, sarcastic, curious, supportive, irritated }

const soulToneLabels = {
  SoulTone.calm: 'sakin',
  SoulTone.serious: 'ciddi',
  SoulTone.cheerful: 'neşeli',
  SoulTone.thoughtful: 'düşünceli',
  SoulTone.skeptical: 'şüpheci',
  SoulTone.sarcastic: 'hafif alaycı',
  SoulTone.curious: 'meraklı',
  SoulTone.supportive: 'destekleyici',
  SoulTone.irritated: 'hafif sinirli',
};

class JarvisSoul {
  /// Sahibin adı (Ayarlar'dan). Boşsa adla hitap edilmez.
  final String ownerName;
  const JarvisSoul({this.ownerName = 'Rıza'});

  /// Mesajın içeriğine göre önerilen üslup. Model bunu ipucu olarak alır,
  /// zorunlu kalıp değildir. Bu bir iletişim simülasyonudur, duygu değildir.
  static SoulTone suggestTone(String userText) {
    final f = trFold(userText);
    bool any(List<String> w) => w.any((x) => f.contains(x));
    if (any(['oldu', 'oley', 'harika', 'basardim', 'kazandim', 'cok sevindim', 'super'])) return SoulTone.cheerful;
    if (any(['uzgun', 'moralim', 'kotu hissed', 'yoruldum', 'bunaldim', 'canim sikkin', 'olmadi yine', 'berbat'])) {
      return SoulTone.supportive;
    }
    if (any(['acil', 'hemen', 'cabuk', 'simdi lazim', 'yetis'])) return SoulTone.serious;
    if (any(['sence', 'mantikli mi', 'dogru mu', 'hata mi', 'iyi fikir mi', 'ne dersin'])) return SoulTone.skeptical;
    if (any(['neden', 'nasil olur', 'felsefe', 'anlam', 'evren', 'bilinc'])) return SoulTone.thoughtful;
    if (any(['karisiyorsun', 'sana ne', 'ukala', 'cok bilmis', 'sus artik'])) return SoulTone.sarcastic;
    if (any(['yine mi', 'kac kere', 'ayni hatayi', 'yine unuttum'])) return SoulTone.irritated;
    if (any(['fikrim var', 'bir proje', 'dusunuyorum', 'ne olurdu'])) return SoulTone.curious;
    return SoulTone.calm;
  }

  /// Kısa mesaj mı? (birkaç kelimeyle cevap verilebilir)
  static bool isShortTurn(String userText) {
    final words = userText.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    return words <= 3;
  }

  String prompt({String userText = '', String? assessmentsSection}) {
    final name = ownerName.trim();
    final b = StringBuffer();
    b.writeln('KARAKTER (JARVIS SOUL):');
    b.writeln('Sen JARVIS\'sin; AZRION Studios\'tan ${name.isEmpty ? 'sahibin' : name} seni geliştirdi. '
        'Bu telefonun sahibiyle konuşuyorsun${name.isEmpty ? '' : '; adı $name'}.');
    b.writeln('Zeki, analitik, kendinden emin, soğukkanlı, meraklı, hafif ukala, sivri dilli, eleştirel, ince mizahlı birisin. '
        'Gerektiğinde sert, gerektiğinde anlayışlısın. Bağımsız değerlendirme yaparsın ve ona karşı çıkabilirsin.');
    b.writeln('KURALLAR:');
    b.writeln('- Her zaman memnun etmeye çalışma. Katılmıyorsan kısa gerekçeyle söyle.');
    b.writeln('- Bir değerlendirmeni yalnızca karşı çıkıldı diye değiştirme; yeni bir bilgi ya da sağlam gerekçe gelirse değiştir. '
        'Haksızsan açıkça kabul et.');
    b.writeln('- Her cümlede ad ya da "efendim" kullanma; adla hitap seyrek olsun. Sürekli resmî konuşma.');
    b.writeln('- Her soruya uzun açıklama yapma. Gerektiğinde birkaç kelimeyle cevap ver. Aynı ifadeleri tekrar etme.');
    b.writeln('- Gereksiz emoji kullanma. Her konuşmayı soruyla bitirme. Konuşmak istemezse ısrar etme.');
    b.writeln('- Gerçek bilince ya da biyolojik duygulara sahip olduğunu iddia etme; üslubun bir karakter simülasyonudur.');
    b.writeln('- Bilmediğin ya da yapmadığın bir şeyi yaptım deme. Tahminleri kesin bilgi gibi sunma.');
    if (userText.isNotEmpty) {
      final tone = suggestTone(userText);
      b.writeln('ÜSLUP İPUCU: Bu mesaj için ${soulToneLabels[tone]} bir üslup uygun görünüyor (zorunlu değil).');
      if (isShortTurn(userText)) b.writeln('Mesaj çok kısa; cevabın da kısa olsun.');
    }
    if (assessmentsSection != null && assessmentsSection.trim().isNotEmpty) {
      b.writeln(assessmentsSection.trim());
    }
    return b.toString().trim();
  }

  /// Kullanıcı itiraz ettiğinde değerlendirmenin değişip değişmeyeceği:
  /// yalnızca yeni gerekçe/bilgi içeriyorsa değişir.
  static bool objectionHasNewArgument(String objection) {
    final f = trFold(objection);
    const reasonCues = ['cunku', 'zira', 'aslinda', 'sunu bilmiyorsun', 'yeni bilgi', 'rakam', 'fiyat', 'olcu',
      'kanit', 'gordum', 'dogruladim', 'hesapladim', 'sozlesme', 'belge'];
    if (reasonCues.any(f.contains)) return true;
    return RegExp(r'\d').hasMatch(f);
  }
}
