import 'dart:convert';

import 'deep_memory.dart' show MemoryPersistence;

/// Kamera merkezi (Madde 44). Yalnızca kullanıcının kendi eklediği kameralar.
/// Liste (şifreler dahil) cihazda şifreli depoda durur; hiçbir yere yazılmaz.
///
/// Şu an desteklenen: HTTP/HTTPS anlık görüntü adresi (çoğu IP kamera ve
/// NVR'de "snapshot" adresi vardır). RTSP / ONVIF / WebRTC canlı akış henüz
/// yok; böyle bir adres eklenirse bunu açıkça söyler.
class CameraSource {
  final String id;
  final String name;
  final String url;
  final String username;
  final String password;
  const CameraSource({required this.id, required this.name, required this.url, this.username = '', this.password = ''});

  bool get isSnapshot => url.startsWith('http://') || url.startsWith('https://');
  bool get isRtsp => url.startsWith('rtsp://');

  /// Şifre gösterilmeden adres (ekranda gösterim için).
  String get safeUrl {
    final u = Uri.tryParse(url);
    if (u == null) return url;
    return u.replace(userInfo: '').toString();
  }

  Map<String, String> get authHeaders {
    if (username.isEmpty && password.isEmpty) return const {};
    return {'Authorization': 'Basic ${base64Encode(utf8.encode('$username:$password'))}'};
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'url': url, 'username': username, 'password': password};
  factory CameraSource.fromJson(Map<String, dynamic> j) => CameraSource(
        id: j['id'] as String,
        name: j['name'] as String,
        url: j['url'] as String,
        username: (j['username'] ?? '') as String,
        password: (j['password'] ?? '') as String,
      );
}

String _fold(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u')
    .replaceAll('â', 'a')
    .replaceAll('î', 'i')
    .replaceAll('û', 'u')
    .replaceAll(RegExp(r"[^a-z0-9 ]"), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Ad kökü: "dükkâna", "dükkândaki", "atölyenin" → dukkan, atolye.
String cameraNameKey(String s) {
  var f = _fold(s).replaceAll(RegExp(r'\b(kamera|kamerasi|kamerasina|kamerasini|kamerasinda)\b'), '').trim();
  f = f.replaceAll(RegExp(r'(daki|deki|taki|teki|nin|nun|in|un|ya|ye|na|ne|da|de|ta|te|a|e)$'), '');
  return f.trim();
}

enum CameraCmdKind { look, list }

class CameraCmd {
  final CameraCmdKind kind;
  final String? name;
  const CameraCmd(this.kind, {this.name});
}

/// "dükkâna bir bak", "atölye kamerasına bak", "kameraları göster".
CameraCmd? parseCameraCommand(String text) {
  final f = _fold(text).replaceFirst(RegExp(r'^jarvis '), '');
  if (RegExp(r'^(kameralari|kamera merkezini|kameralarimi) (goster|ac)$').hasMatch(f)) return const CameraCmd(CameraCmdKind.list);
  final m = RegExp(r'^(.+?) (kamerasina |kamerasindan )?(bir )?(bak|goz at|kontrol et)( bakalim)?$').firstMatch(f);
  if (m != null) {
    final name = m.group(1)!.trim();
    if (name.split(' ').length <= 3 && !RegExp(r'^(su|bu|buna|suna|etrafa|bana|sana|ekrana)$').hasMatch(name)) {
      return CameraCmd(CameraCmdKind.look, name: name);
    }
  }
  return null;
}

class CameraCenter {
  final MemoryPersistence persistence;
  final List<CameraSource> _items = [];
  CameraCenter({required this.persistence});

  List<CameraSource> get items => List.unmodifiable(_items);

  Future<void> load() async {
    final raw = await persistence.load();
    final list = raw is Map ? raw['cameras'] : raw;
    _items
      ..clear()
      ..addAll(((list as List?) ?? const []).map((e) => CameraSource.fromJson(Map<String, dynamic>.from(e as Map))));
  }

  Future<void> _save() => persistence.save({'cameras': _items.map((c) => c.toJson()).toList()});

  Future<CameraSource> add({required String name, required String url, String username = '', String password = ''}) async {
    final c = CameraSource(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name.trim(), url: url.trim(), username: username, password: password);
    _items.add(c);
    await _save();
    return c;
  }

  Future<void> remove(String id) async {
    _items.removeWhere((c) => c.id == id);
    await _save();
  }

  /// Söylenen ada göre kamera. Eşleşme yoksa null (komut başka modüle kalır).
  CameraSource? find(String spoken) {
    final k = cameraNameKey(spoken);
    if (k.isEmpty) return null;
    for (final c in _items) {
      final ck = cameraNameKey(c.name);
      if (ck == k || (ck.length >= 4 && (k.startsWith(ck) || ck.startsWith(k)))) return c;
    }
    return null;
  }
}

/// Anlık görüntüyü yorumlatırken: arşiv/anlık olduğunu açıkça söylet.
String buildSnapshotPrompt(String cameraName, DateTime takenAt) {
  final hh = '${takenAt.hour.toString().padLeft(2, '0')}:${takenAt.minute.toString().padLeft(2, '0')}';
  return 'Bu, kullanıcının "$cameraName" kamerasından $hh\'de alınan tek bir anlık görüntü (canlı video değil). '
      'Görüntüde gerçekten görünenleri 1-3 kısa Türkçe cümleyle anlat: insan var mı, kapı/ışık durumu, dikkat çeken bir şey. '
      'Kişilerin kim olduğunu söyleme. Net görünmeyen bir şeyi tahmin etme; "net görünmüyor" de.';
}
