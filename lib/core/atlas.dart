import 'dart:convert';
import 'dart:math' as math;

/// ATLAS küresel gözlem (Madde 60–72, 86). Bu dosya yalnızca gelen veriyi
/// çözer ve konuşma metnine çevirir; ağ işi Stage6Service'tedir.
///
/// Kurallar:
/// - Her cevapta kaynak ve verinin saati söylenir.
/// - Veri yoksa ya da çözülemiyorsa uydurulmaz, açıkça söylenir.
/// - Deprem tahmini yapılmaz.
/// - Haber başlıkları kaynağın kendi ifadesidir, doğrulanmamış diye işaretlenir.

class AtlasResult {
  final String speak;
  final String? detail;
  final String source;
  final DateTime? dataTime;
  const AtlasResult(this.speak, {this.detail, required this.source, this.dataTime});
}

String _two(int v) => v.toString().padLeft(2, '0');
String hhmm(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';
String dayMonth(DateTime t) => '${t.day} ${_months[t.month - 1]}';
const _months = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// "3 dakika önce", "2 saat önce".
String agoText(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inSeconds < 0) return 'az önce';
  if (d.inMinutes < 1) return 'az önce';
  if (d.inMinutes < 60) return '${d.inMinutes} dakika önce';
  if (d.inHours < 24) return '${d.inHours} saat önce';
  return '${d.inDays} gün önce';
}

double? _num(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim().replaceAll(',', '.'));
  return null;
}

String _fmt1(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// Türkçe sayı: 1234.5 -> "1.234,50".
String trMoney(double v, {int digits = 2}) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(digits).split('.');
  final buf = StringBuffer();
  final s = parts[0];
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${neg ? '-' : ''}$buf${digits > 0 ? ',${parts[1]}' : ''}';
}

// ---------------------------------------------------------------- Deprem

class Quake {
  final double magnitude;
  final String place;
  final DateTime time; // yerel saat
  final double depthKm;
  final double lat;
  final double lon;
  const Quake({required this.magnitude, required this.place, required this.time, required this.depthKm, required this.lat, required this.lon});
}

const kQuakeNoPrediction =
    'Depremi kimse önceden tahmin edemiyor, ben de etmiyorum. Olmuş depremleri AFAD ve USGS kayıtlarından söyleyebilirim.';

/// AFAD olay listesi (deprem.afad.gov.tr apiv2/event/filter). Sayılar metin
/// olarak gelebiliyor; tarih Türkiye saatiyle.
List<Quake> parseAfadQuakes(String body) {
  final out = <Quake>[];
  final data = jsonDecode(body);
  if (data is! List) return out;
  for (final e in data) {
    if (e is! Map) continue;
    final mag = _num(e['magnitude']);
    final lat = _num(e['latitude']);
    final lon = _num(e['longitude']);
    final t = DateTime.tryParse('${e['date'] ?? ''}');
    if (mag == null || lat == null || lon == null || t == null) continue;
    final place = [e['location'], e['district'], e['province']]
        .whereType<String>()
        .map((s) => s.trim())
        .firstWhere((s) => s.isNotEmpty, orElse: () => '${_fmt1(lat)}, ${_fmt1(lon)}');
    out.add(Quake(magnitude: mag, place: place, time: t, depthKm: _num(e['depth']) ?? 0, lat: lat, lon: lon));
  }
  out.sort((a, b) => b.time.compareTo(a.time));
  return out;
}

/// USGS GeoJSON akışı. Zaman UTC milisaniye; yerel saate çevrilir.
List<Quake> parseUsgsQuakes(String body) {
  final out = <Quake>[];
  final data = jsonDecode(body);
  final feats = data is Map ? data['features'] : null;
  if (feats is! List) return out;
  for (final f in feats) {
    if (f is! Map) continue;
    final p = f['properties'];
    final g = f['geometry'];
    if (p is! Map || g is! Map) continue;
    final c = g['coordinates'];
    final mag = _num(p['mag']);
    final ms = p['time'];
    if (mag == null || ms is! num || c is! List || c.length < 2) continue;
    out.add(Quake(
      magnitude: mag,
      place: '${p['place'] ?? ''}'.trim(),
      time: DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true).toLocal(),
      depthKm: c.length > 2 ? (_num(c[2]) ?? 0) : 0,
      lat: _num(c[1]) ?? 0,
      lon: _num(c[0]) ?? 0,
    ));
  }
  out.sort((a, b) => b.time.compareTo(a.time));
  return out;
}

/// "İzmir'de", "Ege'de" gibi bir yer adı verilirse yalnızca yer adında geçenler.
List<Quake> filterQuakes(List<Quake> all, {String? placeWord, double minMag = 0}) {
  final w = placeWord == null ? null : foldTr(placeWord);
  return all.where((q) => q.magnitude >= minMag && (w == null || foldTr(q.place).contains(w))).toList();
}

AtlasResult quakeReport(List<Quake> list, {required DateTime now, required String source, String? placeWord, int hours = 24}) {
  final where = placeWord == null ? '' : '$placeWord çevresinde ';
  if (list.isEmpty) {
    return AtlasResult('$source kayıtlarında son $hours saatte ${where}bu büyüklükte deprem yok. Kontrol saati ${hhmm(now)}.',
        source: source, dataTime: now);
  }
  final biggest = list.reduce((a, b) => a.magnitude >= b.magnitude ? a : b);
  final last = list.first;
  final b = StringBuffer('$source kayıtlarında son $hours saatte $where${list.length} deprem var. ');
  b.write('En büyüğü ${_fmt1(biggest.magnitude)}, ${biggest.place}, ${hhmm(biggest.time)}. ');
  if (!identical(last, biggest)) {
    b.write('En sonuncusu ${_fmt1(last.magnitude)}, ${last.place}, ${agoText(last.time, now)}.');
  }
  final detail = StringBuffer('Kaynak: $source · kontrol ${hhmm(now)}\n\n');
  for (final q in list.take(40)) {
    detail.writeln('${_fmt1(q.magnitude)}  ${dayMonth(q.time)} ${hhmm(q.time)}  ${q.place}  (${q.depthKm.round()} km)');
  }
  detail.writeln('\nDeprem tahmini yapılmaz; bu liste olmuş depremlerin kaydıdır.');
  return AtlasResult(b.toString().trim(), detail: detail.toString(), source: source, dataTime: now);
}

// ---------------------------------------------------------------- Hava

class GeoPlace {
  final String name;
  final double lat;
  final double lon;
  final String? admin;
  const GeoPlace(this.name, this.lat, this.lon, {this.admin});
  Map<String, dynamic> toJson() => {'name': name, 'lat': lat, 'lon': lon, 'admin': admin};
  factory GeoPlace.fromJson(Map<String, dynamic> j) =>
      GeoPlace('${j['name']}', (_num(j['lat']) ?? 0), (_num(j['lon']) ?? 0), admin: j['admin'] as String?);
}

/// Open-Meteo yer arama cevabı.
GeoPlace? parseGeocode(String body) {
  final data = jsonDecode(body);
  final r = data is Map ? data['results'] : null;
  if (r is! List || r.isEmpty || r.first is! Map) return null;
  final m = r.first as Map;
  final lat = _num(m['latitude']);
  final lon = _num(m['longitude']);
  if (lat == null || lon == null) return null;
  return GeoPlace('${m['name']}', lat, lon, admin: m['admin1'] as String?);
}

/// WMO hava kodu -> Türkçe.
String weatherCodeTr(int code) {
  if (code == 0) return 'açık';
  if (code <= 2) return 'parçalı bulutlu';
  if (code == 3) return 'kapalı';
  if (code == 45 || code == 48) return 'sisli';
  if (code >= 51 && code <= 57) return 'çiseleyen yağmurlu';
  if (code >= 61 && code <= 67) return 'yağmurlu';
  if (code >= 71 && code <= 77) return 'karlı';
  if (code >= 80 && code <= 82) return 'sağanak yağışlı';
  if (code == 85 || code == 86) return 'kar sağanaklı';
  if (code >= 95) return 'gök gürültülü fırtınalı';
  return 'bilinmeyen durumda';
}

class WeatherDay {
  final DateTime date;
  final double max;
  final double min;
  final int code;
  final int? rainChance;
  const WeatherDay(this.date, this.max, this.min, this.code, this.rainChance);
}

class Weather {
  final double? temp;
  final int? code;
  final double? wind;
  final DateTime? time;
  final List<WeatherDay> days;
  const Weather({this.temp, this.code, this.wind, this.time, this.days = const []});
}

Weather? parseOpenMeteo(String body) {
  final data = jsonDecode(body);
  if (data is! Map) return null;
  final cur = data['current'];
  final daily = data['daily'];
  final days = <WeatherDay>[];
  if (daily is Map) {
    final t = daily['time'];
    final mx = daily['temperature_2m_max'];
    final mn = daily['temperature_2m_min'];
    final wc = daily['weather_code'];
    final pr = daily['precipitation_probability_max'];
    if (t is List && mx is List && mn is List && wc is List) {
      for (var i = 0; i < t.length && i < mx.length && i < mn.length && i < wc.length; i++) {
        final d = DateTime.tryParse('${t[i]}');
        final a = _num(mx[i]);
        final b = _num(mn[i]);
        final c = _num(wc[i]);
        if (d == null || a == null || b == null || c == null) continue;
        days.add(WeatherDay(d, a, b, c.toInt(), pr is List && i < pr.length ? _num(pr[i])?.round() : null));
      }
    }
  }
  if (cur is! Map && days.isEmpty) return null;
  return Weather(
    temp: cur is Map ? _num(cur['temperature_2m']) : null,
    code: cur is Map ? _num(cur['weather_code'])?.toInt() : null,
    wind: cur is Map ? _num(cur['wind_speed_10m']) : null,
    time: cur is Map ? DateTime.tryParse('${cur['time']}') : null,
    days: days,
  );
}

/// dayOffset: 0 bugün, 1 yarın, 2 öbür gün.
AtlasResult weatherReport(GeoPlace p, Weather w, {required DateTime now, int dayOffset = 0}) {
  const src = 'Open-Meteo';
  final b = StringBuffer();
  if (dayOffset == 0 && w.temp != null && w.code != null) {
    b.write('${p.name}: şu an ${w.temp!.round()} derece, ${weatherCodeTr(w.code!)}');
    if (w.wind != null) b.write(', rüzgâr saatte ${w.wind!.round()} km');
    b.write('. ');
  }
  final target = DateTime(now.year, now.month, now.day).add(Duration(days: dayOffset));
  WeatherDay? day;
  for (final d in w.days) {
    if (d.date.year == target.year && d.date.month == target.month && d.date.day == target.day) day = d;
  }
  if (day != null) {
    final label = dayOffset == 0 ? 'Bugün' : (dayOffset == 1 ? 'Yarın' : dayMonth(day.date));
    if (b.isEmpty) b.write('${p.name}: ');
    b.write('$label en yüksek ${day.max.round()}, en düşük ${day.min.round()} derece, ${weatherCodeTr(day.code)}');
    if (day.rainChance != null && day.rainChance! >= 30) b.write(', yağış ihtimali yüzde ${day.rainChance}');
    b.write('.');
  }
  if (b.isEmpty) return AtlasResult('${p.name} için o güne ait tahmin gelmedi.', source: src, dataTime: now);
  final detail = StringBuffer('Kaynak: $src · ${p.name}${p.admin != null ? ' (${p.admin})' : ''} · ${hhmm(now)}\n\n');
  for (final d in w.days) {
    detail.writeln('${dayMonth(d.date)}: ${d.min.round()}–${d.max.round()} °C, ${weatherCodeTr(d.code)}'
        '${d.rainChance != null ? ', yağış %${d.rainChance}' : ''}');
  }
  detail.writeln('\nTahmindir, değişebilir.');
  return AtlasResult(b.toString().trim(), detail: detail.toString(), source: src, dataTime: now);
}

// ---------------------------------------------------------------- Döviz

class FxRate {
  final String code;
  final String name;
  final int unit;
  final double? buy;
  final double? sell;
  const FxRate(this.code, this.name, this.unit, this.buy, this.sell);
}

class FxTable {
  final String date; // TCMB'nin yazdığı tarih
  final Map<String, FxRate> rates;
  const FxTable(this.date, this.rates);
}

String _unescape(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&apos;', "'")
    .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)));

String? _tag(String xml, String name) {
  final m = RegExp('<$name(?:\\s[^>]*)?>([\\s\\S]*?)</$name>', caseSensitive: false).firstMatch(xml);
  if (m == null) return null;
  var v = m.group(1)!.trim();
  final cdata = RegExp(r'^<!\[CDATA\[([\s\S]*?)\]\]>$').firstMatch(v);
  if (cdata != null) v = cdata.group(1)!;
  return _unescape(v.replaceAll(RegExp(r'<[^>]+>'), '')).trim();
}

/// TCMB gösterge niteliğindeki kurlar (tcmb.gov.tr/kurlar/today.xml).
FxTable? parseTcmbXml(String xml) {
  final date = RegExp(r'Tarih="([^"]+)"').firstMatch(xml)?.group(1) ?? '';
  final rates = <String, FxRate>{};
  for (final m in RegExp(r'<Currency[^>]*Kod="([A-Z]{3})"[^>]*>([\s\S]*?)</Currency>').allMatches(xml)) {
    final body = m.group(2)!;
    final code = m.group(1)!;
    rates[code] = FxRate(code, _tag(body, 'Isim') ?? code, int.tryParse(_tag(body, 'Unit') ?? '1') ?? 1,
        _num(_tag(body, 'ForexBuying')), _num(_tag(body, 'ForexSelling')));
  }
  if (rates.isEmpty) return null;
  return FxTable(date, rates);
}

const kFxWords = {
  'dolar': 'USD', 'euro': 'EUR', 'avro': 'EUR', 'sterlin': 'GBP', 'pound': 'GBP', 'frank': 'CHF',
  'yen': 'JPY', 'ruble': 'RUB', 'riyal': 'SAR', 'manat': 'AZN', 'kanada': 'CAD', 'avustralya': 'AUD',
};

AtlasResult fxReport(FxTable t, List<String> codes, {required DateTime now}) {
  const src = 'TCMB gösterge kurları';
  final want = codes.isEmpty ? const ['USD', 'EUR', 'GBP'] : codes;
  final parts = <String>[];
  for (final c in want) {
    final r = t.rates[c];
    if (r == null || r.sell == null) continue;
    final per = r.unit > 1 ? '${r.unit} ${r.name}' : r.name;
    parts.add('$per ${trMoney(r.sell! / 1)} lira');
  }
  if (parts.isEmpty) return AtlasResult('TCMB listesinde bu para birimini bulamadım.', source: src, dataTime: now);
  final detail = StringBuffer('Kaynak: $src · ${t.date}\nDöviz satış, TL\n\n');
  for (final r in t.rates.values) {
    if (r.sell == null) continue;
    detail.writeln('${r.code}  ${r.unit > 1 ? '${r.unit} ' : ''}${r.name}: alış ${r.buy == null ? '-' : trMoney(r.buy!, digits: 4)} · satış ${trMoney(r.sell!, digits: 4)}');
  }
  detail.writeln('\nBunlar TCMB\'nin günlük gösterge kurlarıdır; bankanın ve döviz bürosunun fiyatı farklıdır.');
  return AtlasResult('${t.date} TCMB kuru: ${parts.join(', ')}. Banka fiyatı farklı olabilir.',
      detail: detail.toString(), source: src, dataTime: now);
}

/// CoinGecko simple/price cevabı: {"bitcoin":{"usd":..,"try":..}}
AtlasResult? cryptoReport(String body, {required DateTime now}) {
  final data = jsonDecode(body);
  if (data is! Map || data.isEmpty) return null;
  const names = {'bitcoin': 'Bitcoin', 'ethereum': 'Ethereum'};
  final parts = <String>[];
  data.forEach((k, v) {
    if (v is! Map) return;
    final tl = _num(v['try']);
    final usd = _num(v['usd']);
    if (tl == null && usd == null) return;
    parts.add('${names[k] ?? k} ${usd != null ? '${trMoney(usd, digits: 0)} dolar' : ''}'
        '${tl != null ? ' (${trMoney(tl, digits: 0)} lira)' : ''}');
  });
  if (parts.isEmpty) return null;
  return AtlasResult('CoinGecko, ${hhmm(now)}: ${parts.join(', ')}. Fiyat her an değişir.', source: 'CoinGecko', dataTime: now);
}

// ---------------------------------------------------------------- Haber

class NewsItem {
  final String title;
  final String link;
  final DateTime? date;
  final String source;
  const NewsItem(this.title, this.link, this.date, this.source);
}

DateTime? _rfc822(String? s) {
  if (s == null) return null;
  final iso = DateTime.tryParse(s);
  if (iso != null) return iso.toLocal();
  final m = RegExp(r'(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{4}|GMT|UTC|Z)?').firstMatch(s);
  if (m == null) return null;
  const mon = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
  final mi = mon.indexOf(m.group(2)!.toLowerCase());
  if (mi < 0) return null;
  var t = DateTime.utc(int.parse(m.group(3)!), mi + 1, int.parse(m.group(1)!), int.parse(m.group(4)!), int.parse(m.group(5)!),
      int.tryParse(m.group(6) ?? '') ?? 0);
  final z = m.group(7);
  if (z != null && (z.startsWith('+') || z.startsWith('-'))) {
    final sign = z.startsWith('-') ? -1 : 1;
    final off = Duration(hours: int.parse(z.substring(1, 3)), minutes: int.parse(z.substring(3, 5)));
    t = sign > 0 ? t.subtract(off) : t.add(off);
  }
  return t.toLocal();
}

/// RSS 2.0 ve RDF/Atom'un yaygın biçimleri.
List<NewsItem> parseRss(String xml, String source) {
  final out = <NewsItem>[];
  final items = RegExp(r'<(item|entry)[\s>][\s\S]*?</\1>', caseSensitive: false).allMatches(xml);
  for (final m in items) {
    final it = m.group(0)!;
    final title = _tag(it, 'title');
    if (title == null || title.isEmpty) continue;
    var link = _tag(it, 'link') ?? '';
    if (link.isEmpty) link = RegExp(r'<link[^>]*href="([^"]+)"').firstMatch(it)?.group(1) ?? '';
    final date = _rfc822(_tag(it, 'pubDate') ?? _tag(it, 'dc:date') ?? _tag(it, 'updated') ?? _tag(it, 'published'));
    out.add(NewsItem(title, link, date, source));
  }
  return out;
}

class NewsFeed {
  final String name;
  final String url;
  const NewsFeed(this.name, this.url);
  Map<String, String> toJson() => {'name': name, 'url': url};
}

/// Varsayılan akışlar: herkese açık RSS. Kullanıcı ekleyip çıkarabilir.
const kDefaultFeeds = [
  NewsFeed('BBC Türkçe', 'https://feeds.bbci.co.uk/turkce/rss.xml'),
  NewsFeed('DW Türkçe', 'https://rss.dw.com/rdf/rss-tur-all'),
  NewsFeed('Anadolu Ajansı', 'https://www.aa.com.tr/tr/rss/default?cat=guncel'),
];

AtlasResult newsReport(List<NewsItem> items, {required DateTime now, List<String> failed = const [], int speakCount = 5}) {
  final sorted = [...items]..sort((a, b) => (b.date ?? DateTime(1970)).compareTo(a.date ?? DateTime(1970)));
  if (sorted.isEmpty) {
    return AtlasResult(
        failed.isEmpty ? 'Haber akışlarından başlık gelmedi.' : 'Haber akışlarına ulaşamadım: ${failed.join(', ')}.',
        source: 'RSS', dataTime: now);
  }
  final top = sorted.take(speakCount).toList();
  final b = StringBuffer('Son başlıklar, kaynaklarının kendi ifadesiyle: ');
  for (var i = 0; i < top.length; i++) {
    b.write('${top[i].source}: ${top[i].title}${i == top.length - 1 ? '.' : '. '}');
  }
  if (failed.isNotEmpty) b.write(' Ulaşamadığım kaynak: ${failed.join(', ')}.');
  final detail = StringBuffer('Başlıklar kaynak sitelerin kendi ifadesidir, JARVIS doğrulamadı.\n\n');
  for (final n in sorted.take(60)) {
    detail.writeln('• ${n.title}\n  ${n.source}${n.date != null ? ' · ${dayMonth(n.date!)} ${hhmm(n.date!)}' : ''}\n  ${n.link}');
  }
  return AtlasResult(b.toString(), detail: detail.toString(), source: 'RSS', dataTime: now);
}

// ---------------------------------------------------------------- Uzay

class IssFix {
  final double lat;
  final double lon;
  final double? altitudeKm;
  final double? velocityKmh;
  final DateTime time;
  const IssFix(this.lat, this.lon, this.altitudeKm, this.velocityKmh, this.time);
}

/// wheretheiss.at /v1/satellites/25544 cevabı.
IssFix? parseIss(String body) {
  final m = jsonDecode(body);
  if (m is! Map) return null;
  final lat = _num(m['latitude']);
  final lon = _num(m['longitude']);
  final ts = _num(m['timestamp']);
  if (lat == null || lon == null || ts == null) return null;
  return IssFix(lat, lon, _num(m['altitude']), _num(m['velocity']),
      DateTime.fromMillisecondsSinceEpoch((ts * 1000).round(), isUtc: true).toLocal());
}

/// İki nokta arası büyük daire uzaklığı, km.
double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.sqrt(a.toDouble()));
}

String _ns(double lat) => lat >= 0 ? 'kuzey' : 'güney';
String _ew(double lon) => lon >= 0 ? 'doğu' : 'batı';

AtlasResult issReport(IssFix f, {required DateTime now, GeoPlace? home}) {
  final b = StringBuffer('Uluslararası Uzay İstasyonu ${hhmm(f.time)} itibarıyla '
      '${_fmt1(f.lat.abs())} ${_ns(f.lat)}, ${_fmt1(f.lon.abs())} ${_ew(f.lon)} üzerinde');
  if (f.altitudeKm != null) b.write(', ${f.altitudeKm!.round()} km yükseklikte');
  b.write('.');
  if (home != null) {
    final d = haversineKm(home.lat, home.lon, f.lat, f.lon);
    b.write(' ${home.name} şehrine uzaklığı yaklaşık ${trMoney(d, digits: 0)} km.');
  }
  return AtlasResult(b.toString(), source: 'wheretheiss.at', dataTime: f.time);
}

// ---------------------------------------------------------------- Gemi (AIS)

class ShipFix {
  final int mmsi;
  final String name;
  final double lat;
  final double lon;
  final double? speedKn;
  final DateTime? time;
  const ShipFix(this.mmsi, this.name, this.lat, this.lon, this.speedKn, this.time);
}

/// aisstream.io PositionReport iletisi.
ShipFix? parseAisMessage(String body) {
  final m = jsonDecode(body);
  if (m is! Map || m['MessageType'] != 'PositionReport') return null;
  final meta = m['MetaData'];
  final msg = m['Message'];
  if (meta is! Map) return null;
  final mmsi = _num(meta['MMSI']);
  final lat = _num(meta['latitude']);
  final lon = _num(meta['longitude']);
  if (mmsi == null || lat == null || lon == null) return null;
  final pr = msg is Map ? msg['PositionReport'] : null;
  final t = DateTime.tryParse('${meta['time_utc'] ?? ''}'.replaceAll(' +0000 UTC', 'Z').replaceFirst(' ', 'T'));
  return ShipFix(mmsi.toInt(), '${meta['ShipName'] ?? ''}'.trim(), lat, lon, pr is Map ? _num(pr['Sog']) : null, t?.toLocal());
}

class GeoBox {
  final String name;
  final double south, west, north, east;
  const GeoBox(this.name, this.south, this.west, this.north, this.east);
  List<List<double>> get aisBox => [
        [south, west],
        [north, east]
      ];
}

const kSeaBoxes = {
  'bogaz': GeoBox('İstanbul Boğazı', 40.97, 28.95, 41.25, 29.16),
  'istanbul': GeoBox('İstanbul Boğazı', 40.97, 28.95, 41.25, 29.16),
  'canakkale': GeoBox('Çanakkale Boğazı', 40.0, 26.1, 40.5, 26.8),
  'marmara': GeoBox('Marmara Denizi', 40.3, 26.9, 41.1, 29.9),
  'izmir': GeoBox('İzmir Körfezi', 38.35, 26.6, 38.75, 27.2),
  'mersin': GeoBox('Mersin açıkları', 36.5, 34.3, 36.9, 34.9),
};

AtlasResult shipReport(List<ShipFix> fixes, GeoBox box, {required DateTime now, required int seconds}) {
  final byShip = <int, ShipFix>{};
  for (final f in fixes) {
    byShip[f.mmsi] = f;
  }
  final ships = byShip.values.toList();
  if (ships.isEmpty) {
    return AtlasResult('${box.name} için $seconds saniyede AIS konum bildirimi gelmedi. Bu, orada gemi olmadığı anlamına gelmez.',
        source: 'aisstream.io (AIS)', dataTime: now);
  }
  final moving = ships.where((s) => (s.speedKn ?? 0) >= 1).length;
  final named = ships.where((s) => s.name.isNotEmpty).take(5).map((s) => s.name).join(', ');
  final detail = StringBuffer('Kaynak: aisstream.io · ${box.name} · $seconds sn dinleme · ${hhmm(now)}\n\n');
  for (final s in ships) {
    detail.writeln('${s.name.isEmpty ? 'adı yok' : s.name} (MMSI ${s.mmsi})  ${s.speedKn == null ? '' : '${_fmt1(s.speedKn!)} knot'}');
  }
  detail.writeln('\nYalnızca AIS yayını yapan ve bu sürede bildirim gönderen gemiler görünür.');
  return AtlasResult(
      '${box.name}: $seconds saniyede ${ships.length} gemiden AIS bildirimi geldi, $moving tanesi hareket halinde.'
      '${named.isEmpty ? '' : ' Bazıları: $named.'}',
      detail: detail.toString(),
      source: 'aisstream.io (AIS)',
      dataTime: now);
}

// ---------------------------------------------------------------- Yardımcı

String foldTr(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u')
    .replaceAll('â', 'a')
    .replaceAll('î', 'i')
    .replaceAll('û', 'u')
    .replaceAll('\u0307', '')
    .replaceAll(RegExp(r"[^a-z0-9 ]"), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

const _notPlaces = {
  'hava', 'yarin', 'bugun', 'son', 'dunya', 'dunyada', 'jarvis', 'deprem', 'depremler', 'haber', 'haberler', 'dolar', 'euro',
  'simdi', 'bu', 'su', 'sence', 'peki', 'acaba', 'evde', 'burada', 'orada', 'aksam', 'sabah', 'gece', 'hafta', 'haftasonu',
};

/// "İzmir'de", "bursa'da", "Bursa için" gibi ifadeden yer adını alır.
/// Kesmeli biçim her harf büyüklüğünde; kesmesiz biçim yalnızca büyük harfle.
String? placeFrom(String raw) {
  final t = raw.replaceFirst(RegExp(r'^\s*(hey\s+)?jarvis[,\s]*', caseSensitive: false), '');
  String cap(String w) => w.isEmpty ? w : (w[0] == 'i' ? 'İ' : w[0].toUpperCase()) + w.substring(1);
  for (final m in RegExp(r"([A-Za-zÇĞİÖŞÜçğıöşü]{3,})[\x27\u2019](?:da|de|ta|te|daki|deki|nda|nde|ndaki|ndeki)(?=$|[\s.,!?])",
          unicode: true)
      .allMatches(t)) {
    final w = m.group(1)!;
    if (!_notPlaces.contains(foldTr(w))) return cap(w);
  }
  for (final m in RegExp(r"(?:^|\s)([A-ZÇĞİÖŞÜ][a-zçğıöşü]{2,})(?=$|[\s.,!?])", unicode: true).allMatches(t)) {
    var w = m.group(1)!;
    if (_notPlaces.contains(foldTr(w))) continue;
    final suf = RegExp(r'(?:nda|nde|da|de|ta|te)$').firstMatch(w);
    if (suf != null && w.length - suf.group(0)!.length >= 3) w = w.substring(0, w.length - suf.group(0)!.length);
    return w;
  }
  return null;
}
