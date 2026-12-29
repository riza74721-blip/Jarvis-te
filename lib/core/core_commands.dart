import '../comm/turkish_text.dart';

/// JARVIS CORE'un kendi sesli komutları: tüm görevleri durdurma, görev
/// durumu ve hafıza işlemleri. Saf Dart, test edilebilir.
enum CoreCommandKind { stopAll, resume, missionStatus, memoryOverview, memorySearch, memoryForget, memoryRemember }

class CoreCommand {
  final CoreCommandKind kind;
  final String arg;
  const CoreCommand(this.kind, [this.arg = '']);
}

String _norm(String s) =>
    trFold(s).replaceAll(RegExp(r'[.!?,;:]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim().replaceFirst(RegExp(r'^jarvis '), '');

CoreCommand? parseCoreCommand(String input) {
  final f = _norm(input);
  if (f.isEmpty) return null;

  if (RegExp(r'^(her seyi|hepsini|tum gorevleri|butun gorevleri|tum islemleri|butun islemleri|tum isleri|her sey) (durdur|kapat|dursun)$')
          .hasMatch(f) ||
      RegExp(r'^acil (dur|durdur|stop)$').hasMatch(f) ||
      f == 'her seyi durdur' ||
      f == 'tumunu durdur') {
    return const CoreCommand(CoreCommandKind.stopAll);
  }
  if (RegExp(r'^(gorevlere devam( et)?|durdurmayi kaldir|gorevleri (yeniden|tekrar) (baslat|ac)|her seye devam( et)?)$').hasMatch(f)) {
    return const CoreCommand(CoreCommandKind.resume);
  }
  if (RegExp(r'(gorevler ne durumda|gorev durumu|neler calisiyor|hangi gorevler (var|calisiyor)|gorevlerim ne durumda|aktif gorevler)')
      .hasMatch(f)) {
    return const CoreCommand(CoreCommandKind.missionStatus);
  }
  if (RegExp(r'(hafizanda ne var|benim hakkimda ne biliyorsun|neleri hatirliyorsun|hakkimda neler biliyorsun|hafizani goster)')
      .hasMatch(f)) {
    return const CoreCommand(CoreCommandKind.memoryOverview);
  }

  // Hafızaya ekleme: "şunu hatırla: ...", "şunu unutma: ..."
  final rem = RegExp(r'^(sunu |bunu )?(hatirla|unutma|aklinda tut)( ki)? (.+)$').firstMatch(f);
  if (rem != null && !f.contains('hatirlat')) {
    return CoreCommand(CoreCommandKind.memoryRemember, _tailOriginal(input, rem.group(4)!));
  }

  // Silme: "şunu unut: ...", "... unut" (unutma değil)
  final forget1 = RegExp(r'^(sunu |bunu )?unut (.+)$').firstMatch(f);
  if (forget1 != null) return CoreCommand(CoreCommandKind.memoryForget, _tailOriginal(input, forget1.group(2)!));
  final forget2 = RegExp(r'^(.+?) (bilgisini |kaydini )?unut$').firstMatch(f);
  if (forget2 != null) return CoreCommand(CoreCommandKind.memoryForget, forget2.group(1)!);

  // Arama
  final s1 = RegExp(r'^hafiza(n)?da ara (.+)$').firstMatch(f);
  if (s1 != null) return CoreCommand(CoreCommandKind.memorySearch, s1.group(2)!);
  final s2 = RegExp(r'^(.+?) (hakkinda|ile ilgili|konusunda) ne (konusmustuk|demistim|soylemistim|karar vermistik)').firstMatch(f);
  if (s2 != null) return CoreCommand(CoreCommandKind.memorySearch, s2.group(1)!);
  final s3 = RegExp(r'^(.+?) (hatirliyor musun|aklinda mi)$').firstMatch(f);
  if (s3 != null) return CoreCommand(CoreCommandKind.memorySearch, s3.group(1)!);
  return null;
}

/// Katlanmış metindeki kuyruğun asıl (Türkçe harfli) halini bulur.
String _tailOriginal(String original, String foldedTail) {
  final o = original.trim().replaceAll(RegExp(r'\s+'), ' ');
  final words = o.split(' ');
  final tailWords = foldedTail.split(' ').length;
  if (tailWords <= words.length) {
    return words.sublist(words.length - tailWords).join(' ').replaceAll(RegExp(r'^[:,\s]+'), '').trim();
  }
  return foldedTail;
}
