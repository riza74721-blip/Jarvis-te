import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../core/authority.dart';
import '../core/battery_guard.dart';
import '../core/core_services.dart';
import '../core/identity.dart';
import '../core/stage7_router.dart';

/// Aşama 7'nin gerçek bağlantıları: cihaz bilgisi (yalnızca okuma), Android'in
/// kendi kimlik penceresi, JARVIS PIN'i ve pil koruması.
class Stage7Service extends ChangeNotifier implements Stage7Port {
  Stage7Service._();
  static final Stage7Service instance = Stage7Service._();

  static const _device = MethodChannel('jarvis/device');

  @override
  final IdentityGuard identity = IdentityGuard();
  @override
  BatteryPolicy battery = const BatteryPolicy();
  BatterySnapshot lastBattery = const BatterySnapshot();
  BatteryState batteryState = BatteryState.normal;
  late final Stage7Router router = Stage7Router(this);
  Timer? _batteryTimer;
  bool _loaded = false;

  Future<void> init() async {
    if (_loaded) return;
    final core = CoreServices.instance;
    await core.init();
    try {
      final j = await core.stage7Store.load();
      if (j is Map) {
        identity.loadJson(j['identity'] == null ? null : Map<String, dynamic>.from(j['identity'] as Map));
        battery = BatteryPolicy.fromJson(j['battery'] as Map?);
      }
    } catch (e) {
      core.recordError('stage7.load', e);
    }
    _loaded = true;
    unawaited(checkBattery());
    _batteryTimer ??= Timer.periodic(const Duration(minutes: 3), (_) => unawaited(checkBattery()));
  }

  Future<Stage7Reply?> handle(String text) async {
    if (!_loaded) return null;
    return router.handle(text);
  }

  @override
  DateTime now() => DateTime.now();

  @override
  Future<String?> clipboard() async {
    try {
      return (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> deviceInfo() async {
    try {
      final m = await _device.invokeMethod<Map>('info');
      return m == null ? null : Map<String, dynamic>.from(m);
    } catch (e) {
      CoreServices.instance.recordError('stage7.info', e);
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> permissions() async {
    try {
      final m = await _device.invokeMethod<Map>('permissions');
      return m == null ? null : Map<String, dynamic>.from(m);
    } catch (e) {
      CoreServices.instance.recordError('stage7.perms', e);
      return null;
    }
  }

  @override
  void save() {
    unawaited(CoreServices.instance.stage7Store
        .save({'identity': identity.toJson(), 'battery': battery.toJson()}).catchError((Object e) {
      CoreServices.instance.recordError('stage7.save', e);
    }));
    unawaited(checkBattery());
    notifyListeners();
  }

  /// Pili okur, tasarruf kararını CoreServices.lowPower'a yazar.
  Future<void> checkBattery() async {
    final info = await deviceInfo();
    if (info == null) return;
    lastBattery = BatterySnapshot(
      percent: (info['battery'] as num?)?.toInt(),
      charging: info['charging'] == true,
      systemSaver: info['powerSave'] == true,
      temperature: (info['batteryTemp'] as num?)?.toDouble(),
    );
    final st = decideBattery(lastBattery, battery);
    final changed = st != batteryState;
    batteryState = st;
    CoreServices.instance.lowPower = st == BatteryState.saving;
    if (changed) notifyListeners();
  }

  /// Android'in kendi penceresi: ok, cancel, unavailable, error.
  Future<String> deviceAuth(String title, String subtitle) async {
    try {
      return await _device.invokeMethod<String>('authenticate', {'title': title, 'subtitle': subtitle}) ?? 'error';
    } catch (e) {
      CoreServices.instance.recordError('stage7.auth', e);
      return 'error';
    }
  }

  /// Kritik işlem öncesi kimlik doğrulaması. Koruma kapalıysa ya da işlem
  /// kritik değilse true. Ses burada hiçbir rol oynamaz.
  Future<bool> confirmIdentity(ActionKind k, String what) async {
    if (!_loaded) await init();
    if (!identity.requiresAuth(k)) return true;
    final label = actionKindLabels[k] ?? 'Kritik işlem';
    switch (identity.mode) {
      case IdentityMode.off:
        return true;
      case IdentityMode.deviceLock:
        return await deviceAuth('JARVIS: $label', what) == 'ok';
      case IdentityMode.appPin:
        final ctx = PrivateAgentApp.navigatorKey.currentContext;
        if (ctx == null || !ctx.mounted) return false;
        return await askPin(ctx, '$label: $what');
    }
  }

  /// PIN penceresi. Doğruysa true. Yanlış denemeler sayılır, 5'te kilitlenir.
  Future<bool> askPin(BuildContext context, String reason) async {
    final ctl = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final lock = identity.lockRemaining(DateTime.now());
        return AlertDialog(
          title: const Text('JARVIS PIN\'i'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(reason),
            const SizedBox(height: 8),
            if (lock != null)
              Text('Çok fazla yanlış deneme. ${lock.inMinutes + 1} dakika sonra tekrar dene.',
                  style: const TextStyle(color: Colors.redAccent))
            else
              TextField(
                controller: ctl,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 8,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: 'PIN', errorText: error),
              ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            if (lock == null)
              FilledButton(
                onPressed: () {
                  final r = identity.verify(ctl.text, DateTime.now());
                  save();
                  if (r == PinCheck.ok) {
                    Navigator.pop(c, true);
                  } else {
                    set(() {
                      ctl.clear();
                      error = r == PinCheck.lockedOut ? 'Kilitlendi.' : 'Yanlış PIN. ${identity.failsLeft} hakkın kaldı.';
                    });
                  }
                },
                child: const Text('Onayla'),
              ),
          ],
        );
      }),
    );
    ctl.dispose();
    return ok == true;
  }

  @override
  void dispose() {
    _batteryTimer?.cancel();
    super.dispose();
  }
}
