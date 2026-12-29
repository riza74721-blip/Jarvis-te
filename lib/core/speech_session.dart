import '../comm/turkish_text.dart';

/// Doğal konuşma kesintisi (Madde 104). Saf Dart, test edilebilir.
///
/// JARVIS uzun bir cevabı cümle gruplarına bölerek okur. Böylece sözü
/// kesildiğinde nerede kaldığını bilir: "devam et" kaldığı yerden sürer,
/// "baştan anlat" baştan okur, "orayı tekrar söyle" son parçayı tekrarlar.
/// Kesilen bir konuşmanın kuyruktaki parçaları bir daha kendiliğinden çalmaz.

/// Metni cümlelere, cümleleri de en çok [maxChars] uzunluğunda parçalara böler.
List<String> splitForSpeech(String text, {int maxChars = 220}) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return const [];
  // Cümle sonu: . ! ? … ardından boşluk. "3.5" gibi sayıları bölmez.
  final sentences = <String>[];
  final re = RegExp(r'(?<=[.!?…])\s+(?=\S)');
  for (final s in clean.split(re)) {
    final t = s.trim();
    if (t.isNotEmpty) sentences.add(t);
  }
  final chunks = <String>[];
  var cur = StringBuffer();
  for (final s in sentences) {
    if (s.length > maxChars) {
      if (cur.isNotEmpty) {
        chunks.add(cur.toString());
        cur = StringBuffer();
      }
      chunks.addAll(_splitLong(s, maxChars));
      continue;
    }
    if (cur.isNotEmpty && cur.length + 1 + s.length > maxChars) {
      chunks.add(cur.toString());
      cur = StringBuffer();
    }
    if (cur.isNotEmpty) cur.write(' ');
    cur.write(s);
  }
  if (cur.isNotEmpty) chunks.add(cur.toString());
  return chunks;
}

List<String> _splitLong(String s, int maxChars) {
  final out = <String>[];
  var cur = StringBuffer();
  for (final part in s.split(RegExp(r'(?<=[,;:])\s+|\s+'))) {
    if (cur.isNotEmpty && cur.length + 1 + part.length > maxChars) {
      out.add(cur.toString());
      cur = StringBuffer();
    }
    if (cur.isNotEmpty) cur.write(' ');
    cur.write(part);
  }
  if (cur.isNotEmpty) out.add(cur.toString());
  return out;
}

/// Son konuşulan cevabın durumu.
class SpeechSession {
  List<String> chunks = const [];
  String text = '';

  /// Henüz sonuna kadar okunmamış ilk parça.
  int nextIndex = 0;

  /// En son okunmaya başlanan parça (-1: hiç).
  int lastStarted = -1;

  /// Söz kesildi mi (kullanıcı dokundu / dur dedi)?
  bool interrupted = false;

  DateTime? startedAt;

  bool get isEmpty => chunks.isEmpty;
  bool get hasRemaining => nextIndex < chunks.length;
  bool get finished => chunks.isNotEmpty && nextIndex >= chunks.length;

  void begin(String fullText, List<String> parts, {DateTime? now}) {
    text = fullText;
    chunks = List.unmodifiable(parts);
    nextIndex = 0;
    lastStarted = -1;
    interrupted = false;
    startedAt = now ?? DateTime.now();
  }

  void chunkStarted(int i) => lastStarted = i;

  void chunkDone(int i) {
    if (i + 1 > nextIndex) nextIndex = i + 1;
  }

  void interrupt() {
    if (hasRemaining) interrupted = true;
  }

  void clear() {
    chunks = const [];
    text = '';
    nextIndex = 0;
    lastStarted = -1;
    interrupted = false;
  }

  /// Son okunmaya başlanan (ya da en son biten) parça.
  String? get lastChunk {
    if (chunks.isEmpty) return null;
    final i = lastStarted >= 0 ? lastStarted : (nextIndex - 1);
    if (i < 0 || i >= chunks.length) return null;
    return chunks[i];
  }

  List<String> remaining() => chunks.sublist(nextIndex.clamp(0, chunks.length));
}

enum InterruptKind { stop, silence, skip, shorten, resume, restart, repeatLast, changeTopic, hold, listenToMe }

String _norm(String s) => trFold(s)
    .replaceAll(RegExp(r'[.!?,;:]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceFirst(RegExp(r'^(jarvis|cervis) '), '')
    .replaceFirst(RegExp(r' (jarvis|cervis)$'), '');

/// Kısa kesinti komutlarını tanır. Uzun cümleler (ör. "devam et ve Elif'e yaz")
/// kesinti sayılmaz; normal komut olarak işlenir.
InterruptKind? parseInterruption(String input) {
  final f = _norm(input);
  if (f.isEmpty || f.split(' ').length > 6) return null;
  bool m(String pattern) => RegExp('^(?:$pattern)\$').hasMatch(f);

  if (m(r'(bir|1) (dakika|saniye)( bekle)?|bekle( bir dakika| biraz)?|dur bir (dakika|saniye)|az bekle')) {
    return InterruptKind.hold;
  }
  if (m(r'(beni )?dinle|beni dinler misin|bir sey (diyecegim|soyleyecegim)|sozunu kesiyorum|bir sey sorabilir miyim')) {
    return InterruptKind.listenToMe;
  }
  if (m(r'dur|durdur|kes|tamam dur|dur dur')) return InterruptKind.stop;
  if (m(r'sus|sessiz ol|sus biraz|biraz sus|kapa ceneni|sesini kes')) return InterruptKind.silence;
  if (m(r'gec|atla|bunu gec|bunu atla|sonrakine gec|sonraki|devamina gec|o kismi gec')) return InterruptKind.skip;
  if (m(r'kisalt|kisa kes|kisaca|kisaca anlat|kisaca soyle|ozetle|ozet gec|uzatma|kisa tut')) return InterruptKind.shorten;
  if (m(r'devam( et)?|devam edebilirsin|sen devam et|kaldigin yerden devam( et)?|anlatmaya devam( et)?|devam eder misin')) {
    return InterruptKind.resume;
  }
  if (m(r'bastan (anlat|basla|soyle|al|oku)|en bastan( anlat)?|tekrar bastan( anlat)?|yeniden anlat|bastan')) {
    return InterruptKind.restart;
  }
  if (m(r'oray(i|a) tekrar (soyle|anlat)|son (soyledigini|kismi) tekrar(la| soyle)|tekrar (soyle|eder misin|et)|'
      r'ne dedin|anlamadim( tekrar( soyle)?)?|bir daha soyle|son cumleyi tekrarla')) {
    return InterruptKind.repeatLast;
  }
  if (m(r'konuyu degistir|baska (bir )?konu(ya gecelim)?|konuyu kapat|bu konuyu birak|konu degistir')) {
    return InterruptKind.changeTopic;
  }
  return null;
}

/// Bir kesinti komutunun ne yapacağı.
class InterruptPlan {
  /// Okunacak parçalar (boşsa hiçbir şey okunmaz).
  final List<String> speak;

  /// Kısaltma istendi: [speak] yerine özetlenecek metin.
  final String? toShorten;

  /// Konuşmadan sonra kullanıcıyı dinlemeye geç (saniye). null: varsayılan.
  final int? listenSeconds;

  /// Tamamen beklemeye geç (dinleme penceresi açma).
  final bool standDown;

  /// Kısa sözlü onay (okunacak parçadan önce).
  final String? ack;

  /// Oturumu sıfırla (konu değişti).
  final bool clearSession;

  /// Okumaya başlanacak parça (oturum içindeki sıra).
  final int startIndex;

  const InterruptPlan({
    this.speak = const [],
    this.toShorten,
    this.listenSeconds,
    this.standDown = false,
    this.ack,
    this.clearSession = false,
    this.startIndex = 0,
  });
}

/// Komutu ve oturumu alıp ne yapılacağına karar verir. Oturum değiştirilmez.
InterruptPlan planInterruption(InterruptKind kind, SpeechSession s) {
  switch (kind) {
    case InterruptKind.stop:
      return const InterruptPlan(listenSeconds: null);
    case InterruptKind.silence:
      return const InterruptPlan(standDown: true);
    case InterruptKind.hold:
      return const InterruptPlan(ack: 'Bekliyorum.', listenSeconds: 30);
    case InterruptKind.listenToMe:
      return const InterruptPlan(ack: 'Dinliyorum.', listenSeconds: 20);
    case InterruptKind.changeTopic:
      return const InterruptPlan(ack: 'Tamam, konuyu kapattım. Ne konuşalım?', clearSession: true, listenSeconds: 15);
    case InterruptKind.resume:
      if (s.isEmpty || !s.hasRemaining) {
        return InterruptPlan(ack: s.isEmpty ? 'Devam edecek bir konuşmamız yok.' : 'Anlatacaklarım bu kadardı.');
      }
      return InterruptPlan(speak: s.remaining(), startIndex: s.nextIndex);
    case InterruptKind.skip:
      if (s.isEmpty || !s.hasRemaining) {
        return const InterruptPlan(ack: 'Geçilecek bir şey kalmadı.');
      }
      final from = s.nextIndex + 1;
      if (from >= s.chunks.length) return const InterruptPlan(ack: 'Tamam, geçtim. Anlatacaklarım bu kadardı.');
      return InterruptPlan(speak: s.chunks.sublist(from), startIndex: from);
    case InterruptKind.restart:
      if (s.isEmpty) return const InterruptPlan(ack: 'Baştan anlatacağım bir konuşma yok.');
      return InterruptPlan(speak: s.chunks, startIndex: 0);
    case InterruptKind.repeatLast:
      final last = s.lastChunk;
      if (last == null) return const InterruptPlan(ack: 'Henüz bir şey söylemedim.');
      final i = s.lastStarted >= 0 ? s.lastStarted : s.nextIndex - 1;
      return InterruptPlan(speak: [last], startIndex: i);
    case InterruptKind.shorten:
      if (s.isEmpty) return const InterruptPlan(ack: 'Kısaltacağım bir konuşma yok.');
      final rest = s.hasRemaining ? s.remaining().join(' ') : s.text;
      return InterruptPlan(toShorten: rest);
  }
}

/// Yapay zekâ ulaşılamazsa kısaltma: her parçanın ilk cümlesi, en çok 3 cümle.
String fallbackShorten(String text) {
  final sentences = text
      .split(RegExp(r'(?<=[.!?…])\s+'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (sentences.length <= 2) return sentences.join(' ');
  return [sentences.first, if (sentences.length > 3) sentences[sentences.length ~/ 2], sentences.last].join(' ');
}
