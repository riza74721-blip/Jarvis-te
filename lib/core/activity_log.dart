import '../comm/turkish_text.dart';

/// Etkinlik günlüğü (Aşama 4): EVOLUTION, PREDICTION, TIME MACHINE ve zaman
/// çizelgesinin ortak kaynağı. Cihazda şifreli saklanır, buluta gitmez.
/// Mesaj içerikleri yazılmaz; yalnızca kullanıcının JARVIS'e verdiği kısa
/// komutlar (en fazla 80 harf) ve olay türü tutulur.
enum ActivityKind { command, appOpen, failure, correction, taskDone, taskFailed, decision, idea, note }

class ActivityEvent {
  final DateTime at;
  final ActivityKind kind;
  final String text;
  final String module;
  const ActivityEvent(this.at, this.kind, this.text, {this.module = ''});

  Map<String, dynamic> toJson() => {'t': at.millisecondsSinceEpoch, 'k': kind.name, 'x': text, 'm': module};
  static ActivityEvent? fromJson(Object? j) {
    if (j is! Map) return null;
    final t = j['t'];
    if (t is! int) return null;
    final k = ActivityKind.values.where((e) => e.name == j['k']).firstOrNull ?? ActivityKind.command;
    return ActivityEvent(DateTime.fromMillisecondsSinceEpoch(t), k, '${j['x'] ?? ''}', module: '${j['m'] ?? ''}');
  }
}

/// Komut metnini karşılaştırılabilir kısa biçime getirir.
String normalizeCommand(String s) {
  var f = trFold(s).replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  f = f.replaceFirst(RegExp(r'^(hey |merhaba )?(jarvis|cervis|carvis) '), '');
  return f.length > 80 ? f.substring(0, 80) : f;
}

/// Mesaj yazdırma komutlarında mesajın kendisi günlüğe girmez: yalnızca
/// komutun ilk üç kelimesi kalır ("elife mesaj gonder …").
String redactCommand(String normalized) {
  if (!RegExp(r'\b(mesaj|yaz|gonder|de ki|soyle|ilet|cevap ver|yanitla)\b').hasMatch(normalized)) return normalized;
  final w = normalized.split(' ');
  return w.length <= 3 ? normalized : '${w.take(3).join(' ')} …';
}

/// Kullanıcının JARVIS'i düzelttiği cümleler.
bool isCorrection(String s) => RegExp(
        r'^(hayir )?(yanlis anladin|oyle demedim|onu demedim|yanlis yaptin|yanlis kisi|yanlis uygulama|bunu istemedim|hayir yanlis|yanlis)( |$)')
    .hasMatch(normalizeCommand(s));

class ActivityLog {
  final int maxEvents;
  final DateTime Function() now;
  final List<ActivityEvent> _events = [];
  ActivityLog({this.maxEvents = 3000, DateTime Function()? clock}) : now = clock ?? DateTime.now;

  List<ActivityEvent> get events => List.unmodifiable(_events);

  void record(ActivityKind kind, String text, {String module = '', DateTime? at}) {
    final x = kind == ActivityKind.command || kind == ActivityKind.correction ? redactCommand(normalizeCommand(text)) : text.trim();
    _events.add(ActivityEvent(at ?? now(), kind, x.length > 120 ? x.substring(0, 120) : x, module: module));
    if (_events.length > maxEvents) _events.removeRange(0, _events.length - maxEvents);
  }

  Iterable<ActivityEvent> since(DateTime t) => _events.where((e) => !e.at.isBefore(t));
  Iterable<ActivityEvent> ofKind(ActivityKind k) => _events.where((e) => e.kind == k);

  List<Map<String, dynamic>> toJson() => _events.map((e) => e.toJson()).toList();
  void loadJson(Object? j) {
    _events.clear();
    if (j is! List) return;
    for (final e in j) {
      final a = ActivityEvent.fromJson(e);
      if (a != null) _events.add(a);
    }
  }

  void clear() => _events.clear();
}
