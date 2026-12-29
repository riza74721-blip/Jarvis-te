import '../comm/turkish_text.dart';

/// Madde 79 — FORGE. Kod yazma, inceleme, hata ayıklama ve belgeleme yapay
/// zekâ ile yapılır; JARVIS kodu derlemez ya da çalıştırmaz. GitHub'da
/// yalnızca herkese açık depolar, anahtarsız okunur.

enum ForgeTask { write, review, debug, tests, docs, design, buildLog }

const forgeTaskNames = {
  ForgeTask.write: 'kod',
  ForgeTask.review: 'kod incelemesi',
  ForgeTask.debug: 'hata analizi',
  ForgeTask.tests: 'test senaryoları',
  ForgeTask.docs: 'teknik doküman',
  ForgeTask.design: 'tasarım planı',
  ForgeTask.buildLog: 'derleme analizi',
};

const forgeSystem = 'Sen JARVIS içindeki FORGE yazılım uzmanısın. Türkçe açıkla, kodu kod bloğunda ver. '
    'Kodu çalıştırmadın ve derlemedin: bunu varsayma, emin olmadığın yeri belirt. '
    'Uydurma kütüphane, sürüm ya da API adı verme; bilmiyorsan söyle. Gizli anahtarları koda yazma, yer tutucu kullan.';

String forgePrompt(ForgeTask task, String input) => switch (task) {
      ForgeTask.write => 'Şu isteği karşılayan kodu yaz, sonra iki üç cümleyle nasıl çalıştığını anlat:\n$input',
      ForgeTask.review => 'Bu kodu incele. Önce hatalar, sonra güvenlik, sonra okunabilirlik. Her maddede satırı göster ve '
          'düzeltme öner. Sorun yoksa öyle söyle.\n\n$input',
      ForgeTask.debug => 'Bu hatanın muhtemel nedenini ve düzeltme adımlarını yaz. Kesin değilsen olasılıkları sırala.\n\n$input',
      ForgeTask.tests => 'Şunun için test senaryoları yaz: normal durum, sınır değerler, hatalı giriş. Mümkünse test kodu da ver.\n$input',
      ForgeTask.docs => 'Şunun için kısa teknik doküman yaz: amaç, kurulum, kullanım, sınırlar.\n$input',
      ForgeTask.design => 'Şu uygulama, oyun ya da web sitesi için uygulanabilir bir plan çıkar: ekranlar, veri, '
          'teknoloji seçimi ve gerekçesi, ilk sürümün kapsamı, riskler.\n$input',
      ForgeTask.buildLog => 'Bu derleme çıktısındaki asıl hatayı bul, nedenini ve düzeltmeyi yaz. '
          'Uyarıları hatadan ayır.\n\n$input',
    };

/// Komuttan FORGE görevi. Pano ile çalışan görevlerde [usesClipboard] true.
({ForgeTask task, String input, bool usesClipboard})? parseForge(String text) {
  final f = trFold(text);
  final raw = text.trim();
  String after(String sep) {
    final i = raw.indexOf(sep);
    return i < 0 ? '' : raw.substring(i + 1).trim();
  }

  final pano = f.contains('panodaki') || f.contains('kopyaladigim');
  if (RegExp(r'(kodu|kodumu) (incele|gozden gecir|kontrol et)|kod incele').hasMatch(f)) {
    return (task: ForgeTask.review, input: after(':'), usesClipboard: pano || !raw.contains(':'));
  }
  if (RegExp(r'derleme (hatasini|ciktisini|sonucunu|logunu) (analiz et|incele|coz)').hasMatch(f)) {
    return (task: ForgeTask.buildLog, input: after(':'), usesClipboard: !raw.contains(':'));
  }
  if (RegExp(r'(hatayi|hatasini|hata mesajini) (analiz et|coz|incele)').hasMatch(f) && (pano || raw.contains(':'))) {
    return (task: ForgeTask.debug, input: after(':'), usesClipboard: !raw.contains(':'));
  }
  if (!raw.contains(':')) return null;
  final body = after(':');
  if (body.isEmpty) return null;
  if (RegExp(r'^(jarvis )?kod yaz').hasMatch(f)) return (task: ForgeTask.write, input: body, usesClipboard: false);
  if (RegExp(r'^(jarvis )?test (senaryosu|senaryolari) yaz').hasMatch(f)) {
    return (task: ForgeTask.tests, input: body, usesClipboard: false);
  }
  if (RegExp(r'^(jarvis )?(teknik )?(dokuman|dokumantasyon|belge) yaz').hasMatch(f)) {
    return (task: ForgeTask.docs, input: body, usesClipboard: false);
  }
  if (RegExp(r'^(jarvis )?(uygulama|oyun|site|web sitesi) (tasarla|planla)').hasMatch(f)) {
    return (task: ForgeTask.design, input: body, usesClipboard: false);
  }
  return null;
}

/// "github incele flutter/flutter", "github.com/elif/proje deposunu incele".
({String owner, String repo})? parseRepoRef(String text) {
  final f = trFold(text);
  if (!f.contains('github') && !f.contains('depo')) return null;
  final m = RegExp(r'(?:github\.com/)?([a-z0-9][a-z0-9-]{0,38})/([a-z0-9._-]{1,100})', caseSensitive: false)
      .firstMatch(text.replaceAll(RegExp(r'https?://'), ''));
  if (m == null) return null;
  var repo = m.group(2)!.replaceAll(RegExp(r'\.git$'), '');
  repo = repo.replaceAll(RegExp(r"[’'`´].*$"), '');
  if (repo.isEmpty) return null;
  return (owner: m.group(1)!, repo: repo);
}

/// GitHub API cevabından kısa, doğrulanabilir özet (yapay zekâsız).
String repoFacts(Map<String, dynamic> repo, Map<String, dynamic>? languages, Map<String, dynamic>? release) {
  final b = StringBuffer('${repo['full_name']}');
  final desc = repo['description'];
  if (desc is String && desc.isNotEmpty) b.write(': $desc');
  b.write('. ');
  if (repo['archived'] == true) b.write('Depo arşivlenmiş. ');
  b.write('${repo['stargazers_count'] ?? 0} yıldız, ${repo['open_issues_count'] ?? 0} açık konu');
  final pushed = DateTime.tryParse('${repo['pushed_at']}');
  if (pushed != null) b.write(', son değişiklik ${pushed.day}.${pushed.month}.${pushed.year}');
  b.write('. ');
  if (languages != null && languages.isNotEmpty) {
    final total = languages.values.fold<num>(0, (a, v) => a + (v as num));
    final top = languages.entries.toList()..sort((a, b) => (b.value as num).compareTo(a.value as num));
    b.write('Diller: ${top.take(3).map((e) => '${e.key} %${(((e.value as num) / total) * 100).round()}').join(', ')}. ');
  }
  final lic = repo['license'];
  if (lic is Map && lic['spdx_id'] != null) b.write('Lisans: ${lic['spdx_id']}. ');
  if (release != null && release['tag_name'] != null) b.write('Son sürüm: ${release['tag_name']}. ');
  return b.toString().trim();
}
