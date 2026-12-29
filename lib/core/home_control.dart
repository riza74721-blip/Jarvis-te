import 'atlas.dart' show foldTr;

/// SMART HOME (Madde 84). Home Assistant üzerinden: lamba, priz, klima,
/// televizyon, perde, kilit, alarm, sahne. Matter ve MQTT cihazları Home
/// Assistant'a bağlıysa onlar da buradan görünür.
///
/// Kurallar:
/// - "Açtım" yalnızca Home Assistant işlemi kabul ettiyse söylenir.
/// - Kilit, alarm, garaj ve kapı (güvenlik) her seferinde ayrıca onay ister.
/// - Ad birden fazla cihaza uyuyorsa sorar, tahmin etmez.

class HaEntity {
  final String id; // light.salon
  final String name; // Salon lambası
  final String state; // on / off / locked ...
  final String? deviceClass;
  const HaEntity(this.id, this.name, this.state, {this.deviceClass});
  String get domain => id.split('.').first;

  /// Güvenlik sayılan cihazlar: her işlemde onay.
  bool get isSecurity =>
      domain == 'lock' ||
      domain == 'alarm_control_panel' ||
      (domain == 'cover' && const {'garage', 'door', 'gate'}.contains(deviceClass));
}

/// HA /api/states cevabından listeye.
List<HaEntity> parseHaStates(List<dynamic> data) {
  final out = <HaEntity>[];
  for (final e in data) {
    if (e is! Map) continue;
    final id = '${e['entity_id'] ?? ''}';
    if (!id.contains('.')) continue;
    final attr = e['attributes'];
    final name = attr is Map && attr['friendly_name'] is String ? attr['friendly_name'] as String : id;
    out.add(HaEntity(id, name, '${e['state'] ?? ''}', deviceClass: attr is Map ? attr['device_class'] as String? : null));
  }
  return out;
}

enum HomeAction { on, off, toggle, setTemp, setBrightness, lock, unlock, open, close, scene, status }

class HomeIntent {
  final HomeAction action;
  final String target; // katlanmış hedef sözcükleri
  final double? value;
  const HomeIntent(this.action, this.target, {this.value});
  @override
  String toString() => 'HomeIntent($action, "$target", $value)';
}

/// Cihaz adlarında geçen sözcük -> HA alanı.
const kDeviceNouns = <String, List<String>>{
  'lamba': ['light', 'switch'],
  'isik': ['light', 'switch'],
  'isig': ['light', 'switch'], // ışığı -> isigi
  'avize': ['light'],
  'abajur': ['light'],
  'priz': ['switch'],
  'klima': ['climate'],
  'kombi': ['climate', 'water_heater'],
  'termostat': ['climate'],
  'televizyon': ['media_player'],
  'tv': ['media_player'],
  'perde': ['cover'],
  'panjur': ['cover'],
  'stor': ['cover'],
  'garaj': ['cover'],
  'kilit': ['lock'],
  'alarm': ['alarm_control_panel'],
  'fan': ['fan'],
  'vantilator': ['fan'],
  'sahne': ['scene'],
  'senaryo': ['scene'],
};

/// Komut cümlesinde ev cihazı geçiyor mu (bilinen ad ya da kayıtlı cihaz adı)?
bool mentionsHomeDevice(String text, List<HaEntity> entities) {
  final f = ' ${foldTr(text)} ';
  for (final n in kDeviceNouns.keys) {
    if (RegExp(' $n[a-z]*').hasMatch(f)) return true;
  }
  for (final e in entities) {
    final n = foldTr(e.name);
    if (n.length >= 4 && f.contains(' $n')) return true;
  }
  return false;
}

/// Sözcük köklerini sadeleştirir: "lambasını" -> "lamba", "salondaki" -> "salon".
String _stem(String w) {
  const sufs = [
    'larini', 'lerini', 'larina', 'lerine', 'lari', 'leri', 'lar', 'ler', 'sini', 'sina', 'sine', 'sindeki', 'sindaki',
    'ndaki', 'ndeki', 'daki', 'deki', 'taki', 'teki', 'nin', 'nun', 'nın', 'yi', 'yu', 'ni', 'nu', 'si', 'su', 'yu', 'da', 'de',
    'ta', 'te', 'in', 'un', 'i', 'u', 'a', 'e'
  ];
  for (final s in sufs) {
    if (w.length - s.length >= 3 && w.endsWith(s)) {
      var r = w.substring(0, w.length - s.length);
      // "ışığını" -> isigi -> isig, "mutfağın" -> mutfag; ğ'yi k'ye geri çevir.
      if (r.length >= 4 && (r.endsWith('gi') || r.endsWith('gu'))) r = r.substring(0, r.length - 1);
      if (r.endsWith('g')) r = '${r.substring(0, r.length - 1)}k';
      return r;
    }
  }
  return w;
}

const _actionWords = {
  'ac', 'acar', 'acin', 'yak', 'yakar', 'kapat', 'kapa', 'kapatir', 'sondur', 'kis', 'azalt', 'artir', 'ayarla', 'yap', 'kilitle',
  'kilidi', 'kilidini', 'devreye', 'al', 'devreden', 'cikar', 'calistir', 'baslat', 'durum', 'durumu', 'acik', 'mi', 'misin',
  'lutfen', 'jarvis', 'yuzde', 'derece', 'dereceye', 'kac', 'nedir', 'ne', 'olsun', 'getir', 'indir', 'kaldir', 'ver',
  'bir', 'tum', 'butun', 'hepsini', 'evdeki',
};

HomeIntent? parseHomeIntent(String raw) {
  final f = foldTr(raw);
  final words = f.split(' ');
  bool has(String re) => RegExp('(^| )($re)( |\$)').hasMatch(f);
  final num = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(f);
  final value = num == null ? null : double.tryParse(num.group(1)!.replaceAll(',', '.'));

  HomeAction? a;
  if (has('kilitle|kilitler misin')) {
    a = HomeAction.lock;
  } else if (has('kilidi ac|kilidini ac|kilidi acar misin')) {
    a = HomeAction.unlock;
  } else if (has('sahne|senaryo') && has('calistir|baslat|ac|ac bakalim')) {
    a = HomeAction.scene;
  } else if (value != null && has('derece|dereceye')) {
    a = HomeAction.setTemp;
  } else if (value != null && has('yuzde')) {
    a = HomeAction.setBrightness;
  } else if (has('durum|durumu|acik mi|kapali mi|kac derece')) {
    a = HomeAction.status;
  } else if (has('kapat|kapa|kapatir misin|sondur|indir') ) {
    a = (has('perde|panjur|stor|garaj') && has('indir|kapat|kapa')) ? HomeAction.close : HomeAction.off;
  } else if (has('ac|acar misin|acin|yak|yakar misin|kaldir') || has('devreye al')) {
    a = (has('perde|panjur|stor|garaj') && has('ac|kaldir')) ? HomeAction.open : HomeAction.on;
    if (has('alarm') && has('devreye al|ac')) a = HomeAction.on;
  } else if (has('kis|azalt')) {
    a = HomeAction.setBrightness;
  }
  if (a == null) return null;
  final target = words.where((w) => w.isNotEmpty && !_actionWords.contains(w) && double.tryParse(w) == null).map(_stem).join(' ');
  return HomeIntent(a, target.trim(), value: a == HomeAction.setBrightness && value == null ? 20 : value);
}

class EntityMatch {
  final List<HaEntity> matches;
  const EntityMatch(this.matches);
  bool get none => matches.isEmpty;
  bool get single => matches.length == 1;
}

/// Hedefe uyan cihazlar. Önce ad sözcüklerinin hepsi, sonra cihaz türü + oda.
EntityMatch matchEntities(HomeIntent intent, List<HaEntity> all) {
  final tw = intent.target.split(' ').where((w) => w.length >= 2).toList();
  if (tw.isEmpty) return const EntityMatch([]);
  Set<String>? domains;
  for (final w in tw) {
    for (final e in kDeviceNouns.entries) {
      if (w.startsWith(e.key)) domains = {...?domains, ...e.value};
    }
  }
  if (intent.action == HomeAction.scene) domains = {'scene', 'script'};
  if (intent.action == HomeAction.lock || intent.action == HomeAction.unlock) domains = {'lock'};
  if (intent.action == HomeAction.setTemp) domains = {...?domains, 'climate', 'water_heater'};

  final pool = domains == null ? all : all.where((e) => domains!.contains(e.domain)).toList();
  // Cihaz türü sözcüklerini çıkarıp kalan sözcükler (oda, ad) adla eşleşmeli.
  final rest = tw.where((w) => !kDeviceNouns.keys.any((n) => w.startsWith(n))).toList();
  final scored = <HaEntity>[];
  for (final e in pool) {
    final name = foldTr('${e.name} ${e.id.split('.').last.replaceAll('_', ' ')}');
    final nameWords = name.split(' ').map(_stem).toSet();
    final ok = rest.every((w) => nameWords.any((n) => n.startsWith(w) || w.startsWith(n)));
    if (ok && (rest.isNotEmpty || domains != null)) scored.add(e);
  }
  return EntityMatch(scored);
}

class HaCall {
  final String domain;
  final String service;
  final Map<String, dynamic> data;
  const HaCall(this.domain, this.service, this.data);
}

/// Niyet + cihaz -> Home Assistant servis çağrısı. Uygun değilse null.
HaCall? buildHaCall(HomeIntent i, HaEntity e) {
  final id = {'entity_id': e.id};
  switch (i.action) {
    case HomeAction.on:
      if (e.domain == 'scene' || e.domain == 'script') return HaCall(e.domain, 'turn_on', id);
      if (e.domain == 'alarm_control_panel') return HaCall(e.domain, 'alarm_arm_away', id);
      if (e.domain == 'cover') return HaCall('cover', 'open_cover', id);
      if (e.domain == 'lock') return null;
      return HaCall(e.domain == 'light' || e.domain == 'switch' || e.domain == 'fan' || e.domain == 'climate' || e.domain == 'media_player'
          ? e.domain
          : 'homeassistant', 'turn_on', id);
    case HomeAction.off:
      if (e.domain == 'alarm_control_panel') return HaCall(e.domain, 'alarm_disarm', id);
      if (e.domain == 'cover') return HaCall('cover', 'close_cover', id);
      if (e.domain == 'lock' || e.domain == 'scene') return null;
      return HaCall(e.domain == 'light' || e.domain == 'switch' || e.domain == 'fan' || e.domain == 'climate' || e.domain == 'media_player'
          ? e.domain
          : 'homeassistant', 'turn_off', id);
    case HomeAction.toggle:
      return HaCall('homeassistant', 'toggle', id);
    case HomeAction.setBrightness:
      if (e.domain != 'light') return null;
      return HaCall('light', 'turn_on', {...id, 'brightness_pct': (i.value ?? 20).clamp(1, 100).round()});
    case HomeAction.setTemp:
      if (e.domain != 'climate' && e.domain != 'water_heater') return null;
      final t = i.value;
      if (t == null || t < 5 || t > 35) return null;
      return HaCall(e.domain, 'set_temperature', {...id, 'temperature': t});
    case HomeAction.lock:
      return e.domain == 'lock' ? HaCall('lock', 'lock', id) : null;
    case HomeAction.unlock:
      return e.domain == 'lock' ? HaCall('lock', 'unlock', id) : null;
    case HomeAction.open:
      return e.domain == 'cover' ? HaCall('cover', 'open_cover', id) : null;
    case HomeAction.close:
      return e.domain == 'cover' ? HaCall('cover', 'close_cover', id) : null;
    case HomeAction.scene:
      return (e.domain == 'scene' || e.domain == 'script') ? HaCall(e.domain, 'turn_on', id) : null;
    case HomeAction.status:
      return null;
  }
}

/// Başarılı işlemden sonra söylenecek söz.
String doneText(HomeIntent i, HaEntity e) {
  switch (i.action) {
    case HomeAction.on:
      return e.domain == 'alarm_control_panel' ? '${e.name} devrede.' : '${e.name} açıldı.';
    case HomeAction.off:
      return e.domain == 'alarm_control_panel' ? '${e.name} devreden çıktı.' : '${e.name} kapandı.';
    case HomeAction.toggle:
      return '${e.name} durumu değişti.';
    case HomeAction.setBrightness:
      return '${e.name} yüzde ${(i.value ?? 20).round()}.';
    case HomeAction.setTemp:
      return '${e.name} ${i.value!.round()} dereceye ayarlandı.';
    case HomeAction.lock:
      return '${e.name} kilitlendi.';
    case HomeAction.unlock:
      return '${e.name} kilidi açıldı.';
    case HomeAction.open:
      return '${e.name} açılıyor.';
    case HomeAction.close:
      return '${e.name} kapanıyor.';
    case HomeAction.scene:
      return '${e.name} çalıştı.';
    case HomeAction.status:
      return '';
  }
}

String stateText(HaEntity e) {
  const m = {
    'on': 'açık', 'off': 'kapalı', 'locked': 'kilitli', 'unlocked': 'kilidi açık', 'open': 'açık', 'closed': 'kapalı',
    'unavailable': 'ulaşılamıyor', 'unknown': 'bilinmiyor', 'armed_away': 'devrede', 'armed_home': 'evde modunda devrede',
    'disarmed': 'devre dışı', 'heat': 'ısıtıyor', 'cool': 'soğutuyor', 'playing': 'oynatıyor', 'idle': 'boşta',
  };
  return '${e.name}: ${m[e.state] ?? e.state}';
}
