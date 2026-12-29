import '../comm/turkish_text.dart';
import 'deep_memory.dart' show MemoryPersistence;

/// Görsel / mekânsal hafıza (Madde 45 ve 101). Kullanıcı açıkça "hatırla"
/// dediğinde bir nesnenin SON GÖSTERİLDİĞİ yeri saklar. Sürekli video arşivi
/// tutulmaz; son görülen yer ile şu anki yer karıştırılmaz.

const _months = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

String trDateTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.day} ${_months[t.month - 1]} ${two(t.hour)}:${two(t.minute)}';
}

const _suffixes = ['larini', 'lerini', 'larimi', 'lerimi', 'imi', 'umu', 'ini', 'unu', 'yi', 'yu', 'im', 'um', 'i', 'u'];
const _soft = {'b': 'p', 'c': 'c', 'd': 't', 'g': 'k'};

/// Nesne adının karşılaştırma anahtarı: "matkabı" → "matkap", "anahtarımı" → "anahtar".
String itemKey(String phrase) {
  final words = trFold(phrase).replaceAll(RegExp(r"[’'`´]"), '').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '';
  var last = words.removeLast();
  for (final s in _suffixes) {
    if (last.endsWith(s) && last.length - s.length >= 3) {
      last = last.substring(0, last.length - s.length);
      break;
    }
  }
  final end = last[last.length - 1];
  if (_soft.containsKey(end) && last.length >= 4) last = last.substring(0, last.length - 1) + _soft[end]!;
  return [...words, last].join(' ');
}

String _displayName(String phrase) {
  final words = trLower(phrase).replaceAll(RegExp(r"[’'`´].*$"), '').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return phrase;
  return words.join(' ');
}

class SpatialItem {
  final String key;
  final String name;
  final String location;
  final DateTime at;
  final DateTime? verifiedAt;

  /// 'kamera' (görüntüden tarif edildi) ya da 'söz' (kullanıcı söyledi).
  final String source;
  final bool hasImage;

  const SpatialItem({required this.key, required this.name, required this.location, required this.at, this.verifiedAt, required this.source, this.hasImage = false});

  SpatialItem copyWith({String? location, DateTime? at, DateTime? verifiedAt, String? source, bool? hasImage}) => SpatialItem(
        key: key,
        name: name,
        location: location ?? this.location,
        at: at ?? this.at,
        verifiedAt: verifiedAt ?? this.verifiedAt,
        source: source ?? this.source,
        hasImage: hasImage ?? this.hasImage,
      );

  Map<String, Object?> toJson() => {
        'k': key,
        'n': name,
        'l': location,
        'a': at.toIso8601String(),
        'v': verifiedAt?.toIso8601String(),
        's': source,
        'i': hasImage,
      };

  static SpatialItem? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return SpatialItem(
        key: j['k'] as String,
        name: j['n'] as String,
        location: j['l'] as String,
        at: DateTime.parse(j['a'] as String),
        verifiedAt: j['v'] == null ? null : DateTime.tryParse(j['v'] as String),
        source: (j['s'] as String?) ?? 'söz',
        hasImage: j['i'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// "matkabı buraya koyduğumu hatırla" → (matkap, null: konum kameradan).
/// "anahtarı kapının yanındaki çekmeceye koydum, hatırla" → (anahtar, kapının yanındaki çekmece).
class RememberRequest {
  final String itemPhrase;
  final String? location;
  const RememberRequest(this.itemPhrase, this.location);
}

class RecallRequest {
  final String itemPhrase;
  const RecallRequest(this.itemPhrase);
}

class ForgetRequest {
  final String itemPhrase;
  const ForgetRequest(this.itemPhrase);
}

String _clean(String s) => trLower(s)
    .replaceAll(RegExp(r'[!?.…;:"]'), ' ')
    .replaceFirst(RegExp(r'^(hey )?(jarvis|cervis)[ ,]*'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(',', '')
    .trim();

const _accusativeEnd = ['ı', 'i', 'u', 'ü'];

RememberRequest? parseRemember(String input) {
  final s = _clean(input);
  final f = trFold(s);
  if (!RegExp(r'(hatirla|unutma|aklinda tut|not et)$').hasMatch(f)) return null;
  if (!RegExp(r'(koydugumu|biraktigimi|yerlestirdigimi|koydum|biraktim|yerlestirdim|duruyor|nerede oldugunu)').hasMatch(f)) return null;
  final words = s.split(' ');
  final fw = f.split(' ');
  // "buraya / şuraya / şu an buraya" → konum kameradan gelecek.
  final here = fw.indexWhere((w) => w == 'buraya' || w == 'suraya' || w == 'surada' || w == 'burada' || w == 'buraya,');
  final verb = fw.indexWhere((w) => RegExp(r'^(koydugumu|biraktigimi|yerlestirdigimi|koydum|biraktim|yerlestirdim|duruyor)').hasMatch(w));
  if (verb <= 0) return null;
  if (here >= 0 && here < verb) {
    final item = words.sublist(0, here).join(' ').trim();
    if (item.isEmpty) return null;
    return RememberRequest(item, null);
  }
  // Nesne: belirtme ekiyle biten ilk kelimeye kadar; konum: ondan fiile kadar.
  var objEnd = -1;
  for (var i = 0; i < verb; i++) {
    final w = words[i].replaceAll(RegExp(r"[’'`´]"), '');
    if (w.length >= 3 && _accusativeEnd.any(w.endsWith)) {
      objEnd = i;
      break;
    }
  }
  if (objEnd < 0 || objEnd + 1 >= verb) {
    // "matkap tezgâhın solunda duruyor, hatırla" gibi: ilk kelime nesne.
    if (verb >= 2) return RememberRequest(words[0], _trimLocation(words.sublist(1, verb).join(' ')));
    return null;
  }
  final item = words.sublist(0, objEnd + 1).join(' ');
  final loc = _trimLocation(words.sublist(objEnd + 1, verb).join(' '));
  return RememberRequest(item, loc.isEmpty ? null : loc);
}

String _trimLocation(String loc) {
  var l = loc.trim();
  // "çekmeceye" → "çekmece", "rafına" → "rafı" (yönelme eki).
  if (RegExp(r'(ya|ye)$').hasMatch(l)) {
    l = l.substring(0, l.length - 2);
  } else if (RegExp(r'[^aeıioöuü](a|e)$').hasMatch(l) && l.length > 4) {
    l = l.substring(0, l.length - 1);
    const back = {'ğ': 'k', 'b': 'p', 'd': 't', 'c': 'ç'};
    final end = l[l.length - 1];
    if (back.containsKey(end)) l = l.substring(0, l.length - 1) + back[end]!;
  }
  return l.trim();
}

RecallRequest? parseRecall(String input) {
  final s = _clean(input);
  final f = trFold(s);
  final m = RegExp(r'^(.+?) (nereye|nerede|nerde|nereye mi)( (koymustum|koymusum|koydum|biraktim|birakmistim|birakmisim|kaldi|duruyor|koymustuk))?( acaba)?$').firstMatch(f);
  if (m == null) return null;
  final words = s.split(' ');
  final n = m.group(1)!.split(' ').length;
  var item = words.sublist(0, n).join(' ').trim();
  item = item.replaceFirst(RegExp(r'^(benim|bizim|acaba)\s+'), '');
  if (item.isEmpty || item.split(' ').length > 3) return null;
  return RecallRequest(item);
}

ForgetRequest? parseSpatialForget(String input) {
  final f = trFold(_clean(input));
  final m = RegExp(r'^(.+?) (yerini unut|konumunu unut|nerede oldugunu unut)$').firstMatch(f);
  if (m == null) return null;
  final words = _clean(input).split(' ');
  return ForgetRequest(words.sublist(0, m.group(1)!.split(' ').length).join(' '));
}

class SpatialMemory {
  final MemoryPersistence persistence;
  final Map<String, SpatialItem> _items = {};
  bool _loaded = false;
  SpatialMemory({required this.persistence});

  List<SpatialItem> get items => _items.values.toList()..sort((a, b) => b.at.compareTo(a.at));

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final data = await persistence.load();
      if (data is List) {
        for (final j in data) {
          final it = SpatialItem.fromJson(j);
          if (it != null) _items[it.key] = it;
        }
      }
    } catch (_) {}
  }

  Future<void> _save() => persistence.save(_items.values.map((e) => e.toJson()).toList());

  Future<SpatialItem> remember(String itemPhrase, String location, DateTime now, {required String source, bool hasImage = false}) async {
    await load();
    final key = itemKey(itemPhrase);
    final it = SpatialItem(key: key, name: _displayName(itemPhrase), location: location, at: now, source: source, hasImage: hasImage);
    _items[key] = it;
    await _save();
    return it;
  }

  SpatialItem? find(String itemPhrase) {
    final key = itemKey(itemPhrase);
    if (key.isEmpty) return null;
    final exact = _items[key];
    if (exact != null) return exact;
    final last = key.split(' ').last;
    for (final it in items) {
      if (it.key.split(' ').last == last) return it;
    }
    return null;
  }

  Future<bool> forget(String itemPhrase) async {
    await load();
    final it = find(itemPhrase);
    if (it == null) return false;
    _items.remove(it.key);
    await _save();
    return true;
  }

  Future<void> markVerified(String key, DateTime now) async {
    final it = _items[key];
    if (it == null) return;
    _items[key] = it.copyWith(verifiedAt: now);
    await _save();
  }

  /// Cevap metni: son gösterilen yer, tarih ve "şu an orada mı bilmiyorum" ayrımı.
  static String answer(SpatialItem it, DateTime now) {
    final how = it.source == 'kamera' ? 'kamerada gösterdiğin yer' : 'söylediğin yer';
    final b = StringBuffer('En son ${trDateTime(it.at)}\'te $how: ${it.location}.');
    if (it.verifiedAt != null && it.verifiedAt!.isAfter(it.at)) {
      b.write(' Orada olduğunu ${trDateTime(it.verifiedAt!)}\'te doğruladın.');
    }
    b.write(' Bu son kaydım; şu an orada olup olmadığını bilmiyorum.');
    return b.toString();
  }
}
