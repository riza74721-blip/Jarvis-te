import 'package:flutter/material.dart';

import '../../comm/comm_service.dart';
import '../../comm/conversation_engine.dart';
import '../../comm/reply_engine.dart';

const _cyan = Color(0xFF00E5FF);

/// CANLI İLETİŞİM: JARVIS'in takip ettiği sohbetler. Buradaki talimatlar
/// karşı tarafa asla gönderilmez; yalnızca "Şunu söyle" ve onaylı "Gönder" gider.
class LiveCommScreen extends StatefulWidget {
  const LiveCommScreen({super.key});
  @override
  State<LiveCommScreen> createState() => _LiveCommScreenState();
}

class _LiveCommScreenState extends State<LiveCommScreen> {
  final svc = CommService.instance;
  final Set<String> _expanded = {};

  @override
  void initState() {
    super.initState();
    svc.addListener(_r);
  }

  @override
  void dispose() {
    svc.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final list = svc.ready ? svc.center.engine.active : <Conversation>[];
    return Scaffold(
      backgroundColor: const Color(0xFF05080D),
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('CANLI İLETİŞİM')),
      body: list.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Şu an takip edilen sohbet yok. "Elif ile sohbeti aç" ya da "Elif ile konuşmayı devral" '
                'dediğinde burada görünür. Gelen mesajlar WhatsApp bildiriminden okunur.',
                style: TextStyle(color: Colors.white60),
              ),
            )
          : ListView(padding: const EdgeInsets.all(12), children: [for (final c in list) _card(c)]),
    );
  }

  String _dur(Duration d) => d.inHours > 0 ? '${d.inHours} sa ${d.inMinutes % 60} dk' : '${d.inMinutes} dk';

  Widget _card(Conversation c) {
    final eng = svc.center.engine;
    final auto = c.mode == CommMode.autoReply;
    final status = c.ended
        ? 'Bitti'
        : c.takenOverByUser
            ? 'Sende'
            : c.paused
                ? 'Duraklatıldı'
                : auto
                    ? 'Otomatik yanıt açık'
                    : 'Taslak hazırlıyor';
    final open = _expanded.contains(c.key);
    return Card(
      color: const Color(0xFF0B1420),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16), side: BorderSide(color: _cyan.withValues(alpha: 0.25))),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${c.displayName} · ${c.platform}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            Text(_dur(DateTime.now().difference(c.startedAt)), style: const TextStyle(color: Colors.white54)),
          ]),
          const SizedBox(height: 4),
          Text('Mod: ${commModeLabels[c.mode]} · $status', style: const TextStyle(color: _cyan, fontSize: 12)),
          if (c.lastMessage.isNotEmpty)
            Text('Son mesaj: ${c.lastMessage}', style: const TextStyle(color: Colors.white70)),
          if (c.summary.isNotEmpty) Text('Özet: ${c.summary}', style: const TextStyle(color: Colors.white60)),
          if (c.pendingDraft != null)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFF12202E), borderRadius: BorderRadius.circular(10)),
              child: Text('Bekleyen cevap: ${c.pendingDraft!.text}', style: const TextStyle(color: Colors.white)),
            ),
          if (c.privateInstructions.isNotEmpty)
            Text('Özel talimatlar: ${c.privateInstructions.join(' · ')}',
                style: const TextStyle(color: Colors.white38, fontSize: 12)),
          if (open)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final l in c.history.reversed.take(20).toList().reversed)
                  Text('${l.fromMe ? 'Sen' : c.displayName}: ${l.text}',
                      style: TextStyle(color: l.fromMe ? Colors.greenAccent : Colors.white70, fontSize: 13)),
              ]),
            ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _b('Dinle', Icons.hearing, () => _listen(c)),
            _b(open ? 'Mesajları gizle' : 'Mesajları göster', Icons.chat, () {
              setState(() => open ? _expanded.remove(c.key) : _expanded.add(c.key));
            }),
            _b('Özel talimat ver', Icons.lock_outline, () => _instruct(c)),
            _b('Şunu söyle', Icons.record_voice_over, () => _say(c)),
            if (c.pendingDraft != null) _b('Cevabı düzenle', Icons.edit, () => _edit(c)),
            if (!c.paused) _b('Duraklat', Icons.pause, () => _steer(c, SteerType.pause)),
            _b('Devral', Icons.pan_tool_alt, () => _steer(c, SteerType.handOver)),
            if (c.paused || c.takenOverByUser) _b('Devam ettir', Icons.play_arrow, () => _steer(c, SteerType.resume)),
            _b('Konuşmayı bitir', Icons.stop_circle_outlined, () => _steer(c, SteerType.end)),
          ]),
          if (eng.focusedKey == c.key)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Sesli komutlar bu sohbete gider.', style: TextStyle(color: Colors.white38, fontSize: 11)),
            ),
        ]),
      ),
    );
  }

  Widget _b(String t, IconData i, VoidCallback f) =>
      OutlinedButton.icon(onPressed: f, icon: Icon(i, size: 16), label: Text(t, style: const TextStyle(fontSize: 12)));

  Future<void> _steer(Conversation c, SteerType t, {String? text}) async {
    final r = await svc.center.engine
        .steer(SteerCommand(t, contactName: c.displayName, text: text), resolveKey: (_) => c.key);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r)));
    setState(() {});
  }

  Future<void> _listen(Conversation c) async {
    final lines = c.history.reversed.take(3).toList().reversed;
    final text = lines.isEmpty
        ? '${c.displayName} ile henüz mesaj yok.'
        : lines.map((l) => '${l.fromMe ? 'Sen' : c.displayName}: ${l.text}').join('. ');
    await svc.speakPrivately?.call(text);
  }

  Future<String?> _input(String title, {String initial = '', String? hint}) {
    final ctl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctl, maxLines: null, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Tamam')),
        ],
      ),
    );
  }

  Future<void> _instruct(Conversation c) async {
    final t = await _input('Özel talimat (karşı tarafa gitmez)', hint: 'örn. yarın akşamı teklif et');
    if (t == null || t.isEmpty) return;
    c.privateInstructions.add(t);
    setState(() {});
  }

  Future<void> _say(Conversation c) async {
    final t = await _input('${c.displayName} kişisine söylenecek', hint: 'JARVIS etiketiyle gönderilir');
    if (t == null || t.isEmpty) return;
    await _steer(c, SteerType.sayThis, text: t);
  }

  Future<void> _edit(Conversation c) async {
    final d = c.pendingDraft;
    if (d == null) return;
    final t = await _input('Cevabı düzenle', initial: d.text);
    if (t == null || t.isEmpty) return;
    final cp = svc.repo.profileFor(c.key, c.displayName);
    if (t != d.text && cp.learnFromEdit(d.text, t)) await svc.repo.save();
    c.pendingDraft = DraftResult(parts: [t], usedAddress: d.usedAddress, raw: d.raw);
    if (!mounted) return;
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${c.displayName} kişisine gönderilsin mi?'),
        content: Text(t),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Şimdi değil')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Gönder')),
        ],
      ),
    );
    if (send == true) {
      final ok = await svc.center.engine.flushPending(c.key);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ok ? 'Gönderildi.' : 'Gönderilemedi, sohbeti kontrol et.')));
      }
    }
    setState(() {});
  }
}
