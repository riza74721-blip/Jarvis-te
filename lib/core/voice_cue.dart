/// Sesten üslup ipucu (Madde 88, kısmen). Saf Dart, test edilebilir.
///
/// Ses kaydı tutulmaz ve hiçbir yere gönderilmez. Yalnızca telefonun ses
/// tanıyıcısının verdiği ses seviyesi ve konuşmanın süresi kullanılır:
/// ne kadar yüksek ve ne kadar hızlı konuşulduğu. Bu bir duygu tespiti değildir;
/// yalnızca cevabın uzunluğu ve tonu için kaba bir ipucudur.
class VoiceCue {
  final bool loud;
  final bool fast;
  final bool quiet;
  const VoiceCue({this.loud = false, this.fast = false, this.quiet = false});

  bool get isNeutral => !loud && !fast && !quiet;

  /// İstem için tek satırlık ipucu (nötrse boş).
  String promptHint() {
    if (isNeutral) return '';
    final parts = <String>[];
    if (loud) parts.add('yüksek sesle');
    if (quiet) parts.add('alçak sesle');
    if (fast) parts.add('hızlı');
    final how = parts.join(' ve ');
    final advice = (loud || fast) ? 'kısa, net ve sakin cevap ver' : 'yumuşak ve kısa cevap ver';
    return 'SES İPUCU: Kullanıcı $how konuştu (yalnızca ses seviyesi ve hızından; duygu tespiti değil). Uygunsa $advice.';
  }
}

/// Bir konuşma boyunca gelen ses seviyelerini toplar.
class VoiceCueMeter {
  final List<double> _levels = [];
  DateTime? _start;
  DateTime? _end;

  void reset() {
    _levels.clear();
    _start = null;
    _end = null;
  }

  /// Android ses tanıyıcısının RMS değeri (yaklaşık -2 … 10 dB).
  void addLevel(double rmsDb, {DateTime? now}) {
    final t = now ?? DateTime.now();
    // Sessizlik eşiğinin üstündeki değerler konuşma sayılır.
    if (rmsDb > 1.0) {
      _start ??= t;
      _end = t;
      _levels.add(rmsDb);
    }
  }

  /// Konuşma bitince: [words] tanınan kelime sayısı.
  VoiceCue finish(int words) {
    if (_levels.length < 5 || _start == null || _end == null || words < 2) return const VoiceCue();
    final sorted = [..._levels]..sort();
    final median = sorted[sorted.length ~/ 2];
    final seconds = _end!.difference(_start!).inMilliseconds / 1000.0;
    final wps = seconds <= 0.3 ? 0.0 : words / seconds;
    return VoiceCue(
      loud: median >= 8.0,
      quiet: median <= 3.0,
      fast: wps >= 3.2,
    );
  }
}
