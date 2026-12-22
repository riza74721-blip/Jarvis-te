import 'package:flutter/services.dart';

/// Service providing direct queries for top installed applications
/// and daily screen time / most used apps via UsageStatsManager.
class AppUsageService {
  AppUsageService._();
  static final AppUsageService instance = AppUsageService._();

  static const MethodChannel _channel = MethodChannel('com.privateagent/accessibility');

  Future<List<Map<String, dynamic>>> getInstalledApps({int limit = 10}) async {
    try {
      final res = await _channel.invokeListMethod<dynamic>('getInstalledApps', {'limit': limit});
      if (res == null) return [];
      return res
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<String> getInstalledAppsSpoken({int limit = 10}) async {
    final apps = await getInstalledApps(limit: limit);
    if (apps.isEmpty) {
      return 'Yüklü uygulama listesine ulaşamadım efendim.';
    }

    final names = apps.map((a) => a['name']?.toString() ?? '').where((n) => n.isNotEmpty).toList();
    if (names.isEmpty) return 'Listelenecek uygulama bulamadım efendim.';

    final joined = names.take(6).join(', ');
    final remaining = names.length > 6 ? ' ve ${names.length - 6} uygulama daha' : '';
    return 'Telefonunda yüklü başlıca uygulamalar: $joined$remaining.';
  }

  Future<bool> hasUsageStatsPermission() async {
    try {
      final res = await _channel.invokeMethod<bool>('hasUsageStatsPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openUsageStatsSettings() async {
    try {
      await _channel.invokeMethod('openUsageStatsSettings');
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getAppUsageStats() async {
    try {
      final res = await _channel.invokeListMethod<dynamic>('getAppUsageStats');
      if (res == null) return [];
      return res
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<String> getTopUsedAppsSpoken() async {
    final hasPerm = await hasUsageStatsPermission();
    if (!hasPerm) {
      await openUsageStatsSettings();
      return 'Ekran süresini incelemem için kullanım erişimi izni gerekiyor efendim. Sistem izin ekranını açtım.';
    }

    final stats = await getAppUsageStats();
    if (stats.isEmpty) {
      return 'Bugün henüz kayda değer bir uygulama kullanımı yok efendim.';
    }

    final top = stats.take(4).map((s) {
      final name = s['name']?.toString() ?? 'Uygulama';
      final minutes = (s['minutes'] as num?)?.toInt();
      final formatted = minutes != null
          ? _trDuration(minutes)
          : (s['formatted']?.toString() ?? '');
      return '$name $formatted';
    }).join(', ');

    return 'Bugün en çok kullandığın uygulamalar: $top.';
  }

  /// Turkish spoken duration, e.g. "1 saat 20 dakika".
  String _trDuration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h > 0 && m > 0) return '$h saat $m dakika';
    if (h > 0) return '$h saat';
    return '$m dakika';
  }
}

