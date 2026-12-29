import 'package:flutter/material.dart';

import '../../core/atlas.dart';
import '../../services/settings_service.dart';
import '../../services/stage6_service.dart';
import 'pc_pair_screen.dart';

/// Aşama 6: bağlı cihazlar (Home Assistant, bilgisayar) ve ATLAS ayarları.
/// Anahtarlar telefonda şifreli saklanır; kaynak koda yazılmaz.
class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});
  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  final s6 = Stage6Service.instance;
  late final haUrl = TextEditingController(text: SettingsService.instance.homeAssistantUrl);
  late final haToken = TextEditingController(text: SettingsService.instance.homeAssistantToken);
  late final brave = TextEditingController(text: s6.braveKey);
  late final ais = TextEditingController(text: s6.aisKey);
  late final feeds = TextEditingController(text: s6.feeds.map((f) => '${f.name} | ${f.url}').join('\n'));
  String? haResult;
  String? pcResult;
  List<String> pcCommands = const [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    s6.addListener(_refresh);
  }

  @override
  void dispose() {
    s6.removeListener(_refresh);
    for (final c in [haUrl, haToken, brave, ais, feeds]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _busy(Future<void> Function() f) async {
    setState(() => busy = true);
    try {
      await f();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _saveHa() => _busy(() async {
        final st = SettingsService.instance;
        await st.setHomeAssistantUrl(haUrl.text.trim());
        await st.setHomeAssistantToken(haToken.text.trim());
        final list = await s6.haStates();
        haResult = list == null
            ? (s6.lastHaError ?? 'Bağlanılamadı.')
            : '${list.length} cihaz bulundu: ${list.take(12).map((e) => e.name).join(', ')}${list.length > 12 ? '…' : ''}';
      });

  Future<void> _savePc() => _busy(() async {
        pcResult = await s6.ping();
        pcCommands = await s6.pcCommandNames();
      });

  Future<void> _saveKeys() => _busy(() async {
        await s6.setBraveKey(brave.text);
        await s6.setAisKey(ais.text);
        final list = <NewsFeed>[];
        for (final line in feeds.text.split('\n')) {
          final parts = line.split('|');
          final url = parts.last.trim();
          if (!url.startsWith('https://') && !url.startsWith('http://')) continue;
          list.add(NewsFeed(parts.length > 1 ? parts.first.trim() : url, url));
        }
        await s6.setFeeds(list);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kaydedildi (telefonda şifreli).')));
        }
      });

  Widget _section(String title, List<Widget> children) => Card(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );

  Widget _field(TextEditingController c, String label, {bool secret = false, int lines = 1, String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: c,
          obscureText: secret,
          minLines: lines,
          maxLines: lines,
          decoration: InputDecoration(labelText: label, hintText: hint, isDense: true, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pc = s6.pc;
    return Scaffold(
      appBar: AppBar(title: const Text('Cihazlar')),
      body: AbsorbPointer(
        absorbing: busy,
        child: ListView(children: [
          if (busy) const LinearProgressIndicator(),
          _section('Akıllı ev (Home Assistant)', [
            const Text('Lamba, priz, klima, perde, kilit gibi cihazlar Home Assistant üzerinden kontrol edilir. '
                'Kilit, alarm ve garaj kapısı her seferinde onay ister.',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            _field(haUrl, 'Home Assistant adresi', hint: 'http://192.168.1.20:8123'),
            _field(haToken, 'Uzun ömürlü erişim anahtarı', secret: true),
            FilledButton(onPressed: _saveHa, child: const Text('Kaydet ve cihazları getir')),
            if (haResult != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(haResult!, style: const TextStyle(fontSize: 12))),
          ]),
          _section('Bilgisayar (JARVIS PC yardımcısı)', [
            Text(
                pc == null
                    ? 'Eşleşmiş bilgisayar yok. Bilgisayarda jarvis_pc.py çalıştır, ekrandaki QR\'ı okut.'
                    : '${pc.name} · ${pc.host}:${pc.port} · bağlantı AES-256-GCM ile şifreli'
                        '${s6.lastPcSeen == null ? '' : ' · son görülme ${hhmm(s6.lastPcSeen!)}'}',
                style: const TextStyle(fontSize: 12)),
            if (s6.lastPcError != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text(s6.lastPcError!, style: const TextStyle(fontSize: 12, color: Colors.orangeAccent))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.tonal(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PcPairScreen())),
                child: Text(pc == null ? 'Eşleştir' : 'Yeniden eşleştir'),
              ),
              if (pc != null) OutlinedButton(onPressed: _savePc, child: const Text('Bağlantıyı dene')),
              if (pc != null)
                OutlinedButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Bağlantı kaldırılsın mı?'),
                        content: Text('${pc.name} ile eşleşme silinir. Yeniden bağlamak için QR gerekir.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kaldır')),
                        ],
                      ),
                    );
                    if (ok == true) await s6.unpair();
                  },
                  child: const Text('Bağlantıyı kaldır'),
                ),
            ]),
            if (pc != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Devamlılık', style: TextStyle(fontSize: 13)),
                subtitle: const Text('Son konuşmalar bilgisayardaki sayfaya şifreli gider; oradan yazdığın komutları uygulama açıkken alırım.',
                    style: TextStyle(fontSize: 11)),
                value: s6.continuity,
                onChanged: (v) => s6.setContinuity(v),
              ),
            if (pcResult != null) Text(pcResult!, style: const TextStyle(fontSize: 12)),
            if (pcCommands.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('İzinli: ${pcCommands.join(', ')}', style: const TextStyle(fontSize: 12)),
              ),
          ]),
          _section('ATLAS ayarları', [
            const Text('Deprem, hava, döviz, kripto, haber ve uzay istasyonu anahtarsız çalışır. '
                'Gemi takibi ve internet araştırması kendi anahtarınla çalışır.',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            Text('Şehrin: ${s6.homeCity?.name ?? 'ayarlı değil ("şehrim İzmir" de)'}', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            _field(brave, 'Arama anahtarı (Brave Search)', secret: true),
            _field(ais, 'AIS anahtarı (aisstream.io)', secret: true),
            _field(feeds, 'Haber akışları (ad | adres, satır satır)', lines: 4),
            FilledButton(onPressed: _saveKeys, child: const Text('Kaydet')),
          ]),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}
