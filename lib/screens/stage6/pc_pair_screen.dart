import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

import '../../core/pc_link.dart';
import '../../services/stage6_service.dart';

/// Bilgisayardaki JARVIS PC yardımcısının gösterdiği QR'ı okur. QR içinde
/// rastgele 32 baytlık anahtar vardır; anahtar telefonda şifreli saklanır.
class PcPairScreen extends StatefulWidget {
  const PcPairScreen({super.key});
  @override
  State<PcPairScreen> createState() => _PcPairScreenState();
}

class _PcPairScreenState extends State<PcPairScreen> {
  CameraController? cam;
  final manual = TextEditingController();
  final scanner = BarcodeScanner(formats: [BarcodeFormat.qrCode]);
  String? message;
  bool scanning = false;

  @override
  void initState() {
    super.initState();
    _openCamera();
  }

  Future<void> _openCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        setState(() => message = 'Kamera bulunamadı; eşleştirme metnini aşağıya yapıştırabilirsin.');
        return;
      }
      final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(back, ResolutionPreset.high, enableAudio: false);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => cam = c);
    } catch (_) {
      if (mounted) setState(() => message = 'Kamera açılamadı (izin verilmemiş olabilir). Eşleştirme metnini aşağıya yapıştırabilirsin.');
    }
  }

  @override
  void dispose() {
    cam?.dispose();
    scanner.close();
    manual.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final c = cam;
    if (c == null || scanning) return;
    setState(() {
      scanning = true;
      message = 'Okunuyor…';
    });
    try {
      final shot = await c.takePicture();
      final codes = await scanner.processImage(InputImage.fromFilePath(shot.path));
      try {
        await File(shot.path).delete();
      } catch (_) {}
      String? text;
      for (final b in codes) {
        final v = b.rawValue;
        if (v != null && v.startsWith('$kPcProtocol|')) text = v;
      }
      if (text == null) {
        setState(() => message = codes.isEmpty ? 'QR bulunamadı. Biraz yaklaş ve tekrar dene.' : 'Bu QR JARVIS PC yardımcısına ait değil.');
        return;
      }
      await _pair(text);
    } catch (_) {
      setState(() => message = 'Fotoğraf alınamadı, tekrar dene.');
    } finally {
      if (mounted) setState(() => scanning = false);
    }
  }

  Future<void> _pair(String text) async {
    final p = parsePairing(text.trim());
    if (p == null) {
      setState(() => message = 'Eşleştirme metni geçersiz. "$kPcProtocol|" ile başlamalı.');
      return;
    }
    await Stage6Service.instance.pair(p);
    final status = await Stage6Service.instance.ping();
    if (!mounted) return;
    setState(() => message = 'Eşleşme kaydedildi: ${p.name}.\nBağlantı denemesi: $status');
  }

  @override
  Widget build(BuildContext context) {
    final c = cam;
    return Scaffold(
      appBar: AppBar(title: const Text('Bilgisayarı eşleştir')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Text('1. Bilgisayarda "python jarvis_pc.py" çalıştır.\n'
            '2. Telefon ve bilgisayar aynı Wi-Fi ağında olsun.\n'
            '3. Ekrandaki QR\'ı kameraya göster ve "QR\'ı oku"ya bas.',
            style: TextStyle(fontSize: 13)),
        const SizedBox(height: 12),
        if (c != null && c.value.isInitialized)
          AspectRatio(aspectRatio: 1 / c.value.aspectRatio, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: CameraPreview(c))),
        if (c != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.icon(onPressed: scanning ? null : _scan, icon: const Icon(Icons.qr_code_scanner), label: const Text('QR\'ı oku')),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: manual,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(
              labelText: 'Ya da eşleştirme metnini yapıştır', hintText: 'jarvispc1|192.168…', border: OutlineInputBorder(), isDense: true),
        ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => _pair(manual.text), child: const Text('Metinle eşleştir')),
        if (message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(message!, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}
