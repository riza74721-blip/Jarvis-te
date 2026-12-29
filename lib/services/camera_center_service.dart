import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/camera_center.dart';
import 'ai_service.dart';

/// Kamera merkezinin ağ tarafı: anlık görüntüyü çeker, istenirse yorumlatır.
/// Görüntü diske yazılmaz; şifre hiçbir kayda düşmez.
class CameraCenterService {
  CameraCenterService._();
  static final CameraCenterService instance = CameraCenterService._();

  Map<String, String> _lastHeaders = const {};

  Future<Uint8List> fetch(CameraSource c) async {
    if (c.isRtsp) {
      throw const CameraFetchError('Bu adres RTSP canlı akışı. Şimdilik yalnızca HTTP anlık görüntü (snapshot) adresiyle bakabiliyorum.');
    }
    if (!c.isSnapshot) throw const CameraFetchError('Adres http:// ya da https:// ile başlamalı.');
    final http.Response r;
    try {
      r = await http.get(Uri.parse(c.url), headers: c.authHeaders).timeout(const Duration(seconds: 10));
    } catch (_) {
      throw CameraFetchError('${c.name} kamerasına ulaşamadım. Telefon aynı ağda mı, kamera açık mı?');
    }
    if (r.statusCode == 401 || r.statusCode == 403) throw CameraFetchError('${c.name} kamerası kullanıcı adı ya da şifreyi kabul etmedi.');
    if (r.statusCode != 200) throw CameraFetchError('${c.name} kamerası ${r.statusCode} hatası verdi.');
    final type = r.headers['content-type'] ?? '';
    if (!type.startsWith('image/') && !_looksLikeImage(r.bodyBytes)) {
      throw CameraFetchError('${c.name} adresi görüntü döndürmedi. Kameranın "snapshot" adresini girmen gerekiyor.');
    }
    _lastHeaders = r.headers;
    return r.bodyBytes;
  }

  static bool _looksLikeImage(Uint8List b) =>
      b.length > 4 && ((b[0] == 0xFF && b[1] == 0xD8) || (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47));

  /// "dükkâna bir bak": tek anlık görüntü + kısa yorum, saatiyle.
  Future<String> look(CameraSource c) async {
    try {
      final img = await fetch(c);
      final at = DateTime.now();
      final ans = await AiService.instance.completeMultimodal(prompt: buildSnapshotPrompt(c.name, at), base64Image: base64Encode(img));
      final hh = '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
      return '${c.name}, $hh anlık görüntü: ${ans.trim()}${isLanCamera(c.url) ? '' : ' ${snapshotAgeNote(_lastHeaders, at)}'}';
    } on CameraFetchError catch (e) {
      return e.message;
    } catch (e) {
      return '${c.name} görüntüsünü yorumlayamadım.';
    }
  }
}

class CameraFetchError implements Exception {
  final String message;
  const CameraFetchError(this.message);
  @override
  String toString() => message;
}
