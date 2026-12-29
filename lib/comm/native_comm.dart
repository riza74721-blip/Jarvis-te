import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../models/screen_node.dart';
import '../services/screen_automation_service.dart';
import 'contact_resolver.dart';
import 'whatsapp_controller.dart';

/// Yerel iletişim köprüsü (com.privateagent/comm). Olaylar [events] akışıyla gelir.
class NativeComm {
  NativeComm._() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onEvent' && call.arguments is Map) {
        _events.add((call.arguments as Map).cast<String, dynamic>());
      }
      return null;
    });
  }
  static final NativeComm instance = NativeComm._();

  static const _ch = MethodChannel('com.privateagent/comm');
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _events.stream;

  Future<T?> _call<T>(String m, [Map<String, dynamic>? a]) async {
    try {
      return await _ch.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  Future<bool> openWhatsAppChat(String phone, {String? text, String package = 'com.whatsapp'}) async =>
      await _call<bool>('openWhatsAppChat', {'phone': phone, 'text': text, 'package': package}) ?? false;

  Future<List<String>> installedPackages(List<String> pkgs) async =>
      ((await _call<List>('installedPackages', {'packages': pkgs})) ?? const []).cast<String>();

  Future<void> suppressOwnerEvents(int ms) => _call('suppressOwnerEvents', {'ms': ms});

  Future<bool> replyViaNotification(String key, String text) async =>
      await _call<bool>('replyViaNotification', {'key': key, 'text': text}) ?? false;

  Future<bool> canReplyViaNotification(String key) async =>
      await _call<bool>('canReplyViaNotification', {'key': key}) ?? false;

  Future<bool> headsetConnected() async => await _call<bool>('headsetConnected') ?? false;

  /// Pil sıcaklığı (°C). Telefon vermezse null.
  Future<double?> batteryTemperature() async => (await _call<num>('batteryTemperature'))?.toDouble();

  Future<void> setLiveConfig({required bool enabled, List<String> excluded = const [], String? text}) =>
      _call('setLiveConfig', {'enabled': enabled, 'excluded': excluded, 'text': text});

  Future<List<Map<String, dynamic>>> drainEvents() async =>
      ((await _call<List>('drainEvents')) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  /// Dosya seçici. Dönüş: (ad, baytlar) ya da iptal edildiyse null.
  Future<(String, Uint8List)?> pickFile() async {
    final r = await _call<Map>('pickFile');
    if (r == null || r['bytes'] == null) return null;
    return ('${r['name']}', r['bytes'] as Uint8List);
  }

  Future<(String, Uint8List)?> takeSharedFile() async {
    final r = await _call<Map>('takeSharedFile');
    if (r == null || r['bytes'] == null) return null;
    return ('${r['name']}', r['bytes'] as Uint8List);
  }

  Future<bool> requestCallScreeningRole() async => await _call<bool>('requestCallScreeningRole') ?? false;
  Future<bool> callScreeningRoleHeld() async => await _call<bool>('callScreeningRoleHeld') ?? false;
  Future<bool> answerCall() async => await _call<bool>('answerCall') ?? false;
  Future<bool> endCall() async => await _call<bool>('endCall') ?? false;

  Future<bool> shareToWhatsApp(Uint8List bytes, {String package = 'com.whatsapp'}) async =>
      await _call<bool>('shareToWhatsApp', {'bytes': bytes, 'package': package}) ?? false;
}

/// Gerçek cihaz bağlantısı: WhatsApp kontrolcüsünü erişilebilirlik ve
/// yerel köprü üzerinden çalıştırır.
class AndroidDevicePort implements WaDevicePort {
  final _sa = ScreenAutomationService.instance;

  @override
  Future<bool> openChat(String phoneDigits, {String? prefill, required String package}) async {
    await NativeComm.instance.suppressOwnerEvents(4000);
    return NativeComm.instance.openWhatsAppChat(phoneDigits, text: prefill, package: package);
  }

  @override
  Future<List<ScreenNode>> dumpScreen() => _sa.dumpScreen();

  @override
  Future<bool> clickAt(int x, int y) async {
    await NativeComm.instance.suppressOwnerEvents(3000);
    return _sa.clickAt(x, y);
  }

  @override
  Future<bool> typeText(String text) async {
    await NativeComm.instance.suppressOwnerEvents(3000);
    return _sa.typeText(text);
  }

  @override
  Future<bool> isAccessibilityOn() => _sa.isServiceEnabled();

  @override
  Future<List<String>> installedWhatsAppPackages() =>
      NativeComm.instance.installedPackages(WhatsAppController.packages);

  @override
  Future<void> wait(Duration d) => Future.delayed(d);
}

/// Rehber okuma (yalnızca ad ve numara).
class PhonebookSource {
  static Future<List<PhoneContact>> load() async {
    try {
      final st = await FlutterContacts.permissions.request(PermissionType.read);
      if (st != PermissionStatus.granted) return const [];
      final all = await FlutterContacts.getAll(properties: {ContactProperty.phone});
      return all
          .where((c) => (c.displayName ?? '').isNotEmpty)
          .map((c) => PhoneContact(
                id: c.id ?? c.displayName!,
                displayName: c.displayName!,
                phones: c.phones.map((p) => p.number).toList(),
              ))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
