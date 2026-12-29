// Gerçek PC yardımcısıyla (pc-yardimci/jarvis_pc.py) uçtan uca deneme.
// Yalnızca JARVIS_PC_LIVE ortam değişkeni eşleştirme satırını içeriyorsa çalışır;
// normal test koşusunda ve CI'da atlanır.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:private_agent/core/pc_link.dart';

void main() {
  final line = Platform.environment['JARVIS_PC_LIVE'];
  test('telefon istemcisi gerçek PC yardımcısıyla konuşur', () async {
    final p0 = parsePairing(line!)!;
    final p = PcPairing('127.0.0.1', p0.port, p0.key, p0.name);
    Future<String> transport(Uri uri, String body, Duration t) async {
      final r = await http.post(uri, body: body).timeout(t);
      if (r.statusCode != 200) throw PcLinkError('HTTP ${r.statusCode}');
      return r.body;
    }

    final c = PcLinkClient(p, transport);
    final ping = await c.call('ping');
    expect(ping['name'], isNotEmpty);
    final cmds = await c.call('commands');
    expect((cmds['komutlar'] as List), contains('selam'));
    final job = await c.call('run', {'name': 'selam'});
    Map<String, dynamic> st = {};
    for (var i = 0; i < 20; i++) {
      st = await c.call('job', {'id': job['job']});
      if (st['done'] == true) break;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    expect(st['done'], isTrue);
    expect(st['tail'].toString(), contains('merhaba-jarvis'));
    // İzin listesinde olmayan komut reddedilmeli.
    await expectLater(c.call('run', {'name': 'rm -rf /'}), throwsA(isA<PcLinkError>()));
    final put = await c.call('handoff_put', {'snapshot': {'at': 'deneme', 'turns': [{'role': 'user', 'text': 'merhaba'}]}});
    expect(put['stored'], isTrue);
    // Yanlış anahtarla istek kabul edilmemeli.
    final bad = PcLinkClient(PcPairing('127.0.0.1', p.port, Uint8List.fromList(List<int>.filled(32, 7)), 'x'), transport);
    await expectLater(bad.call('ping'), throwsA(isA<PcLinkError>()));
  }, skip: line == null ? 'JARVIS_PC_LIVE yok' : false);
}
