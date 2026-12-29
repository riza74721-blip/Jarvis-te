import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// REMOTE PC (Madde 91) ve cihazlar arası devamlılık (Madde 103).
///
/// Bilgisayarda "JARVIS PC yardımcısı" (pc-yardimci/jarvis_pc.py) çalışır.
/// Eşleştirme: yardımcı rastgele 32 baytlık bir anahtar üretir ve QR olarak
/// gösterir; telefon QR'ı okur. Bundan sonra her istek ve cevap AES-256-GCM
/// ile şifrelenir, zaman damgası ve tek kullanımlık kimlikle tekrar
/// saldırısına karşı korunur. Anahtar telefonda şifreli depoda durur.
///
/// Yardımcı yalnızca kullanıcının bilgisayarda kendi yazdığı izinli komut ve
/// uygulamaları çalıştırır; rastgele kabuk komutu kabul etmez.

const kPcProtocol = 'jarvispc1';
final Uint8List _aad = Uint8List.fromList(utf8.encode(kPcProtocol));

class PcPairing {
  final String host;
  final int port;
  final Uint8List key; // 32 bayt
  final String name;
  const PcPairing(this.host, this.port, this.key, this.name);

  Uri get uri => Uri.parse('http://$host:$port/api');

  Map<String, dynamic> toJson() => {'host': host, 'port': port, 'key': base64Url.encode(key), 'name': name};
  factory PcPairing.fromJson(Map<String, dynamic> j) =>
      PcPairing('${j['host']}', (j['port'] as num).toInt(), Uint8List.fromList(base64Url.decode('${j['key']}')), '${j['name']}');
}

/// QR içeriği: jarvispc1|192.168.1.20|8765|<base64url anahtar>|Ofis-PC
PcPairing? parsePairing(String text) {
  final parts = text.trim().split('|');
  if (parts.length < 4 || parts[0] != kPcProtocol) return null;
  final host = parts[1].trim();
  final port = int.tryParse(parts[2].trim());
  if (host.isEmpty || port == null || port <= 0 || port > 65535) return null;
  if (!RegExp(r'^[0-9a-zA-Z.\-:]+$').hasMatch(host)) return null;
  Uint8List key;
  try {
    key = Uint8List.fromList(base64Url.decode(base64Url.normalize(parts[3].trim())));
  } catch (_) {
    return null;
  }
  if (key.length != 32) return null;
  final name = parts.length > 4 && parts[4].trim().isNotEmpty ? parts[4].trim() : 'Bilgisayar';
  return PcPairing(host, port, key, name);
}

Uint8List _gcm(bool encrypt, Uint8List key, Uint8List nonce, Uint8List input) {
  final c = GCMBlockCipher(AESEngine())..init(encrypt, AEADParameters(KeyParameter(key), 128, nonce, _aad));
  return c.process(input);
}

final Random _rnd = Random.secure();
Uint8List randomBytes(int n) => Uint8List.fromList(List<int>.generate(n, (_) => _rnd.nextInt(256)));

/// Düz JSON -> {"v":1,"n":..,"c":..}
String sealEnvelope(Uint8List key, Map<String, dynamic> plain, {Uint8List? nonce}) {
  final n = nonce ?? randomBytes(12);
  final c = _gcm(true, key, n, Uint8List.fromList(utf8.encode(jsonEncode(plain))));
  return jsonEncode({'v': 1, 'n': base64.encode(n), 'c': base64.encode(c)});
}

class PcLinkError implements Exception {
  final String message;
  const PcLinkError(this.message);
  @override
  String toString() => message;
}

/// Zarfı açar. Anahtar yanlışsa ya da içerik değiştirilmişse hata verir.
Map<String, dynamic> openEnvelope(Uint8List key, String body) {
  final Map<String, dynamic> env;
  try {
    env = jsonDecode(body) as Map<String, dynamic>;
  } catch (_) {
    throw const PcLinkError('Bilgisayardan anlaşılmayan cevap geldi.');
  }
  if (env['v'] != 1 || env['n'] is! String || env['c'] is! String) {
    throw PcLinkError(env['error'] is String ? 'Bilgisayar: ${env['error']}' : 'Bilgisayardan anlaşılmayan cevap geldi.');
  }
  try {
    final p = _gcm(false, key, base64.decode(env['n'] as String), base64.decode(env['c'] as String));
    return jsonDecode(utf8.decode(p)) as Map<String, dynamic>;
  } on PcLinkError {
    rethrow;
  } catch (_) {
    throw const PcLinkError('Şifre doğrulanamadı. Eşleştirme eski olabilir; bilgisayardaki QR ile yeniden eşleştir.');
  }
}

/// Ağ katmanı dışarıdan verilir (testte sahte, uygulamada http).
typedef PcTransport = Future<String> Function(Uri uri, String body, Duration timeout);

class PcLinkClient {
  final PcPairing pairing;
  final PcTransport transport;
  final DateTime Function() clock;
  PcLinkClient(this.pairing, this.transport, {DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  Future<Map<String, dynamic>> call(String op, [Map<String, dynamic> args = const {}, Duration timeout = const Duration(seconds: 15)]) async {
    final id = base64Url.encode(randomBytes(9));
    final body = sealEnvelope(pairing.key, {'t': clock().millisecondsSinceEpoch, 'id': id, 'op': op, 'args': args});
    final String res;
    try {
      res = await transport(pairing.uri, body, timeout);
    } on PcLinkError {
      rethrow;
    } catch (_) {
      throw PcLinkError('${pairing.name} bilgisayarına ulaşamadım. Yardımcı program açık mı, telefon aynı ağda mı?');
    }
    final r = openEnvelope(pairing.key, res);
    if (r['re'] != id) throw const PcLinkError('Bilgisayardan gelen cevap bu isteğe ait değil.');
    final t = r['t'];
    if (t is! num || (clock().millisecondsSinceEpoch - t).abs() > 5 * 60 * 1000) {
      throw const PcLinkError('Bilgisayarın saati telefonla çok farklı; cevabı kabul etmedim.');
    }
    if (r['ok'] != true) throw PcLinkError('${r['error'] ?? 'Bilgisayar işlemi yapamadı.'}');
    final result = r['result'];
    return result is Map<String, dynamic> ? result : {'value': result};
  }
}

/// Yardımcının "status" cevabını konuşmaya çevirir.
String pcStatusText(String name, Map<String, dynamic> s) {
  final b = StringBuffer('$name açık');
  final cpu = s['cpu_percent'];
  final ram = s['ram_percent'];
  final disk = s['disk_free_gb'];
  final up = s['uptime_hours'];
  if (cpu is num) b.write(', işlemci yüzde ${cpu.round()}');
  if (ram is num) b.write(', bellek yüzde ${ram.round()}');
  if (disk is num) b.write(', diskte ${disk.round()} GB boş');
  if (up is num) b.write(', ${up.round()} saattir çalışıyor');
  if (cpu is! num && ram is! num) b.write('; işlemci ve bellek bilgisi için bilgisayara psutil kurulmalı');
  b.write('.');
  return b.toString();
}

/// Devamlılık için gönderilen anlık durum. Ham ses yok; yalnızca son metinler.
Map<String, dynamic> handoffSnapshot({required List<Map<String, String>> turns, required List<String> openTasks, required DateTime now}) => {
      'at': now.toIso8601String(),
      'turns': turns.length > 20 ? turns.sublist(turns.length - 20) : turns,
      'tasks': openTasks.take(20).toList(),
    };
