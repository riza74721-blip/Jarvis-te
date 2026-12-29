/// Madde 78 — DREAM. Telefon uygun olduğunda ve kullanıcının koşulları
/// sağlandığında yapılan arka plan bakımları. Bu sürümde yalnızca uygulama
/// işlemi açıkken çalışır (WorkManager henüz eklenmedi) ve ücretli API
/// kullanmaz: bütün işler cihazda yapılır.
class DreamSettings {
  final bool enabled;
  final int startHour; // dahil
  final int endHour; // hariç; gece yarısını geçebilir
  final bool requireCharging;
  final int minBattery;
  final double maxTempC;
  const DreamSettings({
    this.enabled = false,
    this.startHour = 1,
    this.endHour = 6,
    this.requireCharging = true,
    this.minBattery = 50,
    this.maxTempC = 38,
  });

  Map<String, dynamic> toJson() =>
      {'on': enabled, 's': startHour, 'e': endHour, 'c': requireCharging, 'b': minBattery, 't': maxTempC};
  static DreamSettings fromJson(Object? j) {
    if (j is! Map) return const DreamSettings();
    return DreamSettings(
      enabled: j['on'] == true,
      startHour: (j['s'] as num?)?.toInt() ?? 1,
      endHour: (j['e'] as num?)?.toInt() ?? 6,
      requireCharging: j['c'] != false,
      minBattery: (j['b'] as num?)?.toInt() ?? 50,
      maxTempC: (j['t'] as num?)?.toDouble() ?? 38,
    );
  }

  DreamSettings copyWith({bool? enabled, int? startHour, int? endHour}) => DreamSettings(
      enabled: enabled ?? this.enabled,
      startHour: startHour ?? this.startHour,
      endHour: endHour ?? this.endHour,
      requireCharging: requireCharging,
      minBattery: minBattery,
      maxTempC: maxTempC);
}

class DeviceState {
  final bool charging;
  final int? battery;
  final double? temperatureC;
  const DeviceState({required this.charging, this.battery, this.temperatureC});
}

bool _inWindow(int h, int start, int end) => start <= end ? (h >= start && h < end) : (h >= start || h < end);

/// Çalışmamak için ilk nedeni döndürür; uygunsa null.
String? dreamBlocker(DreamSettings s, DeviceState d, DateTime now, {DateTime? lastRun, bool halted = false}) {
  if (!s.enabled) return 'kapalı';
  if (halted) return 'bütün görevler durduruldu';
  if (!_inWindow(now.hour, s.startHour, s.endHour)) return 'saat aralığı dışında';
  if (lastRun != null && now.difference(lastRun) < const Duration(hours: 20)) return 'bugün zaten çalıştı';
  if (s.requireCharging && !d.charging) return 'şarjda değil';
  if (d.battery != null && d.battery! < s.minBattery) return 'pil düşük';
  if (d.temperatureC != null && d.temperatureC! > s.maxTempC) return 'telefon sıcak';
  return null;
}

/// Bir gece çalışmasının sonuç raporu. Sabah özetinde okunur.
class DreamReport {
  final DateTime at;
  final List<String> lines;
  const DreamReport(this.at, this.lines);
  Map<String, dynamic> toJson() => {'t': at.millisecondsSinceEpoch, 'l': lines};
  static DreamReport? fromJson(Object? j) {
    if (j is! Map || j['t'] is! num) return null;
    return DreamReport(DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt()),
        [for (final l in (j['l'] as List? ?? const [])) '$l']);
  }

  String spoken() => lines.isEmpty ? 'Gece bakımında yapılacak bir şey çıkmadı.' : 'Gece bakımında: ${lines.join(' ')}';
}
