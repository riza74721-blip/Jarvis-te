import 'package:android_intent_plus/android_intent.dart';
import 'package:installed_apps/app_info.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:url_launcher/url_launcher.dart';
import 'stage4_service.dart';

/// Queries installed apps and launches them by fuzzy name / package match.
class AppLauncherService {
  AppLauncherService._();
  static final AppLauncherService instance = AppLauncherService._();

  List<AppInfo>? _cache;

  static const Map<String, String> _aliasPackages = {
    'play store': 'com.android.vending',
    'playstore': 'com.android.vending',
    'google play': 'com.android.vending',
    'google play store': 'com.android.vending',
    'app store': 'com.android.vending',
    'store': 'com.android.vending',
    'youtube': 'com.google.android.youtube',
    'yt': 'com.google.android.youtube',
    'whatsapp': 'com.whatsapp',
    'instagram': 'com.instagram.android',
    'insta': 'com.instagram.android',
    'chrome': 'com.android.chrome',
    'browser': 'com.android.chrome',
    'settings': 'com.android.settings',
    'maps': 'com.google.android.apps.maps',
    'google maps': 'com.google.android.apps.maps',
    'gmail': 'com.google.android.gm',
    'email': 'com.google.android.gm',
    'photos': 'com.google.android.apps.photos',
    'gallery': 'com.google.android.apps.photos',
    'contacts': 'com.google.android.contacts',
    'messages': 'com.google.android.apps.messaging',
    'sms': 'com.google.android.apps.messaging',
    // Turkish aliases (keys are ASCII-folded, see _trFold)
    'play magaza': 'com.android.vending',
    'play market': 'com.android.vending',
    'uygulama magazasi': 'com.android.vending',
    'magaza': 'com.android.vending',
    'ayarlar': 'com.android.settings',
    'ayar': 'com.android.settings',
    'google harita': 'com.google.android.apps.maps',
    'harita': 'com.google.android.apps.maps',
    'e-posta': 'com.google.android.gm',
    'eposta': 'com.google.android.gm',
    'fotograflar': 'com.google.android.apps.photos',
    'fotograf': 'com.google.android.apps.photos',
    'galeri': 'com.google.android.apps.photos',
    'kisiler': 'com.google.android.contacts',
    'rehber': 'com.google.android.contacts',
    'mesajlar': 'com.google.android.apps.messaging',
    'tarayici': 'com.android.chrome',
  };

  /// Turkish-aware lowercase + ASCII fold used for every name comparison
  /// (İ/I/ı → i, ç → c, ğ → g, ö → o, ş → s, ü → u; strips U+0307).
  static String _trFold(String input) {
    return input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('\u0307', '')
        .replaceAll('ı', 'i')
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .replaceAll('â', 'a')
        .replaceAll('î', 'i')
        .replaceAll('û', 'u');
  }

  /// Name variants to try for Turkish speech such as "WhatsApp'ı",
  /// "kamerayı", "ayarları uygulaması": cut at the apostrophe, drop a
  /// trailing "uygulaması/uygulamasını/app" word, then strip one
  /// accusative suffix (-ı/-i/-u/-ü, -yı/-yi/-yu/-yü).
  static List<String> _nameVariants(String query) {
    final variants = <String>[];
    void add(String v) {
      final t = v.trim();
      if (t.isNotEmpty && !variants.contains(t)) variants.add(t);
    }

    var base = query.trim();
    base = base.replaceAll(
      RegExp(r'\s+(uygulamas[ıi]n[ıi]|uygulamas[ıi]|uygulamay[ıi]|uygulama|app)$',
          caseSensitive: false),
      '',
    );
    final apos = base.indexOf(RegExp(r"['’]"));
    if (apos > 0) {
      add(base.substring(0, apos));
      return variants;
    }
    add(base);

    final words = base.split(RegExp(r'\s+'));
    final last = words.last;
    const vowels = 'aeıioöuüAEIİOÖUÜ';
    String? stripped;
    if (last.length >= 5 &&
        RegExp(r'(yı|yi|yu|yü)$').hasMatch(last) &&
        vowels.contains(last[last.length - 3])) {
      stripped = last.substring(0, last.length - 2);
    } else if (last.length >= 4 &&
        RegExp(r'(ı|i|u|ü)$').hasMatch(last) &&
        !vowels.contains(last[last.length - 2])) {
      stripped = last.substring(0, last.length - 1);
    }
    if (stripped != null) {
      words[words.length - 1] = stripped;
      add(words.join(' '));
    }
    return variants;
  }

  /// All launchable, non-system apps (cached for the process lifetime).
  Future<List<AppInfo>> installedApps({bool forceRefresh = false}) async {
    if (_cache != null && !forceRefresh) return _cache!;
    try {
      _cache = await InstalledApps.getInstalledApps(
        excludeSystemApps: false,
        excludeNonLaunchableApps: true,
        withIcon: false,
      );
    } catch (_) {
      _cache = const [];
    }
    return _cache!;
  }

  /// Best-matching app for a free-text [query]: exact package id, exact
  /// name, "starts with", "contains", then word-overlap scoring.
  Future<AppInfo?> findApp(String query) async {
    final q = _trFold(query.trim());
    if (q.isEmpty) return null;
    final apps = await installedApps();
    if (apps.isEmpty) return null;

    for (final app in apps) {
      if (app.packageName.toLowerCase() == q) return app;
    }
    for (final app in apps) {
      if (_trFold(app.name) == q) return app;
    }
    for (final app in apps) {
      if (_trFold(app.name).startsWith(q)) return app;
    }
    for (final app in apps) {
      if (_trFold(app.name).contains(q) ||
          app.packageName.toLowerCase().contains(q)) {
        return app;
      }
    }

    // Token overlap fallback (handles "google maps" vs "Maps").
    final tokens =
        q.split(RegExp(r'[^a-z0-9]+')).where((t) => t.length > 2).toSet();
    if (tokens.isEmpty) return null;
    AppInfo? best;
    var bestScore = 0;
    for (final app in apps) {
      final name = _trFold(app.name);
      var score = 0;
      for (final t in tokens) {
        if (name.contains(t)) score++;
      }
      if (score > bestScore) {
        bestScore = score;
        best = app;
      }
    }
    return best;
  }

  /// Launches [query] (name or package). Returns a human-readable outcome
  /// message: the app name on success, null on failure.
  /// Turkish forms ("WhatsApp'ı", "kamerayı") are retried as plain names.
  Future<String?> launch(String query) async {
    for (final variant in _nameVariants(query)) {
      final result = await _launchOnce(variant);
      if (result != null) {
        Stage4Service.instance.recordAppOpen(result);
        return result;
      }
    }
    return null;
  }

  Future<String?> _launchOnce(String query) async {
    final q = _trFold(query.trim());

    // Check alias packages first for 100% reliable opening of core apps
    final knownPkg = _aliasPackages[q];
    if (knownPkg != null) {
      try {
        final ok = await InstalledApps.startApp(knownPkg) ?? false;
        if (ok) return q;
      } catch (_) {}
      try {
        final intent = AndroidIntent(
          action: 'android.intent.action.MAIN',
          category: 'android.intent.category.LAUNCHER',
          package: knownPkg,
        );
        await intent.launch();
        return q;
      } catch (_) {}
    }

    for (final entry in _aliasPackages.entries) {
      if (q.contains(entry.key)) {
        try {
          final ok = await InstalledApps.startApp(entry.value) ?? false;
          if (ok) return entry.key;
        } catch (_) {}
        try {
          final intent = AndroidIntent(
            action: 'android.intent.action.MAIN',
            category: 'android.intent.category.LAUNCHER',
            package: entry.value,
          );
          await intent.launch();
          return entry.key;
        } catch (_) {}
      }
    }

    // Direct URL scheme fallbacks for high-frequency targets
    if (q.contains('play store') || q.contains('playstore') || q.contains('google play')) {
      try {
        final ok = await launchUrl(
          Uri.parse('market://search?q=apps'),
          mode: LaunchMode.externalApplication,
        );
        if (ok) return 'Play Store';
      } catch (_) {}
    }

    if (q.contains('youtube') || q.contains('yt')) {
      try {
        final ok = await launchUrl(
          Uri.parse('https://www.youtube.com'),
          mode: LaunchMode.externalApplication,
        );
        if (ok) return 'YouTube';
      } catch (_) {}
    }

    final app = await findApp(query);
    if (app == null) return null;
    try {
      final ok = await InstalledApps.startApp(app.packageName) ?? false;
      return ok ? app.name : null;
    } catch (_) {
      try {
        final intent = AndroidIntent(
          action: 'android.intent.action.MAIN',
          category: 'android.intent.category.LAUNCHER',
          package: app.packageName,
        );
        await intent.launch();
        return app.name;
      } catch (_) {
        return null;
      }
    }
  }
}
