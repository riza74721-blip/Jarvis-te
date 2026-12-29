/// Madde 86 — MULTI-AGENT. Her uzman aynı yapay zekâ modelinin farklı bir
/// görev tanımıyla yaptığı ayrı bir çağrıdır; JARVIS sonuçları birleştirir.
/// Kullanıcıya da böyle söylenir: ayrı programlar değil, ayrı görev bağlamları.
class Specialist {
  final String id;
  final String name;
  final String role;
  final String prompt;
  final List<String> keywords; // ascii katlanmış
  const Specialist(this.id, this.name, this.role, this.prompt, this.keywords);
}

const specialists = <Specialist>[
  Specialist('atlas', 'ATLAS', 'araştırma',
      'Sen ATLAS, araştırmacısın. Konuyu parçalara ayır, bilinenleri ve bilinmeyenleri ayır. İnternete erişimin yok; bunu belirt.',
      ['arastir', 'bilgi', 'nedir', 'kim', 'nerede', 'pazar', 'rakip']),
  Specialist('midas', 'MIDAS', 'finans',
      'Sen MIDAS, finans uzmanısın. Maliyet, gelir, nakit akışı ve geri dönüş açısından bak. Rakam uydurma; tahminse belirt.',
      ['para', 'maliyet', 'gelir', 'kar', 'zarar', 'fiyat', 'butce', 'yatirim', 'kredi', 'borc', 'satis']),
  Specialist('forge', 'FORGE', 'yazılım',
      'Sen FORGE, yazılım mühendisisin. Teknik yapı, araçlar, adımlar ve teknik riskler açısından bak.',
      ['uygulama', 'yazilim', 'kod', 'site', 'web', 'oyun', 'android', 'flutter', 'api', 'sistem']),
  Specialist('nova', 'NOVA', 'kalite kontrol',
      'Sen NOVA, kalite kontrolcüsün. Eksik, hatalı veya test edilmemiş noktaları bul.',
      ['kalite', 'hata', 'test', 'kontrol', 'eksik', 'sorun']),
  Specialist('sentinel', 'SENTINEL', 'güvenlik',
      'Sen SENTINEL, güvenlik uzmanısın. Gizlilik, dolandırıcılık, veri ve hukuki risk açısından bak.',
      ['guvenlik', 'gizlilik', 'sifre', 'dolandir', 'risk', 'hukuk', 'sozlesme', 'izin']),
  Specialist('mira', 'MIRA', 'tasarım',
      'Sen MIRA, tasarımcısın. Kullanıcı deneyimi, görünüş ve marka açısından bak.',
      ['tasarim', 'logo', 'renk', 'gorunum', 'mobilya', 'dekor', 'marka', 'arayuz']),
  Specialist('prime', 'PRIME', 'eleştirel değerlendirme',
      'Sen PRIME, eleştirmensin. Planın en zayıf noktasını açıkça söyle, nezaketen onaylama.',
      ['karar', 'plan', 'mantikli', 'dogru mu', 'elestir', 'zayif']),
  Specialist('oracle', 'ORACLE', 'öngörü ve strateji',
      'Sen ORACLE, stratejistsin. Uzun vadeli sonuçları ve alternatifleri değerlendir. Tahminleri kesin bilgi gibi sunma.',
      ['strateji', 'gelecek', 'uzun vade', 'buyume', 'hedef', 'yil sonra']),
];

/// Göreve uygun 2–3 uzman seçer. PRIME her zaman eleştiri için eklenir.
List<Specialist> pickSpecialists(String folded, {int max = 3}) {
  final scored = <Specialist, int>{};
  for (final s in specialists) {
    final n = s.keywords.where((k) => folded.contains(k)).length;
    if (n > 0 && s.id != 'prime') scored[s] = n;
  }
  final ranked = scored.keys.toList()..sort((a, b) => scored[b]!.compareTo(scored[a]!));
  final out = ranked.take(max - 1).toList();
  if (out.isEmpty) out.add(specialists.firstWhere((s) => s.id == 'atlas'));
  out.add(specialists.firstWhere((s) => s.id == 'prime'));
  return out;
}

Specialist? specialistByName(String folded) {
  for (final s in specialists) {
    if (RegExp('(^| )${s.id}( |\$)').hasMatch(folded)) return s;
  }
  return null;
}

String specialistUserPrompt(Specialist s, String task, String context) => '''
${s.prompt}
${context.isEmpty ? '' : 'Bilinen bağlam:\n$context\n'}
Görev: $task
Türkçe, en fazla 80 kelime, maddeli yaz. Bilmediğini uydurma.''';

String mergePrompt(String task, Map<String, String> results) => '''
Görev: $task
Uzmanların görüşleri:
${results.entries.map((e) => '${e.key}: ${e.value}').join('\n')}
Bunları JARVIS olarak tek, kısa (en fazla 90 kelime), sesli okunacak bir cevapta birleştir. Uzmanlar çelişiyorsa bunu söyle. Madde işareti kullanma.''';
