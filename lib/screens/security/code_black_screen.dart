import 'package:flutter/material.dart';

import '../../core/authority.dart';
import '../../services/code_black_service.dart';
import '../../services/stage7_service.dart';

/// Gizlilik perdesi (eski adı "Code Black").
///
/// 1.10.0'a kadar bu ekran sahte bir "donanım arızası / çekirdek paniği"
/// gösteriyordu ve sesle "rıza" demek yetiyordu. Bu dürüst değildi ve gerçek
/// bir koruma da sağlamıyordu. Artık ne olduğunu açıkça söyleyen siyah bir
/// perde: ekrandakini gizler, telefonu kilitlemez. Kaldırmak için düğmeye
/// basılı tutulur; kimlik koruması açıksa telefon kilidi ya da PIN istenir.
class CodeBlackScreen extends StatefulWidget {
  const CodeBlackScreen({super.key});

  @override
  State<CodeBlackScreen> createState() => _CodeBlackScreenState();
}

class _CodeBlackScreenState extends State<CodeBlackScreen> {
  final _service = CodeBlackService.instance;
  String? _note;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChange);
  }

  @override
  void dispose() {
    _service.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (!_service.isArmed && mounted) Navigator.of(context).maybePop();
    if (mounted) setState(() {});
  }

  Future<void> _lift() async {
    final ok = await Stage7Service.instance.confirmIdentity(ActionKind.securityChange, 'Gizlilik perdesini kaldır');
    if (!mounted) return;
    if (!ok) {
      setState(() => _note = 'Kimlik doğrulanmadı, perde açık kaldı.');
      return;
    }
    await _service.disarm();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_service.isArmed,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _service.recordIntruderTouch,
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.visibility_off_outlined, color: Colors.white24, size: 48),
                  const SizedBox(height: 16),
                  const Text('Gizlilik perdesi', style: TextStyle(color: Colors.white54, fontSize: 18)),
                  const SizedBox(height: 8),
                  const Text(
                    'Ekrandakiler gizlendi. Bu perde telefonu kilitlemez; gerçek koruma telefonun kendi kilididir.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white30, fontSize: 12),
                  ),
                  if (_service.breachAttemptCount > 0) ...[
                    const SizedBox(height: 12),
                    Text('Perde açıkken ekrana ${_service.breachAttemptCount} kez dokunuldu.',
                        style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                  if (_note != null) ...[
                    const SizedBox(height: 12),
                    Text(_note!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                  ],
                  const SizedBox(height: 32),
                  GestureDetector(
                    onLongPress: _lift,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(24)),
                      child: const Text('Kaldırmak için basılı tut', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
