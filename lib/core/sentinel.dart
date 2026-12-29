import '../comm/turkish_text.dart';

/// Madde 80 — SENTINEL: şüpheli bağlantı, dolandırıcılık mesajı, sahte ödeme
/// talebi, cihaz riskleri ve izin değerlendirmesi.
///
/// Bütün kararlar cihazda, açıklanabilir kurallarla verilir. Hiçbir bağlantı
/// açılmaz, hiçbir mesaj bir sunucuya gönderilmez. Sonuç bir TAHMİNDİR:
/// "güvenli görünüyor" demek "güvenli" demek değildir ve öyle söylenir.

enum Risk { low, medium, high }

const riskLabels = {Risk.low: 'düşük', Risk.medium: 'orta', Risk.high: 'yüksek'};

class Finding {
  final Risk risk;
  final String text;
  const Finding(this.risk, this.text);
}

class Verdict {
  final Risk risk;
  final List<Finding> findings;
  const Verdict(this.risk, this.findings);

  static Verdict of(List<Finding> f) {
    var r = Risk.low;
    var mediums = 0;
    for (final x in f) {
      if (x.risk == Risk.high) r = Risk.high;
      if (x.risk == Risk.medium) mediums++;
    }
    if (r != Risk.high && mediums > 0) r = mediums >= 3 ? Risk.high : Risk.medium;
    return Verdict(r, f);
  }
}

// ---------------------------------------------------------------- bağlantılar

/// Sık taklit edilen kurumların resmi alan adları (küçük, elle bakılan liste).
/// Liste dışı her alan "sahte" değildir; yalnızca isim benzerliği aranır.
const officialDomains = <String, List<String>>{
  'e-devlet': ['turkiye.gov.tr'],
  'edevlet': ['turkiye.gov.tr'],
  'turkiye.gov': ['turkiye.gov.tr'],
  'ziraat': ['ziraatbank.com.tr', 'ziraat.com.tr'],
  'garanti': ['garantibbva.com.tr', 'garanti.com.tr'],
  'akbank': ['akbank.com'],
  'isbank': ['isbank.com.tr'],
  'yapikredi': ['yapikredi.com.tr'],
  'halkbank': ['halkbank.com.tr'],
  'vakifbank': ['vakifbank.com.tr'],
  'qnb': ['qnb.com.tr'],
  'enpara': ['enpara.com'],
  'papara': ['papara.com'],
  'ptt': ['ptt.gov.tr', 'pttavm.com', 'pttkargo.com.tr'],
  'yurtici': ['yurticikargo.com'],
  'aras': ['araskargo.com.tr'],
  'mng': ['mngkargo.com.tr'],
  'trendyol': ['trendyol.com'],
  'hepsiburada': ['hepsiburada.com'],
  'sahibinden': ['sahibinden.com'],
  'n11': ['n11.com'],
  'getir': ['getir.com'],
  'turkcell': ['turkcell.com.tr'],
  'vodafone': ['vodafone.com.tr', 'vodafone.com'],
  'turktelekom': ['turktelekom.com.tr'],
  'netflix': ['netflix.com'],
  'paypal': ['paypal.com'],
  'apple': ['apple.com', 'icloud.com'],
  'google': ['google.com', 'google.com.tr', 'youtube.com', 'goo.gl', 'g.co'],
  'instagram': ['instagram.com'],
  'whatsapp': ['whatsapp.com', 'wa.me', 'whatsapp.net'],
  'facebook': ['facebook.com', 'fb.com', 'fb.me'],
  'microsoft': ['microsoft.com', 'live.com', 'office.com', 'outlook.com'],
  'amazon': ['amazon.com', 'amazon.com.tr'],
};

const _shorteners = {
  'bit.ly', 'tinyurl.com', 't.co', 'cutt.ly', 'shorturl.at', 'is.gd', 'rebrand.ly', 't.ly', 'ow.ly', 'rb.gy', 'tiny.cc',
  'shorte.st', 'adf.ly', 'bl.ink', 'buff.ly', 'lnkd.in', 's.id', 'v.gd', 'qrco.de',
};

const _riskyTlds = {'zip', 'mov', 'xyz', 'top', 'click', 'tk', 'ml', 'ga', 'cf', 'gq', 'cfd', 'sbs', 'rest', 'icu', 'buzz', 'cam', 'monster'};

/// İki parçalı kamu/ticari son ekler (com.tr gibi): kayıtlı alan bir üstündedir.
const _secondLevel = {'com.tr', 'gov.tr', 'org.tr', 'net.tr', 'edu.tr', 'bel.tr', 'k12.tr', 'gen.tr', 'av.tr', 'co.uk', 'com.au'};

final _urlRe = RegExp(r'''(https?://[^\s<>"']+|www\.[^\s<>"']+|\b[a-z0-9][a-z0-9.-]*\.[a-z]{2,}(?:/[^\s<>"']*)?)''', caseSensitive: false);

/// Metindeki bağlantıları sırasıyla çıkarır (en fazla [max]).
List<String> extractLinks(String text, {int max = 5}) {
  final out = <String>[];
  for (final m in _urlRe.allMatches(text)) {
    var u = m.group(0)!.replaceAll(RegExp(r'[).,;:!?]+$'), '');
    // "saat 10.30" ya da "1.5" gibi sayılar bağlantı değildir.
    if (RegExp(r'^[\d.]+$').hasMatch(u)) continue;
    final host = _hostOf(u);
    if (host == null || !host.contains('.')) continue;
    final tld = host.split('.').last;
    if (RegExp(r'^\d+$').hasMatch(tld) && !_isIp(host)) continue;
    if (!out.contains(u)) out.add(u);
    if (out.length >= max) break;
  }
  return out;
}

bool _isIp(String h) => RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(h);

String? _hostOf(String url) {
  var u = url.trim();
  if (!RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false).hasMatch(u)) u = 'http://$u';
  final uri = Uri.tryParse(u);
  if (uri == null || uri.host.isEmpty) return null;
  return uri.host.toLowerCase();
}

/// Kayıtlı alan adı: "giris.ziraatbank.com.tr" → "ziraatbank.com.tr".
String registrableDomain(String host) {
  final parts = host.split('.');
  if (parts.length <= 2) return host;
  final last2 = parts.sublist(parts.length - 2).join('.');
  if (_secondLevel.contains(last2) && parts.length >= 3) return parts.sublist(parts.length - 3).join('.');
  return last2;
}

const _brandSuffixes = {'', 'kargo', 'bank', 'banka', 'bankasi', 'giris', 'destek', 'tr', 'online', 'guvenlik', 'iade', 'odeme', 'mobil', 'sube'};

/// Tanıdık bir kurum adı alan adında ayrı bir parça olarak geçiyor mu?
/// "karasu.com" içinde "aras" aranmaz; "aras-kargo-iade.com" yakalanır.
bool _nameMatches(String key, String host, String flat) {
  if (key.contains('.')) return flat.contains(key.replaceAll('.', ''));
  final k = key.replaceAll('-', '');
  for (final tok in host.split(RegExp(r'[.\-]'))) {
    if (tok == k) return true;
    if (tok.startsWith(k) && (k.length >= 6 || _brandSuffixes.contains(tok.substring(k.length)))) return true;
  }
  // "e-devlet" gibi tireli adlar parçalara bölünür.
  return key.contains('-') && flat.contains(k);
}

/// Bir bağlantıyı açmadan, yalnızca yazılışına bakarak değerlendirir.
Verdict checkLink(String url) {
  final f = <Finding>[];
  final raw = url.trim();
  final sch = RegExp(r'^(javascript|data|intent|file|content):', caseSensitive: false).firstMatch(raw);
  if (sch != null) {
    return Verdict(Risk.high, [Finding(Risk.high, 'Bu bir web adresi değil, çalıştırılabilir bir bağlantı (${sch.group(1)!.toLowerCase()}:). Açma.')]);
  }
  final hasScheme = RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false).hasMatch(raw);
  final uri = Uri.tryParse(hasScheme ? raw : 'http://$raw');
  if (uri == null || uri.host.isEmpty) {
    return const Verdict(Risk.medium, [Finding(Risk.medium, 'Bağlantıyı çözümleyemedim; açmamanı öneririm.')]);
  }
  final host = uri.host.toLowerCase();
  final reg = registrableDomain(host);
  final scheme = hasScheme ? uri.scheme.toLowerCase() : '';

  if (raw.contains('@') && RegExp(r'^[a-z]+://[^/]*@', caseSensitive: false).hasMatch(raw)) {
    f.add(const Finding(Risk.high, 'Adresin içinde "@" var: tarayıcı @ işaretinden sonraki siteye gider, baştaki isim aldatmaca olabilir.'));
  }
  if (_isIp(host)) f.add(const Finding(Risk.high, 'Alan adı yerine çıplak IP adresi kullanılmış; bankalar ve kurumlar böyle bağlantı göndermez.'));
  if (host.contains('xn--')) {
    f.add(const Finding(Risk.high, 'Alan adında farklı alfabeden harfler var (punycode). Tanıdık bir siteyi taklit ediyor olabilir.'));
  }
  if (scheme == 'http') f.add(const Finding(Risk.medium, 'Bağlantı şifresiz (http). Bu sayfaya şifre ya da kart bilgisi girme.'));
  if (_shorteners.contains(reg) || _shorteners.contains(host)) {
    f.add(const Finding(Risk.medium, 'Kısaltılmış bağlantı: gerçek hedefi görünmüyor. Kimden geldiğinden emin değilsen açma.'));
  }
  final tld = host.split('.').last;
  if (_riskyTlds.contains(tld)) f.add(Finding(Risk.medium, '".$tld" uzantısı dolandırıcılıkta sık kullanılıyor.'));
  if (host.split('.').length >= 5) f.add(const Finding(Risk.medium, 'Çok sayıda alt alan adı var; gerçek site adı sona saklanmış olabilir.'));
  if ('-'.allMatches(reg).length >= 2) f.add(const Finding(Risk.medium, 'Alan adında çok sayıda tire var; sahte sitelerde sık görülür.'));

  // Taklit: tanıdık bir ad geçiyor ama kayıtlı alan resmi değil.
  final flat = host.replaceAll('-', '').replaceAll('.', '');
  final pathFlat = trFold(uri.path).replaceAll(RegExp(r'[^a-z0-9]'), '');
  for (final e in officialDomains.entries) {
    final key = e.key.replaceAll('-', '').replaceAll('.', '');
    final official = e.value.any((d) => reg == d || host == d || host.endsWith('.$d'));
    if (official) {
      f.add(Finding(Risk.low, 'Alan adı ${e.value.first} ile eşleşiyor.'));
      break;
    }
    if (_nameMatches(e.key, host, flat)) {
      f.add(Finding(Risk.high, '"${e.key}" adı geçiyor ama site resmi adres değil ($reg). Resmi adres: ${e.value.first}.'));
      break;
    }
    if (key.length >= 5 && pathFlat.contains(key) && !official) {
      f.add(Finding(Risk.medium, 'Sayfa yolunda "${e.key}" geçiyor ama site $reg. Kurum sayfası gibi görünmeye çalışıyor olabilir.'));
      break;
    }
  }
  if (RegExp(r'(login|giris|dogrula|verify|guncelle|update|secure|hesap|odeme|iade|kargo)', caseSensitive: false).hasMatch(trFold('$host${uri.path}')) &&
      !f.any((x) => x.text.startsWith('Alan adı') && x.risk == Risk.low)) {
    f.add(const Finding(Risk.medium, 'Adreste "giriş, doğrula, ödeme, iade" gibi kelimeler var; sahte sayfalarda sık görülür.'));
  }
  return Verdict.of(f);
}

// ---------------------------------------------------------------- mesajlar

class _Signal {
  final RegExp re;
  final Risk risk;
  final String text;
  _Signal(String pattern, this.risk, this.text) : re = RegExp(pattern);
}

final _signals = <_Signal>[
  _Signal(r'(dogrulama|onay|sms|tek kullanimlik) ?(kod|sifre)|kodu (bize |bana )?(ilet|gonder|soyle|paylas)|sifreni(zi)? (gir|paylas|gonder)',
      Risk.high, 'Doğrulama kodu ya da şifre istiyor. Bankalar, kargo ve kurumlar bunu asla istemez.'),
  _Signal(r'kart (bilgi|numara)|cvv|son kullanma tarih|kartinizin (bilgi|numara)', Risk.high, 'Kart bilgisi istiyor.'),
  _Signal(r'(yeni|guncel) iban|iban(imiz|im)? (degisti|guncellendi)|hesap numara(miz|m)? degisti|odemeyi (bu|asagidaki) hesaba',
      Risk.high, 'Ödeme hesabının değiştiğini söylüyor. Sahte ödeme talebinin en yaygın işareti budur; telefonla, bildiğin numaradan doğrula.'),
  _Signal(r'yanlislikla (para )?(gonderdim|yatirdim|attim)|fazla (para )?(gonderdim|yatirdim|odedim)|(geri|iade) (gonder|yatir|et)',
      Risk.high, '"Yanlışlıkla para gönderdim, geri yolla" kalıbı var. Önce kendi banka uygulamandan paranın gerçekten gelip gelmediğine bak.'),
  _Signal(r'masak|savci|savcilik|emniyet mudurlugu|jandarma|teror(e|un)? finans|kara para', Risk.high,
      'Kendini savcı, polis ya da MASAK gibi tanıtıyor. Kurumlar mesajla ya da telefonla para veya bilgi istemez.'),
  _Signal(r'kazandiniz|kazandin|odul(unuz)?|hediye ?ceki|cekilis|bedava|ucretsiz (hediye|iphone|telefon)', Risk.medium,
      'Ödül ya da hediye vaat ediyor.'),
  _Signal(r'hemen|acil|son (gun|saat|firsat)|24 saat|48 saat|bugun icinde|derhal|aksi (halde|takdirde)', Risk.medium, 'Acele ettiriyor.'),
  _Signal(r'hesabiniz (kapatil|askiya|bloke|kilitlen|dondurul)|hatlariniz? (kapatil|kesil)|islem(iniz)? durduruldu', Risk.medium,
      'Hesabının ya da hattının kapatılacağını söyleyerek korkutuyor.'),
  _Signal(r'kargo(nuz)?.*(teslim edilemedi|bekliyor|gumruk)|gumruk (ucret|vergi)|adres(inizi)? (dogrula|guncelle)', Risk.medium,
      'Kargo ya da gümrük bahanesi var; sahte kargo mesajları çok yaygın.'),
  _Signal(r'vergi borcu|trafik cezasi|icra|hac(i|iz)|e-?devlet.*(borc|ceza)', Risk.medium, 'Borç, ceza ya da icra ile korkutuyor.'),
  _Signal(r'(para|ucret|odeme|kapora|depozito|on odeme).*(gonder|yatir|at)|iban', Risk.medium, 'Para gönderilmesini istiyor ya da IBAN içeriyor.'),
  _Signal(r'kripto|bitcoin|usdt|yatirim(a)? (getiri|kazanc)|garanti(li)? kazanc|gunluk (yuzde|%) ?\d+', Risk.medium,
      'Kolay ya da garantili kazanç vaat ediyor.'),
  _Signal(r'kimseye (soyleme|soylemeyin)|gizli tut|aranizda kalsin', Risk.medium, 'Kimseye söylememeni istiyor.'),
  _Signal(r'apk|uygulamayi (indir|yukle)|bu dosyayi (ac|yukle)|uzaktan (erisim|baglanti)|anydesk|teamviewer', Risk.high,
      'Bir uygulama ya da uzaktan erişim programı kurdurmaya çalışıyor. Bu, telefonunu ele geçirmenin yoludur.'),
];

/// Bir mesajı (SMS, WhatsApp, e-posta metni) dolandırıcılık işaretleri için tarar.
/// Mesaj hiçbir yere gönderilmez ve kayda yazılmaz.
Verdict analyzeMessage(String text) {
  final f = trFold(text).replaceAll(RegExp(r'\s+'), ' ');
  final out = <Finding>[];
  for (final s in _signals) {
    if (s.re.hasMatch(f)) out.add(Finding(s.risk, s.text));
  }
  // Para isteği + acele birlikteyse tek başına orta riskten yükseğe çıkar.
  final wantsMoney = out.any((x) => x.text.startsWith('Para gönderilmesini'));
  final rushes = out.any((x) => x.text.startsWith('Acele'));
  if (wantsMoney && rushes) out.add(const Finding(Risk.high, 'Hem para istiyor hem acele ettiriyor.'));
  for (final l in extractLinks(text, max: 3)) {
    final v = checkLink(l);
    if (v.risk == Risk.low) continue;
    out.add(Finding(v.risk, 'Bağlantı ($l): ${v.findings.firstWhere((x) => x.risk != Risk.low).text}'));
  }
  return Verdict.of(out);
}

/// Sesle okunabilecek kısa sonuç. "Kesin değil" uyarısı her zaman eklenir.
String verdictText(Verdict v, {required String what}) {
  final bad = v.findings.where((x) => x.risk != Risk.low).toList()
    ..sort((a, b) => b.risk.index.compareTo(a.risk.index));
  if (bad.isEmpty) {
    final ok = v.findings.where((x) => x.risk == Risk.low).map((x) => x.text).join(' ');
    return '$what için belirgin bir tehlike işareti görmedim. ${ok.isEmpty ? '' : '$ok '}'
        'Bu bir tahmin, güvenli olduğunu garanti etmez.';
  }
  final head = switch (v.risk) {
    Risk.high => '$what dolandırıcılık olabilir, risk yüksek.',
    Risk.medium => '$what için dikkat: risk orta.',
    Risk.low => '$what için küçük bir işaret var.',
  };
  final reasons = bad.take(3).map((x) => x.text).join(' ');
  final advice = v.risk == Risk.high
      ? ' Bağlantıyı açma, kod ya da para gönderme. Kurumu bildiğin numaradan kendin ara.'
      : ' Emin olmadan bağlantıyı açma ve bilgi verme.';
  return '$head $reasons$advice Bu bir tahmin, kesin hüküm değil.';
}

// ---------------------------------------------------------------- cihaz

/// Cihazdan okunan bilgilerle güvenlik raporu. [info] native "info" çıktısıdır.
List<Finding> deviceFindings(Map<String, dynamic> info, DateTime now) {
  final out = <Finding>[];
  final patch = DateTime.tryParse('${info['securityPatch'] ?? ''}');
  if (patch == null) {
    out.add(const Finding(Risk.medium, 'Güvenlik yaması tarihini okuyamadım.'));
  } else {
    final days = now.difference(patch).inDays;
    final date = '${patch.day}.${patch.month}.${patch.year}';
    if (days > 180) {
      out.add(Finding(Risk.high, 'Son güvenlik yaması $date, yani ${days ~/ 30} ay önce. Ayarlar > Yazılım güncelleme kısmına bak.'));
    } else if (days > 90) {
      out.add(Finding(Risk.medium, 'Son güvenlik yaması $date (${days ~/ 30} ay önce). Yeni güncelleme var mı bakmanı öneririm.'));
    } else {
      out.add(Finding(Risk.low, 'Güvenlik yaması güncel görünüyor ($date).'));
    }
  }
  if (info['deviceSecure'] == false) {
    out.add(const Finding(Risk.high, 'Telefonda ekran kilidi yok. Kaybolursa her şeye erişilebilir.'));
  } else if (info['deviceSecure'] == true) {
    out.add(const Finding(Risk.low, 'Ekran kilidi açık.'));
  }
  if (info['adbEnabled'] == true) {
    out.add(const Finding(Risk.medium, 'USB hata ayıklama açık. Kullanmıyorsan Geliştirici seçeneklerinden kapat.'));
  } else if (info['devOptions'] == true) {
    out.add(const Finding(Risk.low, 'Geliştirici seçenekleri açık ama USB hata ayıklama kapalı.'));
  }
  final sdk = info['sdk'];
  if (sdk is int && sdk < 31) out.add(Finding(Risk.medium, 'Android sürümü eski (API $sdk); yeni güvenlik önlemlerinin bir kısmı yok.'));
  return out;
}

/// İzinlerin Türkçe adı ve hassasiyeti.
const permissionInfo = <String, (String, Risk)>{
  'android.permission.RECORD_AUDIO': ('Mikrofon', Risk.medium),
  'android.permission.CAMERA': ('Kamera', Risk.medium),
  'android.permission.ACCESS_FINE_LOCATION': ('Kesin konum', Risk.medium),
  'android.permission.ACCESS_COARSE_LOCATION': ('Yaklaşık konum', Risk.low),
  'android.permission.ACCESS_BACKGROUND_LOCATION': ('Arka planda konum', Risk.high),
  'android.permission.READ_CONTACTS': ('Kişiler', Risk.medium),
  'android.permission.WRITE_CONTACTS': ('Kişileri değiştirme', Risk.medium),
  'android.permission.READ_SMS': ('SMS okuma', Risk.high),
  'android.permission.SEND_SMS': ('SMS gönderme', Risk.high),
  'android.permission.RECEIVE_SMS': ('SMS alma', Risk.medium),
  'android.permission.READ_CALL_LOG': ('Arama kayıtları', Risk.high),
  'android.permission.CALL_PHONE': ('Arama yapma', Risk.medium),
  'android.permission.READ_PHONE_STATE': ('Telefon durumu', Risk.low),
  'android.permission.ANSWER_PHONE_CALLS': ('Aramaları cevaplama', Risk.medium),
  'android.permission.READ_CALENDAR': ('Takvim', Risk.low),
  'android.permission.WRITE_CALENDAR': ('Takvime yazma', Risk.low),
  'android.permission.READ_MEDIA_IMAGES': ('Fotoğraflar', Risk.medium),
  'android.permission.READ_MEDIA_VIDEO': ('Videolar', Risk.medium),
  'android.permission.READ_EXTERNAL_STORAGE': ('Dosyalar', Risk.medium),
  'android.permission.POST_NOTIFICATIONS': ('Bildirim gösterme', Risk.low),
  'android.permission.BLUETOOTH_CONNECT': ('Bluetooth bağlantısı', Risk.low),
  'android.permission.BODY_SENSORS': ('Vücut sensörleri', Risk.medium),
};

/// JARVIS'in kendi izinlerinin değerlendirmesi. Başka uygulamaların izinleri
/// Android tarafından gizlenir; burada yalnızca JARVIS anlatılır.
List<Finding> permissionFindings(Map<String, dynamic> perms) {
  final out = <Finding>[];
  final granted = (perms['granted'] as List? ?? const []).map((e) => '$e').toSet();
  final named = <String>[];
  final strong = <String>[];
  for (final e in permissionInfo.entries) {
    if (!granted.contains(e.key)) continue;
    (e.value.$2 == Risk.high ? strong : named).add(e.value.$1);
  }
  if (perms['accessibility'] == true) {
    strong.add('Erişilebilirlik (ekranı okuyup dokunabilir)');
  }
  if (perms['notificationListener'] == true) strong.add('Bildirim erişimi (gelen mesajları görür)');
  if (perms['overlay'] == true) named.add('Diğer uygulamaların üstünde gösterme');
  if (strong.isNotEmpty) {
    out.add(Finding(Risk.medium, 'Güçlü izinler: ${strong.join(', ')}. Kullanmadığın özelliğin iznini Android ayarlarından kapatabilirsin.'));
  }
  if (named.isNotEmpty) out.add(Finding(Risk.low, 'Diğer izinler: ${named.join(', ')}.'));
  if (strong.isEmpty && named.isEmpty) out.add(const Finding(Risk.low, 'JARVIS\'e henüz hassas bir izin verilmemiş.'));
  return out;
}
