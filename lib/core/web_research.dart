import 'dart:convert';

/// İnternet araştırması (ATLAS, BUSINESS rakip ve müşteri araştırması).
/// Arama, kullanıcının kendi Brave Search anahtarıyla yapılır; anahtar yoksa
/// JARVIS internette aradığını iddia etmez. Sonuçlar kaynak adresleriyle
/// yazılır; özet yapay zekâ ile ve yalnızca bu sonuçlara dayanarak çıkarılır.

class WebHit {
  final String title;
  final String url;
  final String snippet;
  const WebHit(this.title, this.url, this.snippet);
}

String _clean(String s) => s.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&quot;', '"').replaceAll('&amp;', '&').replaceAll('&#x27;', "'").trim();

/// Brave Search web/search cevabı.
List<WebHit> parseBraveResults(String body) {
  final data = jsonDecode(body);
  final web = data is Map ? data['web'] : null;
  final res = web is Map ? web['results'] : null;
  if (res is! List) return const [];
  final out = <WebHit>[];
  for (final r in res) {
    if (r is! Map) continue;
    final url = '${r['url'] ?? ''}';
    if (!url.startsWith('http')) continue;
    out.add(WebHit(_clean('${r['title'] ?? ''}'), url, _clean('${r['description'] ?? ''}')));
  }
  return out;
}

enum ResearchKind { general, competitors, customers }

/// Arama sorgusu: rakip ve müşteri araştırmasında iş alanı ve şehir eklenir.
String researchQuery(ResearchKind k, String topic, {String? city}) {
  final c = city == null || city.isEmpty ? '' : ' $city';
  switch (k) {
    case ResearchKind.general:
      return topic;
    case ResearchKind.competitors:
      return '$topic$c firmaları fiyat yorum';
    case ResearchKind.customers:
      return '$topic$c ihtiyacı olan işletmeler iletişim';
  }
}

const kResearchSystem =
    'Sen JARVIS\'in araştırma uzmanı ATLAS\'sın. Yalnızca verilen arama sonuçlarına dayan. '
    'Sonuçlarda olmayan bilgiyi ekleme, tahmin edersen "tahmin" de. Her önemli bilginin yanına [1] gibi kaynak numarası koy. '
    'Doğrulanmamış iddiaları "kaynağın iddiası" diye işaretle. Kişilerin özel bilgilerini toplama. Türkçe, kısa yaz.';

String researchPrompt(ResearchKind k, String topic, List<WebHit> hits) {
  final task = switch (k) {
    ResearchKind.general => 'Konu: $topic. 4-6 maddede özetle.',
    ResearchKind.competitors =>
      'Rakip araştırması: $topic. Her rakip için: ad, ne sunuyor, görünen fiyat varsa fiyat, güçlü/zayıf yanı (sonuçlarda görünüyorsa). Sonra Rıza için 2 öneri.',
    ResearchKind.customers =>
      'Potansiyel müşteri araştırması: $topic. İşletme türlerini ve sonuçlarda geçen işletmeleri listele, neden müşteri olabileceklerini yaz. Kişisel telefon ya da kişi adı toplama.',
  };
  final b = StringBuffer('$task\n\nArama sonuçları:\n');
  for (var i = 0; i < hits.length; i++) {
    b.writeln('[${i + 1}] ${hits[i].title}\n${hits[i].url}\n${hits[i].snippet}\n');
  }
  return b.toString();
}

String sourcesBlock(List<WebHit> hits) {
  final b = StringBuffer('\n\nKaynaklar:\n');
  for (var i = 0; i < hits.length; i++) {
    b.writeln('[${i + 1}] ${hits[i].title} — ${hits[i].url}');
  }
  return b.toString();
}

/// Yapay zekâ olmadan: yalnızca başlıklar.
String hitsOnlyText(String topic, List<WebHit> hits) {
  final b = StringBuffer('"$topic" için arama sonuçları (özetlenmedi, yapay zekâ anahtarı yok):\n\n');
  for (var i = 0; i < hits.length; i++) {
    b.writeln('[${i + 1}] ${hits[i].title}\n${hits[i].snippet}\n${hits[i].url}\n');
  }
  return b.toString();
}
