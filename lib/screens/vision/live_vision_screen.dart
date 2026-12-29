import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../core/vision_session.dart';
import '../../services/jarvis_service.dart';
import '../../services/live_vision_service.dart';

/// Canlı kamera ekranı (Madde 46): koyu arayüz, gerçek ML Kit kutuları,
/// kamera kontrolleri, son cevap. Kamera bu ekran kapanınca da açık kalabilir
/// ("gözlerini kapat" ya da kapat düğmesi tamamen kapatır), ama uygulama arka
/// plana geçince her zaman kapanır.
class LiveVisionScreen extends StatefulWidget {
  const LiveVisionScreen({super.key});

  @override
  State<LiveVisionScreen> createState() => _LiveVisionScreenState();
}

class _LiveVisionScreenState extends State<LiveVisionScreen> with WidgetsBindingObserver {
  final _svc = LiveVisionService.instance;
  StreamSubscription<String>? _alertSub;
  String? _alert;

  static const _cyan = Color(0xFF00E5FF);
  static const _bg = Color(0xFF05080D);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _svc.addListener(_onChange);
    _alertSub = _svc.alerts.listen((a) {
      if (mounted) setState(() => _alert = a);
    });
    if (!_svc.isOpen && !_svc.opening) unawaited(_svc.open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _svc.removeListener(_onChange);
    _alertSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      unawaited(_svc.pauseForBackground());
    }
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  Future<void> _say(Future<String> f) async {
    final t = await f;
    await JarvisService.instance.speakFromScreen(t);
  }

  @override
  Widget build(BuildContext context) {
    final c = _svc.controller;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: Colors.white,
        title: const Text('JARVIS GÖZ', style: TextStyle(letterSpacing: 3, fontSize: 15, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Gözlerini kapat',
            icon: const Icon(Icons.visibility_off_rounded),
            onPressed: () async {
              await _svc.close();
              if (context.mounted) Navigator.of(context).maybePop();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: _cyan.withValues(alpha: 0.35)), borderRadius: BorderRadius.circular(18)),
                  child: c == null || !c.value.isInitialized
                      ? Center(
                          child: Text(_svc.opening ? 'Kamera açılıyor…' : (_svc.status.isEmpty ? 'Kamera kapalı' : _svc.status),
                              style: const TextStyle(color: Colors.white70)))
                      : LayoutBuilder(builder: (ctx, box) {
                          return GestureDetector(
                            onTapUp: (d) => _svc.focusAt(Offset(d.localPosition.dx / box.maxWidth, d.localPosition.dy / box.maxHeight)),
                            child: Stack(fit: StackFit.expand, children: [
                              FittedBox(
                                fit: BoxFit.cover,
                                child: SizedBox(
                                  width: c.value.previewSize?.height ?? box.maxWidth,
                                  height: c.value.previewSize?.width ?? box.maxHeight,
                                  child: CameraPreview(c),
                                ),
                              ),
                              CustomPaint(painter: _BoxPainter(_svc.things, _svc.trackId)),
                              if (_svc.thinking)
                                const Align(
                                  alignment: Alignment.topCenter,
                                  child: Padding(padding: EdgeInsets.all(10), child: _Pill(text: 'Bakıyorum…', color: _cyan)),
                                ),
                              if (_svc.watching)
                                Align(
                                  alignment: Alignment.topLeft,
                                  child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: _Pill(text: 'İzleniyor: ${_svc.watchTarget}', color: Colors.amberAccent)),
                                ),
                              if (_svc.furniture.active)
                                const Align(
                                  alignment: Alignment.topRight,
                                  child: Padding(padding: EdgeInsets.all(10), child: _Pill(text: 'Mobilyacı modu', color: Colors.orangeAccent)),
                                ),
                            ]),
                          );
                        }),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Text(_svc.isOpen ? _svc.statsLine() : '', style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ),
          if (_svc.status.isNotEmpty && _svc.isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
              child: Text(_svc.status, style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ),
          if (_svc.maxZoom > _svc.minZoom)
            Slider(
              value: _svc.zoom.clamp(_svc.minZoom, _svc.maxZoom),
              min: _svc.minZoom,
              max: _svc.maxZoom,
              activeColor: _cyan,
              onChanged: (v) => _svc.setZoom(v),
            ),
          _findings(),
          _controls(),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _findings() {
    final lines = <String>[];
    if (_alert != null) lines.add('⚠ $_alert');
    if (_svc.lastAnswer.isNotEmpty) lines.add(_svc.lastAnswer);
    if (_svc.codes.isNotEmpty) lines.add('Kod: ${_svc.codes.join(', ')}');
    if (lines.isEmpty) {
      lines.add('Bir şey sor: "elimde ne var", "bunu takip et", "kapıda hareket olursa söyle".');
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      padding: const EdgeInsets.all(12),
      width: double.infinity,
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(14)),
      constraints: const BoxConstraints(maxHeight: 120),
      child: SingleChildScrollView(
        child: Text(lines.join('\n\n'), style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35)),
      ),
    );
  }

  Widget _controls() {
    Widget b(IconData i, String tip, VoidCallback f, {bool on = false}) => IconButton(
          tooltip: tip,
          onPressed: f,
          icon: Icon(i, color: on ? _cyan : Colors.white70),
        );
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        b(Icons.cameraswitch_rounded, 'Kamera değiştir',
            () => _say(_svc.isFront ? _svc.switchBack() : _svc.switchFront())),
        b(Icons.flashlight_on_rounded, 'Fener', () => _say(_svc.setTorch(!_svc.torch)), on: _svc.torch),
        b(Icons.mic_rounded, 'Konuş', () => JarvisService.instance.startListeningFromScreen()),
        b(Icons.center_focus_strong_rounded, 'Takip et', () => JarvisService.instance.speakFromScreen(_svc.track()),
            on: _svc.trackId != null),
        b(Icons.notifications_active_rounded, 'Değişiklikte haber ver',
            () => JarvisService.instance.speakFromScreen(_svc.watching ? _svc.stopWatch() : _svc.startWatch(null)),
            on: _svc.watching),
        b(Icons.carpenter_rounded, 'Mobilyacı modu', () {
          _svc.furniture.active = !_svc.furniture.active;
          if (!_svc.furniture.active) _svc.furniture.clear();
          setState(() {});
        }, on: _svc.furniture.active),
        b(_svc.analysisEnabled ? Icons.pause_circle_rounded : Icons.play_circle_rounded,
            _svc.analysisEnabled ? 'Analizi durdur' : 'Analizi sürdür', () => _svc.setAnalysis(!_svc.analysisEnabled)),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill({required this.text, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20), border: Border.all(color: color)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

/// Yalnızca ML Kit'in gerçekten bulduğu kutular; güven yüzdesi ML Kit'ten.
/// Etiketsiz nesnede yüzde yazılmaz.
class _BoxPainter extends CustomPainter {
  final List<DetectedThing> things;
  final int? trackId;
  _BoxPainter(this.things, this.trackId);

  @override
  void paint(Canvas canvas, Size size) {
    for (final t in things) {
      final tracked = trackId != null && t.trackingId == trackId;
      final color = tracked ? const Color(0xFF22C55E) : const Color(0xFF00E5FF);
      final r = Rect.fromLTRB(t.left * size.width, t.top * size.height, t.right * size.width, t.bottom * size.height);
      canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(6)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = tracked ? 3 : 1.6
            ..color = color);
      final label = t.label == null ? (tracked ? 'takip' : null) : '${t.label}${t.confidence == null ? '' : ' %${(t.confidence! * 100).round()}'}';
      if (label == null) continue;
      final tp = TextPainter(
        text: TextSpan(text: label, style: TextStyle(color: Colors.black, fontSize: 11, background: Paint()..color = color)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(r.left + 2, (r.top - 15).clamp(0, size.height)));
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => old.things != things || old.trackId != trackId;
}
