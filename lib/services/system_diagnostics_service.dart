import 'package:flutter/services.dart';

/// Real-time hardware telemetry and specifications query service:
/// Android OS version, Device Model, RAM, ROM, Battery, and Thermals.
class SystemDiagnosticsService {
  SystemDiagnosticsService._();
  static final SystemDiagnosticsService instance = SystemDiagnosticsService._();

  static const MethodChannel _channel = MethodChannel('com.privateagent/accessibility');

  Future<Map<String, dynamic>?> getDiagnostics() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getSystemDiagnostics');
      return res;
    } catch (_) {
      return null;
    }
  }

  /// Formats hardware specifications into a natural, articulate spoken summary.
  Future<String> getDiagnosticsSpoken() async {
    final diag = await getDiagnostics();
    if (diag == null) {
      return 'Şu an cihaz donanım bilgilerine ulaşamıyorum efendim.';
    }

    final model = (diag['model'] ?? 'Cihaz').toString();
    final manufacturer = (diag['manufacturer'] ?? '').toString();
    final android = (diag['androidVersion'] ?? 'Android').toString();

    final totalRam = (diag['totalRamMb'] as num?)?.toInt() ?? 0;
    final availRam = (diag['availRamMb'] as num?)?.toInt() ?? 0;
    final totalRom = (diag['totalRomGb'] as num?)?.toInt() ?? 0;
    final freeRom = (diag['freeRomGb'] as num?)?.toInt() ?? 0;

    final battery = (diag['batteryLevel'] as num?)?.toInt() ?? -1;
    final charging = diag['isCharging'] == true;
    final temp = (diag['batteryTempC'] as num?)?.toDouble() ?? 0.0;

    final ramGb = (totalRam / 1024).toStringAsFixed(1).replaceAll('.', ',');
    final freeRamGb = (availRam / 1024).toStringAsFixed(1).replaceAll('.', ',');
    final androidTr = android.replaceAll('(API ', '(API seviyesi ');

    final sb = StringBuffer();
    sb.write('Sistem bilgileri efendim: $manufacturer $model, $androidTr çalıştırıyor. ');
    sb.write('Bellek: $ramGb GB RAM\'in $freeRamGb GB\'ı boş. ');
    sb.write('Dahili depolama: $totalRom GB\'ın $freeRom GB\'ı kullanılabilir. ');
    if (battery >= 0) {
      sb.write('Batarya yüzde $battery${charging ? ', şarj oluyor' : ''}');
      if (temp > 0) {
        sb.write(', sıcaklık ${temp.toStringAsFixed(1).replaceAll('.', ',')} derece.');
      } else {
        sb.write('.');
      }
    }

    return sb.toString();
  }
}

