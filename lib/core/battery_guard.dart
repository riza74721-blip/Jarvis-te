/// Pil koruması (Aşama 7). İsteğe bağlı arka plan işleri pil azalınca bekler;
/// zorunlu işler (gelen arama duyurusu, hatırlatmalar, sesli komut) etkilenmez.

enum BatteryState { normal, saving }

class BatterySnapshot {
  final int? percent;
  final bool charging;
  final bool systemSaver;
  final double? temperature;
  const BatterySnapshot({this.percent, this.charging = false, this.systemSaver = false, this.temperature});
}

class BatteryPolicy {
  /// Kullanıcı kapatabilir; varsayılan açık.
  final bool enabled;

  /// Bu yüzdenin altında ve şarjda değilken tasarruf başlar.
  final int threshold;
  const BatteryPolicy({this.enabled = true, this.threshold = 20});

  Map<String, dynamic> toJson() => {'on': enabled, 't': threshold};
  factory BatteryPolicy.fromJson(Map? j) =>
      BatteryPolicy(enabled: j?['on'] as bool? ?? true, threshold: (j?['t'] as num?)?.toInt() ?? 20);
}

/// Tasarruf gerekiyor mu? Telefon şarjdaysa hiç gerekmez. Android'in kendi
/// pil tasarrufu açıksa ya da pil 45 °C'yi geçtiyse yüzdeye bakılmaz.
BatteryState decideBattery(BatterySnapshot s, BatteryPolicy p) {
  if (!p.enabled || s.charging) return BatteryState.normal;
  if (s.systemSaver) return BatteryState.saving;
  if ((s.temperature ?? 0) >= 45) return BatteryState.saving;
  final pct = s.percent;
  if (pct != null && pct <= p.threshold) return BatteryState.saving;
  return BatteryState.normal;
}

/// Tasarrufta bekleyen işler (kullanıcıya söylenir).
const pausedWhenSaving = [
  'bilgisayara devamlılık özeti',
  'kendiliğinden öneriler',
  'gece bakımı',
];

String batteryText(BatterySnapshot s, BatteryState st, BatteryPolicy p) {
  final pct = s.percent == null ? 'okunamadı' : '%${s.percent}';
  final b = StringBuffer('Pil $pct${s.charging ? ', şarj oluyor' : ''}.');
  if (s.temperature != null && s.temperature! >= 40) b.write(' Pil sıcaklığı ${s.temperature!.round()} °C, biraz sıcak.');
  if (!p.enabled) {
    b.write(' Pil koruması kapalı.');
  } else if (st == BatteryState.saving) {
    b.write(' Pil koruması devrede: ${pausedWhenSaving.join(', ')} bekliyor. Sesli komutlar ve hatırlatmalar çalışıyor.');
  } else {
    b.write(' Pil koruması açık; pil %${p.threshold} altına inip şarjda değilse arka plan işlerini bekletirim.');
  }
  return b.toString();
}
