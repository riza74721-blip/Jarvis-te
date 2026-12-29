import 'package:flutter/material.dart';

import '../../core/authority.dart';
import '../../core/battery_guard.dart';
import '../../core/identity.dart';
import '../../core/offline_core.dart';
import '../../core/sentinel.dart';
import '../../services/stage7_service.dart';

/// Güvenlik merkezi: cihaz riskleri (SENTINEL), kimlik koruması, pil koruması
/// ve internetsiz yetenekler. Hiçbir ayarı kendiliğinden değiştirmez.
class SecurityCenterScreen extends StatefulWidget {
  const SecurityCenterScreen({super.key});

  @override
  State<SecurityCenterScreen> createState() => _SecurityCenterScreenState();
}

class _SecurityCenterScreenState extends State<SecurityCenterScreen> {
  final svc = Stage7Service.instance;
  Map<String, dynamic>? info;
  Map<String, dynamic>? perms;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    svc.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    svc.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() => loading = true);
    await svc.init();
    final i = await svc.deviceInfo();
    final p = await svc.permissions();
    await svc.checkBattery();
    if (!mounted) return;
    setState(() {
      info = i;
      perms = p;
      loading = false;
    });
  }

  Color _c(Risk r) => switch (r) { Risk.high => Colors.redAccent, Risk.medium => Colors.orangeAccent, Risk.low => Colors.greenAccent };

  Future<void> _setMode(IdentityMode m) async {
    if (m == svc.identity.mode) return;
    // Korumayı zayıflatmak da bir güvenlik değişikliği: önce mevcut koruma sorulur.
    if (svc.identity.enabled) {
      final ok = await svc.confirmIdentity(ActionKind.securityChange, 'Kimlik korumasını değiştir');
      if (!ok) return _snack('Kimliğini doğrulayamadım, ayarı değiştirmedim.');
    }
    if (m == IdentityMode.appPin && !svc.identity.hasPin) {
      final set = await _newPin();
      if (!set) return;
    }
    if (m == IdentityMode.deviceLock) {
      final r = await svc.deviceAuth('JARVIS: Telefon kilidini dene', 'Bu yöntemin çalıştığını görmek için bir kez doğrula');
      if (r != 'ok') {
        return _snack(r == 'unavailable'
            ? 'Telefonda ekran kilidi ya da parmak izi kurulu değil. Önce Android ayarlarından kur.'
            : 'Doğrulama tamamlanmadı, ayarı değiştirmedim.');
      }
    }
    svc.identity.mode = m;
    svc.save();
    _snack('Kimlik koruması: ${identityModeLabels[m]}');
  }

  Future<bool> _newPin() async {
    final a = TextEditingController(), b = TextEditingController();
    String? err;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Yeni JARVIS PIN\'i'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('4-8 rakam. 1234, 0000 gibi kolay PIN\'ler kabul edilmez. PIN telefonda yalnızca şifreli özeti olarak saklanır.'),
            TextField(controller: a, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: 'PIN')),
            TextField(controller: b, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: InputDecoration(labelText: 'PIN (tekrar)', errorText: err)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () {
                if (a.text != b.text) return set(() => err = 'İki PIN aynı değil.');
                final p = svc.identity.setPin(a.text);
                if (p != null) return set(() => err = p);
                svc.save();
                Navigator.pop(c, true);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    a.dispose();
    b.dispose();
    return ok == true;
  }

  Future<void> _changePin() async {
    if (svc.identity.hasPin && !await svc.askPin(context, 'Mevcut PIN\'i gir')) return;
    if (await _newPin()) _snack('PIN değişti.');
  }

  void _snack(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  @override
  Widget build(BuildContext context) {
    final findings = <Finding>[
      if (info != null) ...deviceFindings(info!, DateTime.now()),
      if (perms != null) ...permissionFindings(perms!),
    ];
    final v = Verdict.of(findings);
    final id = svc.identity;
    final bp = svc.battery;
    return Scaffold(
      appBar: AppBar(title: const Text('Güvenlik merkezi'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('Cihaz durumu', style: Theme.of(context).textTheme.titleMedium),
              if (info == null)
                const Text('Cihaz bilgisini okuyamadım.')
              else ...[
                Text('Android ${info!['release']} (API ${info!['sdk']}) · güvenlik yaması ${info!['securityPatch'] ?? 'bilinmiyor'}'),
                const SizedBox(height: 4),
                if (findings.isEmpty) const Text('Belirgin bir risk görmedim.'),
                for (final f in findings)
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.circle, size: 12, color: _c(f.risk)),
                    title: Text(f.text),
                    subtitle: Text('Risk: ${riskLabels[f.risk]}'),
                  ),
                if (findings.isNotEmpty) Text('Genel değerlendirme: ${riskLabels[v.risk]}. Bu bir kontrol listesi, kesin hüküm değil.'),
              ],
              const Divider(height: 32),
              Text('Kimlik koruması', style: Theme.of(context).textTheme.titleMedium),
              const Text('Kalıcı silme, güvenlik ayarları, kilit ve alarm gibi kritik işlemlerden önce sorulur. Ses tek başına yetki sayılmaz.'),
              RadioGroup<IdentityMode>(
                groupValue: id.mode,
                onChanged: (m) => m == null ? null : _setMode(m),
                child: Column(children: [
                  for (final m in IdentityMode.values) RadioListTile<IdentityMode>(value: m, title: Text(identityModeLabels[m]!)),
                ]),
              ),
              Row(children: [
                OutlinedButton(onPressed: _changePin, child: Text(id.hasPin ? 'PIN\'i değiştir' : 'PIN belirle')),
              ]),
              const Divider(height: 32),
              Text('Pil koruması', style: Theme.of(context).textTheme.titleMedium),
              Text(batteryText(svc.lastBattery, svc.batteryState, bp)),
              SwitchListTile(
                title: const Text('Düşük pilde arka plan işlerini yavaşlat'),
                value: bp.enabled,
                onChanged: (x) {
                  svc.battery = BatteryPolicy(enabled: x, threshold: bp.threshold);
                  svc.save();
                },
              ),
              ListTile(
                title: Text('Eşik: yüzde ${bp.threshold}'),
                subtitle: Slider(
                  min: 10,
                  max: 50,
                  divisions: 8,
                  value: bp.threshold.toDouble(),
                  onChanged: (x) {
                    svc.battery = BatteryPolicy(enabled: bp.enabled, threshold: x.round());
                    svc.save();
                  },
                ),
              ),
              const Divider(height: 32),
              Text('İnternetsiz', style: Theme.of(context).textTheme.titleMedium),
              Text(offlineSummary(online: info?['online'] != false)),
              if (info?['totalRam'] != null) ...[
                const SizedBox(height: 8),
                Text(adviseLocalModel(totalRamBytes: (info!['totalRam'] as num).toInt(), cores: (info!['cores'] as num?)?.toInt() ?? 4).text),
              ],
            ]),
    );
  }
}
