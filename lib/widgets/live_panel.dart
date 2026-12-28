import 'dart:async';

import 'package:flutter/material.dart';

import '../comm/comm_service.dart';
import '../comm/live_awareness.dart';

const _cyan = Color(0xFF00E5FF);

/// Ana ekrandaki JARVIS LIVE paneli. Varsayılan kapalı; her düğme gerçek
/// bir işlem yapar. Sayaçlar bu oturumda gerçekten sayılan değerlerdir.
class LivePanel extends StatefulWidget {
  const LivePanel({super.key});
  @override
  State<LivePanel> createState() => _LivePanelState();
}

class _LivePanelState extends State<LivePanel> {
  final svc = CommService.instance;
  String? _last;
  Timer? _countdown;
  int _left = 0;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    svc.addListener(_r);
  }

  @override
  void dispose() {
    _countdown?.cancel();
    svc.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  Future<void> _run(LiveCommand c, {bool speak = true}) async {
    final r = await svc.runLive(c);
    if (r == null) return;
    setState(() => _last = r);
    if (speak) await svc.speakPrivately?.call(r);
  }

  /// Ekrana bakma düğmeleri: JARVIS'in kendi ekranı yerine bakılacak
  /// uygulamaya geçebilmen için 5 saniye bekler.
  void _delayed(LiveCommand c) {
    _countdown?.cancel();
    setState(() => _left = 5);
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _left--);
      if (_left <= 0) {
        t.cancel();
        _run(c);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!svc.ready) return const SizedBox.shrink();
    final live = svc.live;
    final m = svc.brain.metrics;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xCC0B1420),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cyan.withValues(alpha: live.enabled ? 0.6 : 0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.visibility, color: live.enabled ? _cyan : Colors.white38, size: 18),
          const SizedBox(width: 6),
          Text(
            live.enabled
                ? (svc.brain.silenced ? 'JARVIS LIVE · sessiz' : svc.brain.paused ? 'JARVIS LIVE · duraklatıldı' : 'JARVIS LIVE · açık')
                : 'JARVIS LIVE · kapalı',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(_open ? Icons.expand_less : Icons.expand_more, color: Colors.white54),
            onPressed: () => setState(() => _open = !_open),
          ),
          Switch(value: live.enabled, onChanged: (v) => v ? _run(LiveCommand.followMe) : _run(LiveCommand.stopAll)),
        ]),
        if (_open || _left > 0 || _last != null) ...[
        if (_left > 0)
          Text('$_left sn içinde bakacağım uygulamaya geç…', style: const TextStyle(color: Colors.amberAccent)),
        if (_last != null) Text(_last!, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ],
        if (_open) ...[
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          _b('Beni takip et', () => _run(LiveCommand.followMe)),
          _b('Ekrana bak', () => _delayed(LiveCommand.lookAtScreen)),
          _b('Benimle konuş', () => _run(LiveCommand.talkToMe)),
          _b('Fikrini söyle', () => _delayed(LiveCommand.giveOpinion)),
          _b('Sessiz kal', () => _run(LiveCommand.beQuiet, speak: false)),
          _b('30 dakika duraklat', () => _run(LiveCommand.pause30)),
          _b('Bu uygulamayı hariç tut', () => _run(LiveCommand.excludeThisApp)),
          _b('Tüm takibi durdur', () => _run(LiveCommand.stopAll)),
        ]),
        if (live.excluded.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 4, children: [
              const Text('Hariç: ', style: TextStyle(color: Colors.white54, fontSize: 12)),
              for (final p in live.excluded)
                InputChip(
                  label: Text(p.split('.').last, style: const TextStyle(fontSize: 11)),
                  onDeleted: () => svc.includeApp(p),
                ),
            ]),
          ),
        const SizedBox(height: 4),
        Text(
          'Bu oturum: ${m.screenEvents} ekran olayı, ${m.analyses} analiz, ${m.aiCalls} yapay zekâ çağrısı '
          '(~${m.estimatedTokens} token, tahmini), ${m.spokenRemarks} kendiliğinden yorum, '
          '${m.skippedSensitive} hassas ekran atlandı. Ekran görüntüsü saklanmaz.',
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
        ],
      ]),
    );
  }

  Widget _b(String t, VoidCallback f) => OutlinedButton(
        style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), visualDensity: VisualDensity.compact),
        onPressed: f,
        child: Text(t, style: const TextStyle(fontSize: 12)),
      );
}
