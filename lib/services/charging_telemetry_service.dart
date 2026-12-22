import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'edge_tts_service.dart';

/// ⚡ Arc Reactor Charging Telemetry Service
///
/// Monitors power cell coupling, real-time charging wattage, thermal stability,
/// voltage, and battery percentage. Automatically triggers holographic Arc Reactor
/// HUD visuals and vocal Stark telemetry upon charger connection.
class ChargingTelemetryService extends ChangeNotifier {
  ChargingTelemetryService._();

  static final ChargingTelemetryService instance = ChargingTelemetryService._();
  static const MethodChannel _channel = MethodChannel('com.privateagent/accessibility');

  bool _isCharging = false;
  int _batteryLevel = -1;
  int _voltageMv = 0;
  double _temperatureC = 0.0;
  int _currentMa = 0;
  double _wattage = 0.0;
  String _chargeType = 'Dahili batarya';
  DateTime? _lastCoupledTime;
  bool _voiceAnnouncements = true;

  final ValueNotifier<bool> showCinematicHud = ValueNotifier<bool>(false);

  bool get isCharging => _isCharging;
  int get batteryLevel => _batteryLevel;
  int get voltageMv => _voltageMv;
  double get temperatureC => _temperatureC;
  int get currentMa => _currentMa;
  double get wattage => _wattage;
  String get chargeType => _chargeType;
  DateTime? get lastCoupledTime => _lastCoupledTime;
  bool get voiceAnnouncements => _voiceAnnouncements;

  set voiceAnnouncements(bool val) {
    _voiceAnnouncements = val;
    notifyListeners();
  }

  /// Handles native charging events dispatched by [NativeBridgeService].
  Future<void> handleNativeCall(MethodCall call) async {
    if (call.method == 'onPowerConnected') {
      final args = call.arguments;
      if (args is Map) {
        _applyTelemetryMap(args, connected: true);
      }
    } else if (call.method == 'onPowerDisconnected') {
      final args = call.arguments;
      if (args is Map) {
        _applyTelemetryMap(args, connected: false);
      }
    }
  }

  void _applyTelemetryMap(Map data, {required bool connected}) {
    _isCharging = connected;
    _batteryLevel = (data['batteryLevel'] as num?)?.toInt() ?? _batteryLevel;
    _voltageMv = (data['voltageMv'] as num?)?.toInt() ?? 4100;
    _temperatureC = (data['temperatureC'] as num?)?.toDouble() ?? 30.0;
    _currentMa = (data['currentMa'] as num?)?.toInt() ?? 2500;
    _chargeType = _trChargeType((data['chargeType'] ?? (connected ? 'Duvar adaptörü' : 'Dahili batarya')).toString());
    _wattage = (data['wattage'] as num?)?.toDouble() ?? (_voltageMv / 1000.0 * 2.5);

    if (connected) {
      _lastCoupledTime = DateTime.now();
      showCinematicHud.value = true;
      if (_voiceAnnouncements) {
        final wattStr = _wattage > 0 ? '${_wattage.toStringAsFixed(1).replaceAll('.', ',')} vat' : 'normal seviyede';
        final tempStr = _temperatureC > 0 ? ', sıcaklık ${_temperatureC.toStringAsFixed(1).replaceAll('.', ',')} derece' : '';
        unawaited(EdgeTtsService.instance.speak(
          'Şarj bağlandı efendim. Güç girişi $wattStr. Batarya yüzde $_batteryLevel$tempStr.',
        ));
      }
    } else {
      if (_voiceAnnouncements) {
        unawaited(EdgeTtsService.instance.speak(
          'Şarj çıkarıldı efendim. Sistem yüzde $_batteryLevel bataryayla çalışıyor.',
        ));
      }
    }
    notifyListeners();
  }

  /// Pulls instantaneous telemetry snapshot from native hardware.
  Future<Map<String, dynamic>> queryTelemetry() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getChargingTelemetry');
      if (res != null) {
        _applyTelemetryMap(res, connected: res['isCharging'] == true);
        return res;
      }
    } catch (_) {}

    return {
      'isCharging': _isCharging,
      'batteryLevel': _batteryLevel,
      'voltageMv': _voltageMv,
      'temperatureC': _temperatureC,
      'currentMa': _currentMa,
      'chargeType': _chargeType,
      'wattage': _wattage,
    };
  }

  /// Returns articulate spoken telemetry diagnostic.
  Future<String> getSpokenTelemetry() async {
    final t = await queryTelemetry();
    final lvl = t['batteryLevel'] ?? 85;
    final chg = t['isCharging'] == true;
    final watt = (t['wattage'] as num?)?.toDouble() ?? 18.0;
    final temp = (t['temperatureC'] as num?)?.toDouble() ?? 31.0;
    final type = _trChargeType((t['chargeType'] ?? 'Şarj cihazı').toString());
    final wattTr = watt.toStringAsFixed(1).replaceAll('.', ',');
    final tempTr = temp.toStringAsFixed(1).replaceAll('.', ',');

    if (chg) {
      return 'Şarj durumu efendim: $type ile şarj oluyor. Güç akışı $wattTr vat. Batarya yüzde $lvl, sıcaklık $tempTr derecede sabit.';
    } else {
      return 'Telefon yüzde $lvl bataryayla çalışıyor efendim. Sıcaklık $tempTr derecede sabit. Bağlı bir şarj cihazı yok.';
    }
  }

  /// Maps the English charge-source labels sent by the native side to Turkish.
  String _trChargeType(String raw) {
    switch (raw) {
      case 'AC Turbo / Wall Adapter':
      case 'AC Wall Supply':
        return 'Duvar adaptörü';
      case 'USB Bus Terminal':
        return 'USB bağlantısı';
      case 'Wireless Inductive Flux':
        return 'Kablosuz şarj';
      case 'Direct Power Line':
        return 'Doğrudan güç hattı';
      case 'Internal Arc Core':
      case 'Internal Core':
        return 'Dahili batarya';
      case 'Turbine Supply':
        return 'Şarj cihazı';
      default:
        return raw;
    }
  }
}

