/// Türkçe metin yardımcıları: harf katlama, isim eklerini ayıklama,
/// akrabalık sözcükleri. Saf Dart, test edilebilir.
library;

/// Türkçe büyük/küçük harf duyarlı küçültme + ASCII'ye katlama.
String trFold(String s) {
  final lower = s
      .replaceAll('I', 'ı')
      .replaceAll('İ', 'i')
      .toLowerCase();
  const map = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(map[ch] ?? ch);
  }
  return b.toString();
}

/// Türkçe küçültme (harf katlamadan).
String trLower(String s) => s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

/// Ad sonundaki eki kesme işaretinden ayırır: "Elif'e" → "Elif".
/// Kesme işareti yoksa kelimeyi olduğu gibi döner ([nameStems] ek adayları üretir).
String stripNameSuffix(String word) {
  final w = word.trim();
  final m = RegExp("[’'`´]").firstMatch(w);
  if (m != null) return w.substring(0, m.start);
  return w;
}

const _caseSuffixes = [
  'nın', 'nin', 'nun', 'nün', 'yla', 'yle', 'dan', 'den', 'tan', 'ten',
  'ya', 'ye', 'yı', 'yi', 'yu', 'yü', 'ın', 'in', 'un', 'ün', 'la', 'le',
  'a', 'e', 'ı', 'i', 'u', 'ü',
];

/// Konuşma tanıma kesme işaretini düşürdüğünde ("Elife", "Keremin")
/// olası kökleri döner; en uzun kök önce. Kişi eşleşmesi seçimi yapar.
List<String> nameStems(String word) {
  final w = stripNameSuffix(word);
  final out = <String>[w];
  final low = trLower(w);
  for (final suf in _caseSuffixes) {
    if (low.length - suf.length >= 3 && low.endsWith(suf)) {
      out.add(w.substring(0, w.length - suf.length));
    }
  }
  return out;
}

/// Akrabalık / yakınlık sözcükleri → rehberde aranacak olası etiketler.
const Map<String, List<String>> kinshipWords = {
  'baba': ['baba', 'babam', 'babacim', 'pederim'],
  'anne': ['anne', 'annem', 'annecim', 'validem'],
  'abi': ['abi', 'abim', 'agabey', 'abiciğim'],
  'abla': ['abla', 'ablam'],
  'kardes': ['kardes', 'kardesim'],
  'dede': ['dede', 'dedem'],
  'babaanne': ['babaanne', 'babaannem'],
  'anneanne': ['anneanne', 'anneannem'],
  'teyze': ['teyze', 'teyzem'],
  'dayi': ['dayi', 'dayim'],
  'amca': ['amca', 'amcam'],
  'hala': ['hala', 'halam'],
  'kari': ['karim', 'esim'],
  'koca': ['kocam', 'esim'],
  'sevgili': ['sevgili', 'sevgilim', 'askim', 'hayatim'],
};

/// "babama" → "baba" gibi akrabalık kökünü verir; değilse null.
String? kinshipRoot(String word) {
  final f = trFold(stripNameSuffix(word.trim()));
  const rest = {
    '', 'm', 'ma', 'me', 'mla', 'mle', 'min', 'mi', 'mu', 'mdan', 'mden', 'cim', 'cigim',
    'ya', 'ye', 'a', 'e', 'yi', 'i', 'nin', 'in', 'yla', 'yle', 'la', 'le',
  };
  String? best;
  for (final kin in kinshipWords.keys) {
    if (f.startsWith(kin) && rest.contains(f.substring(kin.length))) {
      if (best == null || kin.length > best.length) best = kin;
    }
  }
  return best;
}
