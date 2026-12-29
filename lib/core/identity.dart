import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'authority.dart';

/// Madde 90 — IDENTITY. Kritik (Seviye 3) işlemler için kimlik doğrulama.
///
/// Kural: ses tek başına yetki vermez. "Evet" demek yetmez; korumayı açtıysan
/// ek olarak telefonun kendi kilidi (parmak izi, yüz, ekran kilidi) ya da
/// JARVIS PIN'i istenir. PIN asla düz metin saklanmaz (PBKDF2-SHA256, tuzlu)
/// ve sesle söylenmez; yalnızca ekrandaki klavyeden girilir.

enum IdentityMode { off, deviceLock, appPin }

const identityModeLabels = {
  IdentityMode.off: 'Kapalı (yalnızca sözlü onay)',
  IdentityMode.deviceLock: 'Telefonun kilidi (parmak izi, yüz ya da ekran kilidi)',
  IdentityMode.appPin: 'JARVIS PIN\'i',
};

/// Kimlik doğrulaması istenen işlemler: Madde 93'teki kritik liste.
const criticalActions = {
  ActionKind.moneyTransfer,
  ActionKind.stockTrade,
  ActionKind.purchase,
  ActionKind.paidSubscription,
  ActionKind.permanentDelete,
  ActionKind.securityChange,
  ActionKind.shareSensitive,
  ActionKind.irreversible,
};

enum PinCheck { ok, wrong, lockedOut, notSet }

class IdentityGuard {
  IdentityMode mode = IdentityMode.off;
  String? _salt; // base64
  String? _hash; // base64
  int _fails = 0;
  DateTime? _lockedUntil;

  static const iterations = 20000;
  static const maxFails = 5;
  static const lockMinutes = 5;

  bool get hasPin => _hash != null;
  bool get enabled => mode != IdentityMode.off && (mode != IdentityMode.appPin || hasPin);

  /// Bu işlem için sözlü onaya ek doğrulama gerekiyor mu?
  bool requiresAuth(ActionKind k) => enabled && criticalActions.contains(k);

  /// 4–8 haneli sayısal PIN. Hepsi aynı ya da ardışık rakamlar kabul edilmez.
  static String? pinProblem(String pin) {
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) return 'PIN 4 ile 8 arasında rakamdan oluşmalı.';
    if (RegExp(r'^(\d)\1+$').hasMatch(pin)) return 'Hepsi aynı rakam olan PIN çok kolay tahmin edilir.';
    const up = '0123456789';
    const down = '9876543210';
    if (up.contains(pin) || down.contains(pin)) return 'Ardışık rakamlar (1234 gibi) çok kolay tahmin edilir.';
    return null;
  }

  /// Yeni PIN kaydeder. Hata metni döner, başarıda null.
  String? setPin(String pin, {Random? random}) {
    final p = pinProblem(pin);
    if (p != null) return p;
    final r = random ?? Random.secure();
    final salt = Uint8List.fromList(List.generate(16, (_) => r.nextInt(256)));
    _salt = base64Encode(salt);
    _hash = base64Encode(_derive(pin, salt));
    _fails = 0;
    _lockedUntil = null;
    return null;
  }

  void clearPin() {
    _salt = null;
    _hash = null;
    _fails = 0;
    _lockedUntil = null;
    if (mode == IdentityMode.appPin) mode = IdentityMode.off;
  }

  Duration? lockRemaining(DateTime now) {
    final u = _lockedUntil;
    if (u == null || !now.isBefore(u)) return null;
    return u.difference(now);
  }

  PinCheck verify(String pin, DateTime now) {
    if (!hasPin) return PinCheck.notSet;
    if (lockRemaining(now) != null) return PinCheck.lockedOut;
    final got = _derive(pin, base64Decode(_salt!));
    final want = base64Decode(_hash!);
    var diff = got.length ^ want.length;
    for (var i = 0; i < got.length && i < want.length; i++) {
      diff |= got[i] ^ want[i];
    }
    if (diff == 0) {
      _fails = 0;
      _lockedUntil = null;
      return PinCheck.ok;
    }
    _fails++;
    if (_fails >= maxFails) {
      _fails = 0;
      _lockedUntil = now.add(const Duration(minutes: lockMinutes));
      return PinCheck.lockedOut;
    }
    return PinCheck.wrong;
  }

  int get failsLeft => maxFails - _fails;

  static Uint8List _derive(String pin, Uint8List salt) {
    final d = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))..init(Pbkdf2Parameters(salt, iterations, 32));
    return d.process(Uint8List.fromList(utf8.encode(pin)));
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        if (_salt != null) 'salt': _salt,
        if (_hash != null) 'hash': _hash,
        if (_lockedUntil != null) 'lock': _lockedUntil!.toIso8601String(),
      };

  void loadJson(Map<String, dynamic>? j) {
    mode = IdentityMode.values.firstWhere((m) => m.name == j?['mode'], orElse: () => IdentityMode.off);
    _salt = j?['salt'] as String?;
    _hash = j?['hash'] as String?;
    _lockedUntil = DateTime.tryParse('${j?['lock'] ?? ''}');
    if (mode == IdentityMode.appPin && !hasPin) mode = IdentityMode.off;
  }
}
