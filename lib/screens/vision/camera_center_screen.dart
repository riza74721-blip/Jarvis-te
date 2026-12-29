import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/camera_center.dart';
import '../../core/core_services.dart';
import '../../services/camera_center_service.dart';
import '../../services/jarvis_service.dart';

/// Kamera merkezi (Madde 44): yalnızca senin eklediğin kameralar.
/// Görüntüler yalnızca bu ekran açıkken, "Yenile" deyince çekilir; kaydedilmez.
class CameraCenterScreen extends StatefulWidget {
  const CameraCenterScreen({super.key});

  @override
  State<CameraCenterScreen> createState() => _CameraCenterScreenState();
}

class _CameraCenterScreenState extends State<CameraCenterScreen> {
  final Map<String, Uint8List> _shots = {};
  final Map<String, String> _errors = {};
  final Map<String, DateTime> _at = {};
  final Set<String> _loading = {};

  CameraCenter get _cc => CoreServices.instance.cameras;

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    for (final c in _cc.items) {
      await _refresh(c);
    }
  }

  Future<void> _refresh(CameraSource c) async {
    setState(() => _loading.add(c.id));
    try {
      final b = await CameraCenterService.instance.fetch(c);
      _shots[c.id] = b;
      _at[c.id] = DateTime.now();
      _errors.remove(c.id);
    } catch (e) {
      _errors[c.id] = e.toString();
    }
    if (mounted) setState(() => _loading.remove(c.id));
  }

  Future<void> _add() async {
    final name = TextEditingController(), url = TextEditingController(), user = TextEditingController(), pass = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kamera ekle'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Adı (ör. Dükkân, Atölye)')),
            TextField(
                controller: url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'Anlık görüntü adresi', hintText: 'http://192.168.1.20/snapshot.jpg')),
            TextField(controller: user, decoration: const InputDecoration(labelText: 'Kullanıcı adı (varsa)')),
            TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre (varsa)')),
            const SizedBox(height: 8),
            const Text(
              'Yalnızca sana ait ya da izin verilmiş kameraları ekle. Bilgiler bu telefonda şifreli saklanır. '
              'RTSP canlı akış şimdilik desteklenmiyor; kameranın "snapshot" adresini kullan.',
              style: TextStyle(fontSize: 11),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty || url.text.trim().isEmpty) return;
    final c = await _cc.add(name: name.text, url: url.text, username: user.text, password: pass.text);
    setState(() {});
    await _refresh(c);
  }

  @override
  Widget build(BuildContext context) {
    final items = _cc.items;
    return Scaffold(
      backgroundColor: const Color(0xFF05080D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF05080D),
        foregroundColor: Colors.white,
        title: const Text('Kamera merkezi', style: TextStyle(fontSize: 15)),
        actions: [IconButton(onPressed: _refreshAll, icon: const Icon(Icons.refresh_rounded), tooltip: 'Yenile')],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_a_photo_rounded),
        label: const Text('Kamera ekle'),
      ),
      body: items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Henüz kamera yok. Kendi IP kameranı ya da kayıt cihazını "Kamera ekle" ile ekle; sonra "Dükkâna bir bak" diyebilirsin.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
              children: [
                for (final c in items)
                  Card(
                    color: const Color(0xFF0F172A),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _loading.contains(c.id)
                            ? const Center(child: CircularProgressIndicator())
                            : _shots[c.id] != null
                                ? Image.memory(_shots[c.id]!, fit: BoxFit.cover, gaplessPlayback: true)
                                : Center(
                                    child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Text(_errors[c.id] ?? 'Görüntü yok', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54))),
                                  ),
                      ),
                      ListTile(
                        title: Text(c.name, style: const TextStyle(color: Colors.white)),
                        subtitle: Text(
                          _at[c.id] == null
                              ? c.safeUrl
                              : 'Anlık görüntü: ${_at[c.id]!.hour.toString().padLeft(2, '0')}:${_at[c.id]!.minute.toString().padLeft(2, '0')}:${_at[c.id]!.second.toString().padLeft(2, '0')} (canlı değil)',
                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                        ),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Yorumla',
                            icon: const Icon(Icons.visibility_rounded, color: Color(0xFF00E5FF)),
                            onPressed: () async => JarvisService.instance.speakFromScreen(await CameraCenterService.instance.look(c)),
                          ),
                          IconButton(tooltip: 'Yenile', icon: const Icon(Icons.refresh_rounded, color: Colors.white54), onPressed: () => _refresh(c)),
                          IconButton(
                            tooltip: 'Sil',
                            icon: const Icon(Icons.delete_outline, color: Colors.white38),
                            onPressed: () async {
                              await _cc.remove(c.id);
                              _shots.remove(c.id);
                              setState(() {});
                            },
                          ),
                        ]),
                      ),
                    ]),
                  ),
              ],
            ),
    );
  }
}
