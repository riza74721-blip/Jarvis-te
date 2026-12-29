import '../comm/turkish_text.dart';
import 'battery_guard.dart';
import 'identity.dart';
import 'offline_core.dart';
import 'sentinel.dart';

/// Aşama 7: SENTINEL (80), IDENTITY (90), OFFLINE CORE (87) ve pil koruması.

enum Stage7Screen { none, security, identity }

class Stage7Reply {
  final String speak;
  final Stage7Screen screen;
  final String? detail;
  const Stage7Reply(this.speak, {this.screen = Stage7Screen.none, this.detail});
}

abstract class Stage7Port {
  DateTime now();
  Future<String?> clipboard();

  /// Cihazdan okunan bilgiler (yama tarihi, ekran kilidi, pil, RAM, ağ). Okunamazsa null.
  Future<Map<String, dynamic>?> deviceInfo();
  Future<Map<String, dynamic>?> permissions();
  IdentityGuard get identity;
  BatteryPolicy get battery;
  set battery(BatteryPolicy p);
  void save();
}

class Stage7Router {
  final Stage7Port port;
  Stage7Router(this.port);

  static String _clean(String t) => trFold(t).replaceAll(RegExp(r'[!?…;"]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  Future<Stage7Reply?> handle(String text) async {
    final f = _clean(text).replaceFirst(RegExp(r'^jarvis '), '');
    if (f.isEmpty) return null;
    return await _pinSpoken(f) ??
        await _message(text, f) ??
        await _link(text, f) ??
        await _security(f) ??
        _identity(f) ??
        await _offline(f) ??
        await _battery(f) ??
        _calc(text, f);
  }

  // ------------------------------------------------------------ IDENTITY

  /// PIN sesle söylenmez: duyulabilir ve konuşma kaydına girebilir.
  Future<Stage7Reply?> _pinSpoken(String f) async {
    if (RegExp(r'\b(pin(im)?|sifrem|parolam)\b.{0,20}\d{4,}').hasMatch(f)) {
      return const Stage7Reply('PIN\'i sesle söyleme; yanındakiler duyabilir. Kimlik ekranını açtım, oradan klavyeyle gir.',
          screen: Stage7Screen.identity);
    }
    return null;
  }

  Stage7Reply? _identity(String f) {
    if (!RegExp(r'kimlik dogrulama|kimlik korumasi|pin (kodu )?(belirle|olustur|ayarla|degistir|koy)|parmak izi(yle)? (onay|koruma)|'
            r'kritik islem(ler)? (icin )?(onay|koruma)')
        .hasMatch(f)) {
      return null;
    }
    final g = port.identity;
    if (RegExp(r'kapat|kaldir|iptal').hasMatch(f)) {
      return const Stage7Reply('Korumayı kapatmak bir güvenlik değişikliği; sesle kapatmıyorum. '
          'Kimlik ekranını açtım, oradan kimliğini doğrulayarak kapatabilirsin.', screen: Stage7Screen.identity);
    }
    final now = g.enabled ? 'Şu an açık: ${identityModeLabels[g.mode]}.' : 'Şu an kapalı.';
    return Stage7Reply('Kimlik ekranını açtım. $now Açıksa para, satın alma, kalıcı silme ve güvenlik işlemlerinde '
        '"evet"e ek olarak parmak izi, ekran kilidi ya da PIN isterim. Sesin tek başına yetmez.',
        screen: Stage7Screen.identity);
  }

  // ------------------------------------------------------------ SENTINEL

  static final _checkWord = RegExp(r'guvenli mi|guvenilir mi|tehlikeli mi|sahte mi|dolandirici(lik)? mi|kontrol et|incele|'
      r'acsam mi|acayim mi|tiklasam mi|virus var mi');

  Future<Stage7Reply?> _message(String raw, String f) async {
    final fromClip = RegExp(r'panodaki|kopyaladigim').hasMatch(f);
    final isMsg = RegExp(r'\b(mesaj|sms|yazi|metin|e-?posta|mail)\w*\b').hasMatch(f) &&
        (_checkWord.hasMatch(f) || RegExp(r'dolandiricilik').hasMatch(f));
    final isClipLink = fromClip && RegExp(r'baglanti|link').hasMatch(f);
    if (!(isMsg || (fromClip && _checkWord.hasMatch(f)) || RegExp(r'^dolandiricilik kontrol').hasMatch(f))) return null;
    String? body;
    final i = raw.indexOf(':');
    if (!fromClip && i > 0 && raw.substring(i + 1).trim().length > 3) body = raw.substring(i + 1).trim();
    body ??= (await port.clipboard())?.trim();
    if (body == null || body.isEmpty) {
      return const Stage7Reply('Panoda bir şey yok. Şüphelendiğin mesajı kopyala, sonra "panodaki mesajı kontrol et" de.');
    }
    if (isClipLink) {
      final links = extractLinks(body, max: 1);
      if (links.isEmpty) return const Stage7Reply('Panoda bir bağlantı bulamadım.');
      return Stage7Reply(verdictText(checkLink(links.first), what: 'Bu bağlantı'), detail: links.first);
    }
    // Mesaj içeriği kayda yazılmaz; yalnızca sonuç söylenir.
    return Stage7Reply(verdictText(analyzeMessage(body), what: 'Bu mesaj'));
  }

  Future<Stage7Reply?> _link(String raw, String f) async {
    if (!RegExp(r'baglanti|link|adres|site').hasMatch(f) && extractLinks(raw).isEmpty) return null;
    if (!_checkWord.hasMatch(f)) return null;
    final links = extractLinks(raw, max: 1);
    if (links.isEmpty) {
      if (!RegExp(r'baglanti|link').hasMatch(f)) return null;
      final clip = await port.clipboard();
      final cl = clip == null ? const <String>[] : extractLinks(clip, max: 1);
      if (cl.isEmpty) {
        return const Stage7Reply('Hangi bağlantı? Bağlantıyı kopyala ve "panodaki bağlantıyı kontrol et" de, '
            'ya da "bu bağlantı güvenli mi: adres" diye yaz.');
      }
      return Stage7Reply(verdictText(checkLink(cl.first), what: 'Panodaki bağlantı'), detail: cl.first);
    }
    return Stage7Reply(verdictText(checkLink(links.first), what: 'Bu bağlantı'), detail: links.first);
  }

  Future<Stage7Reply?> _security(String f) async {
    final status = RegExp(r'guvenlik (durumu|kontrolu|taramasi|raporu)|telefonum guvenli mi|cihaz(im)? guvenli mi|cihaz guvenligi|sentinel')
        .hasMatch(f);
    final patch = RegExp(r'guvenlik (guncellemesi|yamasi)').hasMatch(f);
    final perms = RegExp(r'izinleri(mi|ni)? (kontrol|incele|goster|degerlendir)|uygulama izinleri|hangi izinler(im)? var|izin(lerimi)? kontrol')
        .hasMatch(f);
    if (!status && !patch && !perms) return null;
    final info = await port.deviceInfo();
    if (patch && !status) {
      if (info == null) return const Stage7Reply('Telefonun güvenlik bilgilerini okuyamadım.');
      final f0 = deviceFindings(info, port.now()).first;
      return Stage7Reply(f0.text);
    }
    if (perms && !status) {
      final p = await port.permissions();
      if (p == null) return const Stage7Reply('İzinleri okuyamadım.');
      return Stage7Reply(permissionFindings(p).map((e) => e.text).join(' '), screen: Stage7Screen.security);
    }
    final perm = await port.permissions();
    final findings = <Finding>[
      if (info != null) ...deviceFindings(info, port.now()),
      if (perm != null) ...permissionFindings(perm),
    ];
    if (findings.isEmpty) return const Stage7Reply('Güvenlik bilgilerini okuyamadım.');
    final bad = findings.where((e) => e.risk != Risk.low).toList()..sort((a, b) => b.risk.index.compareTo(a.risk.index));
    final idOn = port.identity.enabled;
    final head = bad.isEmpty ? 'Belirgin bir güvenlik sorunu görmedim.' : '${bad.length} konuya bakmanı öneririm.';
    final body = (bad.isEmpty ? findings.take(2) : bad.take(3)).map((e) => e.text).join(' ');
    return Stage7Reply('$head $body${idOn ? '' : ' Kritik işlemler için kimlik koruması kapalı; açmak istersen "kimlik doğrulama" de.'}',
        screen: Stage7Screen.security);
  }

  // ------------------------------------------------------------ OFFLINE CORE

  Future<Stage7Reply?> _offline(String f) async {
    final cap = RegExp(r'(internetsiz|internet yokken|internet olmadan|cevrimdisi|offline).{0,30}(ne|neler|hangi|calis|yapabil)').hasMatch(f) ||
        RegExp(r'^(internet var mi|internet baglantim var mi|cevrimici miyim)').hasMatch(f);
    final model = RegExp(r'yerel model|cihaz ici model|hangi model(i)? (kaldirir|calistirir)|ram durumu|bellek durumu|telefonun kapasitesi')
        .hasMatch(f);
    if (!cap && !model) return null;
    final info = await port.deviceInfo();
    if (model) {
      final ram = info?['totalRam'];
      final cores = info?['cores'];
      if (ram is! int || cores is! int) return const Stage7Reply('RAM bilgisini okuyamadım.');
      final avail = info?['availRam'];
      final a = avail is int ? ' Şu an boşta yaklaşık ${(avail / (1 << 30)).toStringAsFixed(1).replaceAll('.', ',')} GB var.' : '';
      return Stage7Reply('${adviseLocalModel(totalRamBytes: ram, cores: cores).text}$a '
          'Uygulamada henüz gömülü bir dil modeli yok; internetsiz komutlar kurallı çalışır.');
    }
    final online = info?['validated'] == true || info?['online'] == true;
    if (RegExp(r'^(internet var mi|internet baglantim var mi|cevrimici miyim)').hasMatch(f)) {
      if (info == null) return const Stage7Reply('Ağ durumunu okuyamadım.');
      return Stage7Reply(info['validated'] == true
          ? 'İnternet var.'
          : (info['online'] == true ? 'Bir ağa bağlısın ama internete çıkış doğrulanmadı.' : 'İnternet yok. ${offlineSummary(online: false)}'));
    }
    return Stage7Reply(offlineSummary(online: online));
  }

  /// İnternet yokken sohbet cevabı yerine söylenecek dürüst metin.
  static String offlineFallback() => 'İnternet bağlantısı yok, bu soruyu şu an cevaplayamam. ${offlineSummary(online: false)}';

  // ------------------------------------------------------------ pil

  Future<Stage7Reply?> _battery(String f) async {
    final ask = RegExp(r'^(pil|sarj|batarya)( durumu| kac| yuzde kac| ne durumda)?$|pil(im)? (ne kadar|kac)|sarj(im)? (ne kadar|kac)').hasMatch(f);
    final toggle = RegExp(r'pil (korumasi|tasarrufu)n?[iu]? (ac|kapat|aktif|devre disi)').firstMatch(f);
    final setT = RegExp(r'pil korumasi(ni)? yuzde (\d{1,2})').firstMatch(f);
    if (!ask && toggle == null && setT == null && !RegExp(r'^pil (korumasi|tasarrufu)( durumu)?$').hasMatch(f)) return null;
    var p = port.battery;
    if (setT != null) {
      final t = int.parse(setT.group(2)!).clamp(5, 50);
      p = port.battery = BatteryPolicy(enabled: true, threshold: t);
      port.save();
    } else if (toggle != null) {
      final on = !RegExp(r'kapat|devre disi').hasMatch(toggle.group(0)!);
      p = port.battery = BatteryPolicy(enabled: on, threshold: p.threshold);
      port.save();
      if (!on) return const Stage7Reply('Pil korumasını kapattım. Arka plan işleri pil azalsa da çalışmaya devam eder.');
    }
    final info = await port.deviceInfo();
    final snap = BatterySnapshot(
      percent: (info?['battery'] as num?)?.toInt(),
      charging: info?['charging'] == true,
      systemSaver: info?['powerSave'] == true,
      temperature: (info?['batteryTemp'] as num?)?.toDouble(),
    );
    return Stage7Reply(batteryText(snap, decideBattery(snap, p), p));
  }

  // ------------------------------------------------------------ hesap

  Stage7Reply? _calc(String raw, String f) {
    final asks = RegExp(r'^(hesapla|hesap yap)\b|kac eder|kac yapar|neye esit').hasMatch(f) ||
        RegExp(r'^\s*[\d.,]+\s*(arti|eksi|carpi|bolu|kere|[+\-*/x×÷])\s*[\d.,]+').hasMatch(f) ||
        RegExp(r"yuzde\s+[\d.,]+\s*'?[a-z]*\s+[\d.,]+|[\d.,]+\s*'?[a-z]*\s+yuzde\s+[\d.,]+|karekok").hasMatch(f);
    if (!asks) return null;
    final r = calculate(raw);
    if (r == null) {
      return RegExp(r'^(hesapla|hesap yap)\b').hasMatch(f) && RegExp(r'\d').hasMatch(f)
          ? const Stage7Reply('Bu işlemi anlayamadım. "12 artı 5 çarpı 3" ya da "200\'ün yüzde 18\'i" gibi söyle.')
          : null;
    }
    return Stage7Reply('Sonuç ${formatNumber(r.value)}.');
  }
}
