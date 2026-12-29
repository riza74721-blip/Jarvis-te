import 'package:flutter/material.dart';

import '../../core/live_translator.dart';
import '../../services/jarvis_service.dart';
import '../../services/live_translator_service.dart';

/// Canlı altyazı ekranı (Madde 96): kim konuştu, ne dedi, çevirisi.
class LiveTranslatorScreen extends StatefulWidget {
  const LiveTranslatorScreen({super.key});

  @override
  State<LiveTranslatorScreen> createState() => _LiveTranslatorScreenState();
}

class _LiveTranslatorScreenState extends State<LiveTranslatorScreen> {
  final _svc = LiveTranslatorService.instance;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _svc.addListener(_onChange);
  }

  @override
  void dispose() {
    _svc.removeListener(_onChange);
    _scroll.dispose();
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = _svc.state;
    return Scaffold(
      backgroundColor: const Color(0xFF05080D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF05080D),
        foregroundColor: Colors.white,
        title: Text('Canlı tercüman · ${st.mine.tr} ⇄ ${st.other.tr}', style: const TextStyle(fontSize: 14)),
        actions: [
          PopupMenuButton<TranslatorLang>(
            tooltip: 'Karşı tarafın dili',
            icon: const Icon(Icons.translate_rounded),
            onSelected: _svc.setOther,
            itemBuilder: (_) => [
              for (final l in translatorLanguages.where((l) => l.key != 'Turkish')) PopupMenuItem(value: l, child: Text(l.tr)),
            ],
          ),
        ],
      ),
      body: Column(children: [
        if (!st.active)
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Tercümanı başlat'),
              onPressed: () => JarvisService.instance.speakFromScreen(_svc.start(null)),
            ),
          ),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(12),
            itemCount: st.lines.length,
            itemBuilder: (_, i) {
              final l = st.lines[i];
              final me = l.speaker == Speaker.me;
              return Align(
                alignment: me ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 320),
                  decoration: BoxDecoration(
                    color: me ? const Color(0xFF0E3A4A) : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(me ? 'Sen' : 'Karşı taraf', style: const TextStyle(color: Colors.white38, fontSize: 10)),
                    Text(l.original, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(l.translated, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                  ]),
                ),
              );
            },
          ),
        ),
        if (_svc.busy) const LinearProgressIndicator(minHeight: 2, color: Color(0xFF00E5FF)),
        if (st.active)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Row(children: [
              Expanded(
                child: _turnButton('Ben konuşuyorum', st.turn == Speaker.me, () => _svc.setTurn(Speaker.me)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _turnButton('${st.other.tr} konuşuyor', st.turn == Speaker.other, () => _svc.setTurn(Speaker.other)),
              ),
              IconButton(
                tooltip: 'Konuş',
                icon: const Icon(Icons.mic_rounded, color: Colors.white),
                onPressed: () => JarvisService.instance.startListeningFromScreen(),
              ),
              IconButton(
                tooltip: 'Tercümanı kapat',
                icon: const Icon(Icons.stop_circle_rounded, color: Colors.redAccent),
                onPressed: () => JarvisService.instance.stopTranslatorFromScreen(),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _turnButton(String text, bool on, VoidCallback f) => OutlinedButton(
        onPressed: f,
        style: OutlinedButton.styleFrom(
          foregroundColor: on ? const Color(0xFF00E5FF) : Colors.white54,
          side: BorderSide(color: on ? const Color(0xFF00E5FF) : Colors.white24),
        ),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
      );
}
