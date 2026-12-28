import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Şifreleme arayüzü. Cihazda Android Keystore (AES-256-GCM, anahtar cihazdan
/// çıkmaz), testlerde bellek içi uygulama kullanılır.
abstract class CommCipher {
  Future<Uint8List> encrypt(Uint8List plain);
  Future<Uint8List> decrypt(Uint8List data);
}

class KeystoreCipher implements CommCipher {
  static const _ch = MethodChannel('com.privateagent/secure');
  @override
  Future<Uint8List> encrypt(Uint8List plain) async =>
      (await _ch.invokeMethod<Uint8List>('encrypt', {'data': plain}))!;
  @override
  Future<Uint8List> decrypt(Uint8List data) async =>
      (await _ch.invokeMethod<Uint8List>('decrypt', {'data': data}))!;
}

/// Yalnızca testler için: baytları ters çevirip işaretler (gerçek şifreleme değil).
class TestCipher implements CommCipher {
  @override
  Future<Uint8List> encrypt(Uint8List plain) async => Uint8List.fromList([0x7a, ...plain.reversed]);
  @override
  Future<Uint8List> decrypt(Uint8List data) async {
    if (data.isEmpty || data.first != 0x7a) throw const FormatException('bozuk veri');
    return Uint8List.fromList(data.sublist(1).reversed.toList());
  }
}

/// Konuşma arşivleri ve profiller için şifreli dosya deposu. Veriler
/// uygulamanın özel klasöründe durur; buluta ya da günlüğe yazılmaz.
class SecureStore {
  final Directory dir;
  final CommCipher cipher;
  SecureStore(this.dir, this.cipher);

  File _f(String name) => File('${dir.path}/${name.replaceAll(RegExp(r'[^\w.-]'), '_')}.enc');

  Future<void> writeJson(String name, Object? value) async {
    await dir.create(recursive: true);
    final enc = await cipher.encrypt(Uint8List.fromList(utf8.encode(jsonEncode(value))));
    final tmp = File('${_f(name).path}.tmp');
    await tmp.writeAsBytes(enc, flush: true);
    await tmp.rename(_f(name).path);
  }

  Future<dynamic> readJson(String name) async {
    final f = _f(name);
    if (!await f.exists()) return null;
    try {
      final plain = await cipher.decrypt(await f.readAsBytes());
      return jsonDecode(utf8.decode(plain));
    } catch (_) {
      return null; // içerik günlüğe yazılmaz
    }
  }

  Future<void> delete(String name) async {
    final f = _f(name);
    if (await f.exists()) await f.delete();
  }

  Future<void> deleteAll() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<int> sizeBytes() async {
    if (!await dir.exists()) return 0;
    var n = 0;
    await for (final e in dir.list()) {
      if (e is File) n += await e.length();
    }
    return n;
  }
}
