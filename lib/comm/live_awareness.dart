import '../models/screen_node.dart';
import 'turkish_text.dart';

/// JARVIS LIVE ayarları. Varsayılan olarak her şey KAPALI; kullanıcı açar.
class LiveSettings {
  bool enabled;
  /// Kendiliğinden konuşma (yalnızca gerçekten bir şey tespit edildiğinde).
  bool spontaneous;
  /// Kendiliğinden yorumlar arası en az süre.
  int cooldownMinutes;
  /// Saatte en fazla kaç kendiliğinden analiz.
  int maxPerHour;
  /// Sessiz saatler (ör. 23 → 8). Bu aralıkta kendiliğinden konuşmaz.
  int quietStartHour;
  int quietEndHour;
  /// Kullanıcının hariç tuttuğu uygulamalar.
  Set<String> excluded;

  LiveSettings({
    this.enabled = false,
    this.spontaneous = false,
    this.cooldownMinutes = 10,
    this.maxPerHour = 4,
    this.quietStartHour = 23,
    this.quietEndHour = 8,
    Set<String>? excluded,
  }) : excluded = excluded ?? {};

  Map<String, dynamic> toJson() => {
        'enabled': enabled, 'spontaneous': spontaneous, 'cooldown': cooldownMinutes, 'maxPerHour': maxPerHour,
        'qs': quietStartHour, 'qe': quietEndHour, 'excluded': excluded.toList(),
      };
  static LiveSettings fromJson(Map<String, dynamic>? j) => LiveSettings(
        enabled: j?['enabled'] == true,
        spontaneous: j?['spontaneous'] == true,
        cooldownMinutes: (j?['cooldown'] as num?)?.toInt() ?? 10,
        maxPerHour: (j?['maxPerHour'] as num?)?.toInt() ?? 4,
        quietStartHour: (j?['qs'] as num?)?.toInt() ?? 23,
        quietEndHour: (j?['qe'] as num?)?.toInt() ?? 8,
        excluded: ((j?['excluded'] as List?) ?? []).map((e) => '$e').toSet(),
      );

  bool inQuietHours(DateTime t) {
    final h = t.hour;
    if (quietStartHour == quietEndHour) return false;
    return quietStartHour < quietEndHour
        ? (h >= quietStartHour && h < quietEndHour)
        : (h >= quietStartHour || h < quietEndHour);
  }
}

/// Gerçek sayaçlar (uydurma yüzde yok).
class LiveMetrics {
  int screenEvents = 0;
  int analyses = 0;
  int aiCalls = 0;
  int spokenRemarks = 0;
  int skippedSensitive = 0;
  int skippedCooldown = 0;
  int skippedSilenced = 0;
  int estimatedTokens = 0;
  DateTime? since;

  void reset(DateTime now) {
    screenEvents = analyses = aiCalls = spokenRemarks = 0;
    skippedSensitive = skippedCooldown = skippedSilenced = estimatedTokens = 0;
    since = now;
  }
}

/// Hassas ekran tespiti: bankacılık, şifre alanı, tek kullanımlık kod,
/// kart numarası, gizli sekme, kilit ekranı, kullanıcı hariç tuttukları.
class SensitiveDetector {
  static const _pkgWords = [
    'bank', 'banka', 'akbank', 'garanti', 'isbank', 'isbankasi', 'ziraat', 'yapikredi', 'finansbank', 'qnb',
    'denizbank', 'vakif', 'halkbank', 'enpara', 'papara', 'ininal', 'paypal', 'wallet', 'cuzdan', 'kuveytturk',
    'albaraka', 'teb.', 'ing.', 'hsbc', 'odeabank', 'fibabanka', 'sekerbank', 'turkiyefinans', 'param',
    'authenticator', 'authy', '1password', 'bitwarden', 'keepass', 'lastpass', 'dashlane', 'passwords',
    'binance', 'btcturk', 'paribu', 'coinbase', 'e-devlet', 'edevlet', 'turkiye.gov',
  ];

  static bool _luhn(String digits) {
    var sum = 0;
    var alt = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var d = digits.codeUnitAt(i) - 48;
      if (alt) {
        d *= 2;
        if (d > 9) d -= 9;
      }
      sum += d;
      alt = !alt;
    }
    return sum % 10 == 0;
  }

  /// Hassassa nedenini döndürür, değilse null.
  static String? check(String package, List<ScreenNode> nodes, {Set<String> excluded = const {}}) {
    final p = package.toLowerCase();
    if (excluded.contains(package)) return 'hariç tutulan uygulama';
    if (p == 'com.android.systemui' && nodes.any((n) => n.viewId.contains('keyguard'))) return 'kilit ekranı';
    if (_pkgWords.any(p.contains)) return 'banka/ödeme/şifre uygulaması';
    for (final n in nodes) {
      if (n.isPassword) return 'şifre alanı';
    }
    final text = nodes.map((n) => '${n.text} ${n.contentDescription}').join(' ');
    final f = trFold(text);
    if (RegExp(r'(dogrulama kodu|tek kullanimlik|onay kodu|guvenlik kodu|sifreniz|verification code|one.time|\botp\b|2fa)').hasMatch(f)) {
      return 'doğrulama kodu';
    }
    if (RegExp(r'(gizli sekme|incognito|private tab|gizli mod)').hasMatch(f)) return 'gizli sekme';
    for (final m in RegExp(r'(?:\d[ -]?){13,19}').allMatches(text)) {
      final d = m.group(0)!.replaceAll(RegExp(r'[^0-9]'), '');
      if (d.length >= 13 && d.length <= 19 && _luhn(d)) return 'kart numarası';
    }
    if (RegExp(r'\bTR\d{2}[ ]?(?:\d{4}[ ]?){5}\d{2}\b').hasMatch(text.toUpperCase())) return 'IBAN';
    return null;
  }
}

enum LiveDecision { analyze, skipDisabled, skipSensitive, skipCooldown, skipSilenced, skipPaused, skipQuiet, skipNoise }

/// Olay güdümlü karar: her ekran değişikliğinde değil, yalnızca anlamlı
/// değişikliklerde ve sınırlar içinde analiz eder (pil ve maliyet için).
class LiveBrain {
  final LiveSettings settings;
  final LiveMetrics metrics = LiveMetrics();
  final DateTime Function() now;
  DateTime? silencedUntil;
  DateTime? pausedUntil;
  DateTime? _lastAnalysis;
  final List<DateTime> _recent = [];
  String _lastPackage = '';

  LiveBrain(this.settings, {DateTime Function()? now}) : now = now ?? DateTime.now;

  bool get silenced => silencedUntil != null && now().isBefore(silencedUntil!);
  bool get paused => pausedUntil != null && now().isBefore(pausedUntil!);

  void silence(Duration d) => silencedUntil = now().add(d);
  void unsilence() => silencedUntil = null;
  void pause(Duration d) => pausedUntil = now().add(d);
  void resume() => pausedUntil = null;

  /// Kendiliğinden analiz yapılsın mı? (Açık komutlar bu kontrolden geçmez.)
  LiveDecision onScreen(String package, List<ScreenNode> nodes, {required bool appChanged}) {
    metrics.screenEvents++;
    if (!settings.enabled) return LiveDecision.skipDisabled;
    if (paused) return LiveDecision.skipPaused;
    if (SensitiveDetector.check(package, nodes, excluded: settings.excluded) != null) {
      metrics.skippedSensitive++;
      return LiveDecision.skipSensitive;
    }
    if (!settings.spontaneous) return LiveDecision.skipDisabled;
    if (silenced) {
      metrics.skippedSilenced++;
      return LiveDecision.skipSilenced;
    }
    if (settings.inQuietHours(now())) return LiveDecision.skipQuiet;
    // Yalnızca uygulama değişimi anlamlı sayılır; aynı ekranın kaydırılması değil.
    if (!appChanged && package == _lastPackage) return LiveDecision.skipNoise;
    _lastPackage = package;
    final t = now();
    if (_lastAnalysis != null && t.difference(_lastAnalysis!) < Duration(minutes: settings.cooldownMinutes)) {
      metrics.skippedCooldown++;
      return LiveDecision.skipCooldown;
    }
    _recent.removeWhere((x) => t.difference(x) > const Duration(hours: 1));
    if (_recent.length >= settings.maxPerHour) {
      metrics.skippedCooldown++;
      return LiveDecision.skipCooldown;
    }
    _lastAnalysis = t;
    _recent.add(t);
    metrics.analyses++;
    return LiveDecision.analyze;
  }

  /// Ekrandaki metni AI için hazırlar. Şifre alanları hiç alınmaz.
  static String screenText(List<ScreenNode> nodes, {int max = 2500}) {
    final b = StringBuffer();
    final seen = <String>{};
    for (final n in nodes) {
      if (n.isPassword) continue;
      final t = (n.text.isNotEmpty ? n.text : n.contentDescription).trim();
      if (t.isEmpty || !seen.add(t)) continue;
      b.writeln(t);
      if (b.length > max) break;
    }
    final s = b.toString();
    return s.length > max ? s.substring(0, max) : s;
  }

  /// Model cevabı "SESSİZ" ise konuşulmaz (gerçek tespit yoksa susar).
  static bool worthSaying(String reply) {
    final f = trFold(reply).trim();
    return f.isNotEmpty && !f.startsWith('sessiz') && f != 'yok' && !f.contains('kayda deger bir sey yok');
  }
}

/// LIVE sesli komutları.
enum LiveCommand { whatDoYouSee, followMe, lookAtScreen, giveOpinion, beQuiet, pause30, excludeThisApp, stopAll, talkToMe }

LiveCommand? parseLiveCommand(String input) {
  final f = trFold(input).replaceAll(RegExp(r'[.!?,]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (RegExp(r'^(jarvis )?(sus biraz|biraz sus|sessiz kal|sessiz ol|konusma artik|bir sus)$').hasMatch(f)) return LiveCommand.beQuiet;
  if (RegExp(r'(su an|simdi|ekranda) ne (goruyorsun|var)|neye bakiyorum|ne goruyorsun').hasMatch(f)) return LiveCommand.whatDoYouSee;
  if (RegExp(r'^(jarvis )?beni takip et$|ekrani takip et|canli takibi ac|live(i)? ac').hasMatch(f)) return LiveCommand.followMe;
  if (RegExp(r'ekrana bak|buna bak|ekrandakine bak').hasMatch(f)) return LiveCommand.lookAtScreen;
  if (RegExp(r'fikrini soyle|ne dusunuyorsun bu|bu konuda ne dusunuyorsun|yorumun ne').hasMatch(f)) return LiveCommand.giveOpinion;
  if (RegExp(r'30 dakika duraklat|yarim saat duraklat|takibi duraklat').hasMatch(f)) return LiveCommand.pause30;
  if (RegExp(r'bu uygulamayi haric tut|bu uygulamaya bakma').hasMatch(f)) return LiveCommand.excludeThisApp;
  if (RegExp(r'tum takibi durdur|takibi (kapat|durdur)|ekran takibini (kapat|durdur)|live(i)? kapat').hasMatch(f)) return LiveCommand.stopAll;
  if (RegExp(r'^(jarvis )?benimle konus$').hasMatch(f)) return LiveCommand.talkToMe;
  return null;
}
