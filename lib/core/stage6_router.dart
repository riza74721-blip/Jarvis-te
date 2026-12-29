import 'atlas.dart';
import 'authority.dart';
import 'home_control.dart';
import 'pc_link.dart';
import 'web_research.dart';

/// Aşama 6 komutları: ATLAS (deprem, hava, döviz, kripto, haber, uzay,
/// gemi, internet araştırması), SMART HOME, REMOTE PC, devamlılık.
/// Eşleşmezse null döner; sıradaki modül dener.

enum Stage6Screen { none, text, devices, pair }

class Stage6Reply {
  final String speak;
  final Stage6Screen screen;
  final String? title;
  final String? detail;
  final bool expectAnswer;
  const Stage6Reply(this.speak, {this.screen = Stage6Screen.none, this.title, this.detail, this.expectAnswer = false});
}

abstract class Stage6Port {
  DateTime now();

  /// GET; başarısızsa null (ağ yok, 4xx/5xx).
  Future<String?> fetch(Uri uri, {Map<String, String> headers = const {}});

  GeoPlace? get homeCity;
  Future<void> setHomeCity(GeoPlace p);
  String get braveKey;
  String get aisKey;
  List<NewsFeed> get feeds;
  bool get canChat;
  Future<String> ask(String system, String user);
  Future<List<ShipFix>> listenAis(GeoBox box, int seconds);

  bool get haConfigured;
  List<HaEntity> get haCache;
  Future<List<HaEntity>?> haStates();
  Future<bool> haCall(HaCall c);
  AuthorityDecision check(ActionKind k);

  /// 1.10.0 (IDENTITY): kritik işlemde sözlü "evet"e ek olarak telefonun
  /// kilidi ya da JARVIS PIN'i. Koruma kapalıysa hemen true döner.
  Future<bool> confirmIdentity(ActionKind k, String what);

  PcPairing? get pc;
  PcLinkClient? pcClient();
  Future<void> unpair();
  bool get continuity;
  Future<void> setContinuity(bool on);
  Future<String> sendFileToPc();
  Future<int> pullInboxNow();
  void watchPcJob(String jobId, String name);
}

class _Pending {
  final String what;
  final Future<String> Function() run;
  final DateTime at;
  _Pending(this.what, this.run, this.at);
}

class Stage6Router {
  final Stage6Port port;
  Stage6Router(this.port);
  _Pending? _pending;

  static bool _has(String f, String re) => RegExp('(^| )($re)( |\$)').hasMatch(f);

  Future<Stage6Reply?> handle(String raw) async {
    final f = foldTr(raw);
    if (f.isEmpty) return null;
    return await _confirm(f) ??
        await _setCity(raw, f) ??
        await _quake(raw, f) ??
        await _weather(raw, f) ??
        await _money(f) ??
        await _news(f) ??
        await _space(f) ??
        await _ships(f) ??
        await _research(raw, f) ??
        await _pcCommands(raw, f) ??
        await _home(raw, f);
  }

  // ------------------------------------------------------------ onay

  Future<Stage6Reply?> _confirm(String f) async {
    final p = _pending;
    if (p == null) return null;
    if (port.now().difference(p.at).inSeconds > 90) {
      _pending = null;
      return null;
    }
    if (_has(f, 'evet|onayliyorum|onayla|tamam yap|evet yap')) {
      _pending = null;
      return Stage6Reply(await p.run());
    }
    if (_has(f, 'hayir|vazgec|iptal|yapma|bekle')) {
      _pending = null;
      return Stage6Reply('Tamam, ${p.what} yapmadım.');
    }
    return null;
  }

  Stage6Reply _ask(String question, String what, Future<String> Function() run) {
    _pending = _Pending(what, run, port.now());
    return Stage6Reply(question, expectAnswer: true);
  }

  // ------------------------------------------------------------ şehir

  Future<GeoPlace?> _geocode(String name) async {
    final body = await port.fetch(Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(name)}&count=1&language=tr&format=json'));
    return body == null ? null : parseGeocode(body);
  }

  Future<Stage6Reply?> _setCity(String raw, String f) async {
    final m = RegExp(r'^(?:jarvis )?(?:sehrim|benim sehrim|ben (?:\S+ )?(?:yasiyorum|oturuyorum))').hasMatch(f) ||
        RegExp(r'(sehrimi|sehrim) (\S+) (olarak )?(kaydet|ayarla|yap)').hasMatch(f);
    if (!m) return null;
    final name = placeFrom(raw) ?? raw.trim().split(RegExp(r'\s+')).last;
    final p = await _geocode(name);
    if (p == null) return Stage6Reply('"$name" yerini bulamadım ya da internete ulaşamadım.');
    await port.setHomeCity(p);
    return Stage6Reply('Tamam, şehrin ${p.name}${p.admin != null && p.admin != p.name ? ', ${p.admin}' : ''}. Hava ve uzaklıkları buna göre söylerim.');
  }

  // ------------------------------------------------------------ deprem

  Future<Stage6Reply?> _quake(String raw, String f) async {
    if (!_has(f, 'deprem[a-z]*|zelzele')) return null;
    if (_has(f, 'olacak mi|olur mu|tahmin[a-z]*|ne zaman olacak|bekleniyor mu|gelecek mi|beklenen')) {
      return const Stage6Reply(kQuakeNoPrediction);
    }
    if (!_has(f, 'son|var mi|oldu mu|oldu|olmus|liste[a-z]*|nerede|bugun|simdi|dunya[a-z]*|buyuk|kac|en son|neredeydi|sallandi')) {
      return null;
    }
    final now = port.now();
    final world = _has(f, 'dunya[a-z]*');
    final place = world ? null : placeFrom(raw);
    final big = _has(f, 'buyuk');
    if (world) {
      final body = await port.fetch(Uri.parse('https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/4.5_day.geojson'));
      if (body == null) return const Stage6Reply('USGS deprem kaydına ulaşamadım. İnternet bağlantısını kontrol eder misin?');
      final list = filterQuakes(parseUsgsQuakes(body), minMag: big ? 6 : 4.5);
      final r = quakeReport(list, now: now, source: 'USGS', hours: 24);
      return Stage6Reply(r.speak, screen: r.detail != null ? Stage6Screen.text : Stage6Screen.none, title: 'Dünyada depremler', detail: r.detail);
    }
    final start = now.subtract(const Duration(hours: 24));
    String iso(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}T${_two(t.hour)}:${_two(t.minute)}:00';
    final body = await port.fetch(Uri.parse(
        'https://deprem.afad.gov.tr/apiv2/event/filter?start=${iso(start)}&end=${iso(now.add(const Duration(hours: 3)))}&minmag=${big ? 4 : 2}&orderby=timedesc'));
    if (body == null) return const Stage6Reply('AFAD deprem kaydına ulaşamadım. İnternet bağlantısını kontrol eder misin?');
    List<Quake> all;
    try {
      all = parseAfadQuakes(body);
    } catch (_) {
      return const Stage6Reply('AFAD\'dan gelen veriyi okuyamadım; biçimi değişmiş olabilir. Uydurmamak için söylemiyorum.');
    }
    final list = filterQuakes(all, placeWord: place, minMag: big ? 4 : 2);
    final r = quakeReport(list, now: now, source: 'AFAD', placeWord: place);
    return Stage6Reply(r.speak, screen: r.detail != null ? Stage6Screen.text : Stage6Screen.none, title: 'Son depremler', detail: r.detail);
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  // ------------------------------------------------------------ hava

  Future<Stage6Reply?> _weather(String raw, String f) async {
    final isWeather = (_has(f, 'hava') && _has(f, 'durum[a-z]*|nasil|nasilmis|kac derece|sicak mi|soguk mu|olacak')) ||
        _has(f, 'yagmur yagacak mi|kar yagacak mi|yagmur var mi|semsiye alayim mi|hava durumu');
    if (!isWeather) return null;
    final day = _has(f, 'obur gun|ertesi gun') ? 2 : (_has(f, 'yarin') ? 1 : 0);
    GeoPlace? place;
    final name = placeFrom(raw);
    if (name != null) {
      place = await _geocode(name);
      if (place == null) return Stage6Reply('"$name" yerini bulamadım ya da internete ulaşamadım.');
    } else {
      place = port.homeCity;
    }
    if (place == null) {
      return const Stage6Reply('Hangi şehir için? "Şehrim Bursa" dersen bundan sonra hep onu kullanırım.', expectAnswer: true);
    }
    final body = await port.fetch(Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=${place.lat}&longitude=${place.lon}'
        '&current=temperature_2m,weather_code,wind_speed_10m'
        '&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code&timezone=auto&forecast_days=4'));
    final w = body == null ? null : parseOpenMeteo(body);
    if (w == null) return const Stage6Reply('Hava durumu verisine ulaşamadım.');
    final r = weatherReport(place, w, now: port.now(), dayOffset: day);
    return Stage6Reply(r.speak);
  }

  // ------------------------------------------------------------ döviz, altın, borsa, kripto

  Future<Stage6Reply?> _money(String f) async {
    final asks = _has(f, 'kac|ne kadar|kuru|kurlari|kur|fiyati|kac lira|ne oldu|kac tl');
    if (_has(f, 'altin') && (asks || _has(f, 'gram altin|ceyrek'))) {
      return const Stage6Reply('Altın için ücretsiz ve resmî bir canlı fiyat kaynağım yok; uydurmamak için söylemiyorum. '
          'Kuyumcunun ya da bankanın fiyatına bakmanı öneririm.');
    }
    if (_has(f, 'borsa|bist|endeks') && asks) {
      return const Stage6Reply('Borsa İstanbul verisi ücretli lisansla dağıtılıyor; bende canlı borsa verisi yok. Uydurmuyorum.');
    }
    if (_has(f, 'bitcoin|ethereum|kripto') && asks) {
      final body = await port.fetch(Uri.parse('https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum&vs_currencies=usd,try'));
      final r = body == null ? null : cryptoReport(body, now: port.now());
      return Stage6Reply(r?.speak ?? 'Kripto fiyatına ulaşamadım.');
    }
    final codes = <String>[];
    for (final e in kFxWords.entries) {
      if (_has(f, '${e.key}[a-z]*')) codes.add(e.value);
    }
    final fxAsk = (codes.isNotEmpty && asks && !RegExp(r'\d').hasMatch(f)) || _has(f, 'doviz kurlari|doviz kuru|kurlar ne|doviz ne durumda');
    if (!fxAsk) return null;
    final body = await port.fetch(Uri.parse('https://www.tcmb.gov.tr/kurlar/today.xml'));
    final t = body == null ? null : parseTcmbXml(body);
    if (t == null) return const Stage6Reply('TCMB kur listesine ulaşamadım.');
    final r = fxReport(t, codes.toSet().toList(), now: port.now());
    return Stage6Reply(r.speak, screen: codes.isEmpty ? Stage6Screen.text : Stage6Screen.none, title: 'Döviz kurları', detail: r.detail);
  }

  // ------------------------------------------------------------ haber

  Future<Stage6Reply?> _news(String f) async {
    if (!_has(f, 'haberler[a-z]*|son dakika|mansetler|haber basliklari|haberleri oku|neler oluyor|turkiye gundemi|bugunku haberler')) {
      return null;
    }
    final items = <NewsItem>[];
    final failed = <String>[];
    for (final feed in port.feeds) {
      final body = await port.fetch(Uri.parse(feed.url));
      if (body == null) {
        failed.add(feed.name);
        continue;
      }
      final got = parseRss(body, feed.name);
      if (got.isEmpty) failed.add(feed.name);
      items.addAll(got.take(15));
    }
    final r = newsReport(items, now: port.now(), failed: failed);
    return Stage6Reply(r.speak, screen: r.detail != null ? Stage6Screen.text : Stage6Screen.none, title: 'Haber başlıkları', detail: r.detail);
  }

  // ------------------------------------------------------------ uzay

  Future<Stage6Reply?> _space(String f) async {
    if (_has(f, 'uzay istasyonu|iss')) {
      final body = await port.fetch(Uri.parse('https://api.wheretheiss.at/v1/satellites/25544'));
      final fix = body == null ? null : parseIss(body);
      if (fix == null) return const Stage6Reply('Uzay istasyonunun konum verisine ulaşamadım.');
      return Stage6Reply(issReport(fix, now: port.now(), home: port.homeCity).speak);
    }
    if (_has(f, 'uydu[a-z]*') && _has(f, 'nerede|gecis[a-z]*|takip|izle|goster|kac')) {
      return const Stage6Reply('Şimdilik yalnızca Uluslararası Uzay İstasyonunun anlık konumunu söyleyebiliyorum. '
          'Diğer uyduların yörünge hesabı sonraki sürümde.');
    }
    return null;
  }

  // ------------------------------------------------------------ gemi

  Future<Stage6Reply?> _ships(String f) async {
    if (!_has(f, 'gemi[a-z]*|tanker[a-z]*|deniz trafigi')) return null;
    if (!_has(f, 'kac|var mi|nerede|trafik[a-z]*|goster|listele|gecen|geciyor|durum[a-z]*')) return null;
    if (port.aisKey.isEmpty) {
      return const Stage6Reply('Gemi konumları için AIS verisi gerekiyor. aisstream.io\'dan ücretsiz anahtar alıp Cihazlar ekranında '
          '"AIS anahtarı" alanına girersen bakarım.', screen: Stage6Screen.devices);
    }
    GeoBox box = kSeaBoxes['bogaz']!;
    for (final e in kSeaBoxes.entries) {
      if (f.contains(e.key)) box = e.value;
    }
    const secs = 20;
    final fixes = await port.listenAis(box, secs);
    final r = shipReport(fixes, box, now: port.now(), seconds: secs);
    return Stage6Reply(r.speak, screen: r.detail != null ? Stage6Screen.text : Stage6Screen.none, title: 'Gemiler · ${box.name}', detail: r.detail);
  }

  // ------------------------------------------------------------ araştırma

  Future<Stage6Reply?> _research(String raw, String f) async {
    ResearchKind? kind;
    if (_has(f, 'rakip[a-z]*') && _has(f, 'arastir[a-z]*|analiz[a-z]*|bul|incele|kimler')) {
      kind = ResearchKind.competitors;
    } else if (_has(f, 'musteri[a-z]*') && _has(f, 'arastir[a-z]*|bul|potansiyel')) {
      kind = ResearchKind.customers;
    } else if (_has(f, 'arastir|arastirir misin|internette ara|internetten bul')) {
      kind = ResearchKind.general;
    }
    if (kind == null) return null;
    if (port.braveKey.isEmpty) {
      if (kind == ResearchKind.general) return null; // eski Vikipedi araması devam etsin
      return const Stage6Reply('İnternette rakip ve müşteri araştırması için arama anahtarı gerekiyor. Brave Search\'ten anahtar alıp '
          'Cihazlar ekranındaki "Arama anahtarı" alanına girersen yaparım. Anahtarın ücretli olup olmadığına kayıt olurken bak.',
          screen: Stage6Screen.devices);
    }
    var topic = raw
        .replaceAll(RegExp(r"^\s*(hey\s+)?jarvis[,\s]*", caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(rakiplerimi|rakipleri|rakip|potansiyel|müşterileri|müşteri|araştır(?:ır mısın|ır|)|internette|internetten|ara|bul|analizi|analiz|incele|hakkında|için)\b',
            caseSensitive: false, unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (topic.isEmpty) topic = kind == ResearchKind.general ? '' : 'mobilya imalatı';
    if (topic.isEmpty) return null;
    final q = researchQuery(kind, topic, city: port.homeCity?.name);
    final body = await port.fetch(
        Uri.parse('https://api.search.brave.com/res/v1/web/search?q=${Uri.encodeComponent(q)}&count=8&country=tr&search_lang=tr'),
        headers: {'Accept': 'application/json', 'X-Subscription-Token': port.braveKey});
    if (body == null) return const Stage6Reply('Arama servisine ulaşamadım ya da anahtarı kabul etmedi.');
    final hits = parseBraveResults(body);
    if (hits.isEmpty) return Stage6Reply('"$q" için sonuç gelmedi.');
    final title = switch (kind) {
      ResearchKind.competitors => 'Rakip araştırması',
      ResearchKind.customers => 'Müşteri araştırması',
      ResearchKind.general => 'Araştırma',
    };
    if (!port.canChat) {
      return Stage6Reply('${hits.length} sonuç buldum, ekrana yazdım. Özet için yapay zekâ anahtarı gerekiyor.',
          screen: Stage6Screen.text, title: title, detail: hitsOnlyText(q, hits));
    }
    final text = (await port.ask(kResearchSystem, researchPrompt(kind, topic, hits))).trim();
    final first = text.split(RegExp(r'(?<=[.!?])\s')).first;
    return Stage6Reply('${hits.length} kaynağa baktım. $first Ayrıntılar ve kaynaklar ekranda.',
        screen: Stage6Screen.text, title: title, detail: '$text${sourcesBlock(hits)}');
  }

  // ------------------------------------------------------------ bilgisayar

  Future<Stage6Reply?> _pcCommands(String raw, String f) async {
    if (_has(f, 'cihazlar|cihazlarim|cihaz ayarlari|bagli cihazlar')) {
      return const Stage6Reply('Cihazlar ekranını açtım.', screen: Stage6Screen.devices);
    }
    if (_has(f, 'devamlili[kg][a-z]*|kaldigim yer[a-z]*') && _has(f, 'ac|baslat|kapat|durdur')) {
      final pc = port.pc;
      if (pc == null) {
        return const Stage6Reply('Devamlılık için önce bir bilgisayar eşleştirmelisin. "Bilgisayarı eşleştir" de.', screen: Stage6Screen.devices);
      }
      if (_has(f, 'kapat|durdur')) {
        await port.setContinuity(false);
        return const Stage6Reply('Devamlılık kapandı; konuşmalar bilgisayara gönderilmiyor.');
      }
      if (_has(f, 'ac|baslat')) {
        await port.setContinuity(true);
        return Stage6Reply('Devamlılık açık. Son konuşmalar ${pc.name} bilgisayarına şifreli gidiyor; bilgisayarda '
            'http://127.0.0.1:${pc.port} adresinden görüp oradan yazabilirsin. Telefonda uygulama açıkken mesajları alırım.');
      }
    }
    if (!_has(f, 'bilgisayar(?!lar)[a-z]*|pc|pcm|pcde|pcye|pcyi|laptop(?!lar)[a-z]*')) return null;
    // "bilgisayar nedir", "bilgisayar tarihi araştır" gibi bilgi soruları buraya ait değil.
    if (_has(f, 'nedir|ne demek|arastir[a-z]*|hakkinda|tarihi|nasil calisir|kac para|fiyati|onerir misin|alayim mi')) return null;
    if (_has(f, 'eslestir|eslestirelim|bagla|baglan|tanit|ekle') && !_has(f, 'kaldir|sil|iptal|kopar')) {
      return const Stage6Reply('Bilgisayarda JARVIS PC yardımcısını aç, ekrandaki QR\'ı okut.', screen: Stage6Screen.pair);
    }
    final pc = port.pc;
    if (pc == null) {
      return const Stage6Reply('Henüz bir bilgisayar eşleştirmedin. Bilgisayara JARVIS PC yardımcısını kurup "bilgisayarı eşleştir" de.',
          screen: Stage6Screen.devices);
    }
    if (_has(f, 'baglantisini kaldir|eslestirmeyi kaldir|baglantiyi kes|eslesmeyi sil|baglantiyi kaldir|kopar')) {
      return _ask('${pc.name} bağlantısını kaldırayım mı? Sonra yeniden QR ile eşleştirmen gerekir.', 'bağlantıyı kaldırma', () async {
        await port.unpair();
        return '${pc.name} bağlantısı kaldırıldı. Bilgisayarda da "--eslesmeyi-kaldir" ile anahtarı yenileyebilirsin.';
      });
    }
    final client = port.pcClient()!;
    try {
      if (_has(f, 'bilgisayardan devam|bilgisayarda yazdiklarim|bilgisayardan gelen')) {
        final n = await port.pullInboxNow();
        return Stage6Reply(n == 0 ? 'Bilgisayardan bekleyen mesaj yok.' : '$n mesaj aldım, sırayla yapıyorum.');
      }
      if (_has(f, 'dosya[a-z]*') && _has(f, 'gonder|at|yolla|aktar')) {
        return Stage6Reply(await port.sendFileToPc());
      }
      if (_has(f, 'durum[a-z]*|nasil|acik mi|ne durumda|calisiyor mu')) {
        final s = await client.call('status');
        return Stage6Reply(pcStatusText(pc.name, s));
      }
      final list = await client.call('commands');
      final cmds = ((list['komutlar'] as List?) ?? const []).map((e) => '$e').toList();
      final apps = ((list['uygulamalar'] as List?) ?? const []).map((e) => '$e').toList();
      if (_has(f, 'komut[a-z]*|neler yapabilirsin|ne calistirabilirsin|neler calistirabilirsin|neleri calistirabilirsin|uygulamalar[a-z]*')) {
        if (cmds.isEmpty && apps.isEmpty) {
          return Stage6Reply('${pc.name} için izinli komut yok. Bilgisayardaki config.json dosyasına "komutlar" ve "uygulamalar" eklemelisin.');
        }
        return Stage6Reply('${pc.name} izinli komutlar: ${cmds.isEmpty ? 'yok' : cmds.join(', ')}. Uygulamalar: ${apps.isEmpty ? 'yok' : apps.join(', ')}.');
      }
      String? pick(List<String> names) {
        String? best;
        for (final n in names) {
          final fn = foldTr(n.replaceAll('_', ' '));
          if (fn.isNotEmpty && ' $f '.contains(' $fn')) {
            if (best == null || fn.length > foldTr(best).length) best = n;
          }
        }
        return best;
      }

      if (_has(f, 'calistir|baslat|derle|yap')) {
        final name = pick(cmds) ?? (_has(f, 'derle') ? pick(cmds.where((c) => foldTr(c).contains('derle')).toList()) : null);
        if (name == null) {
          return Stage6Reply('Bu komut izinli listede yok. İzinli komutlar: ${cmds.isEmpty ? 'yok' : cmds.join(', ')}.');
        }
        final r = await client.call('run', {'name': name});
        port.watchPcJob('${r['job']}', name);
        return Stage6Reply('${pc.name} bilgisayarında "$name" başladı. Bitince sonucu söylerim.');
      }
      if (_has(f, 'ac')) {
        final name = pick(apps);
        if (name == null) return Stage6Reply('Bu uygulama izinli listede yok. İzinli uygulamalar: ${apps.isEmpty ? 'yok' : apps.join(', ')}.');
        await client.call('open', {'name': name});
        return Stage6Reply('${pc.name} bilgisayarında $name başlatıldı.');
      }
    } on PcLinkError catch (e) {
      return Stage6Reply(e.message);
    }
    return null;
  }

  // ------------------------------------------------------------ akıllı ev

  Future<Stage6Reply?> _home(String raw, String f) async {
    final intent = parseHomeIntent(raw);
    final listAsk = _has(f, 'ev cihazlari[a-z]*|akilli ev cihazlari[a-z]*|evdeki cihazlar[a-z]*');
    if (intent == null && !listAsk) return null;
    if (!listAsk && !mentionsHomeDevice(raw, port.haCache)) return null;
    final tvOnly = intent != null && RegExp(r'^(televizyon|tv)').hasMatch(intent.target) && !port.haConfigured;
    if (tvOnly) return null;
    // Telefonun kendi komutları ("alarmı kapat", "ekranı kilitle", "televizyonu
    // aç") ev cihazı sayılmaz; yalnızca açıkça ev cihazı olan sözcükler.
    final strong = intent != null && _strongNoun(intent.target);
    if (!port.haConfigured && !listAsk && !strong) return null;
    if (!port.haConfigured) {
      return const Stage6Reply('Akıllı ev için Home Assistant bağlantısı gerekiyor. Cihazlar ekranına Home Assistant adresini '
          've uzun ömürlü erişim anahtarını girersen cihazlarını adıyla yönetirim.', screen: Stage6Screen.devices);
    }
    final states = await port.haStates();
    if (states == null) return const Stage6Reply('Home Assistant\'a ulaşamadım. Adres ve anahtar doğru mu, telefon ev ağında mı?');
    if (listAsk) {
      final useful = states.where((e) => kDeviceNouns.values.expand((d) => d).contains(e.domain)).toList();
      final detail = useful.map(stateText).join('\n');
      return Stage6Reply('Home Assistant\'ta ${useful.length} cihaz var, ekrana yazdım.',
          screen: Stage6Screen.text, title: 'Ev cihazları', detail: detail.isEmpty ? 'Cihaz yok.' : detail);
    }
    final m = matchEntities(intent!, states);
    if (m.none) {
      if (!strong) return null;
      return Stage6Reply('"${intent.target}" adında bir cihaz bulamadım. "Ev cihazlarını listele" dersen adlarını söylerim.');
    }
    if (intent.action == HomeAction.status) {
      return Stage6Reply(m.matches.take(6).map(stateText).join('. '));
    }
    final targets = m.matches;
    final allWord = _has(f, 'tum|butun|hepsini|evdeki');
    if (targets.length > 1 && !allWord) {
      final names = targets.take(5).map((e) => e.name).join(', ');
      return Stage6Reply('Birden fazla cihaz uyuyor: $names. Hangisini istediğini adıyla söyler misin? Hepsini istiyorsan "tüm" diye ekle.');
    }
    final calls = <(HaEntity, HaCall)>[];
    for (final e in targets) {
      final c = buildHaCall(intent, e);
      if (c != null) calls.add((e, c));
    }
    if (calls.isEmpty) return Stage6Reply('${targets.first.name} bu işlemi desteklemiyor.');

    Future<String> Function() run = () async {
      final ok = <String>[];
      final bad = <String>[];
      for (final (e, c) in calls) {
        (await port.haCall(c)) ? ok.add(doneText(intent, e)) : bad.add(e.name);
      }
      if (bad.isEmpty) return ok.join(' ');
      return '${ok.join(' ')} ${bad.join(', ')} için Home Assistant işlemi kabul etmedi.'.trim();
    };

    final security = calls.any((x) => x.$1.isSecurity);
    if (security) {
      final plain = run;
      // Ses tek başına yetki vermez: "evet"ten sonra kimlik doğrulaması da istenir.
      run = () async {
        if (!await port.confirmIdentity(ActionKind.securityChange, calls.map((x) => x.$1.name).join(', '))) {
          return 'Kimliğini doğrulayamadım, güvenlik işlemini yapmadım.';
        }
        return plain();
      };
    }
    final d = port.check(security ? ActionKind.securityChange : ActionKind.smartHome);
    if (!d.allowed && !d.needsConfirmation) return Stage6Reply(d.reason);
    if (security || d.needsConfirmation) {
      final what = calls.length == 1 ? '${calls.first.$1.name} için işlem' : '${calls.length} cihaz için işlem';
      final q = security
          ? 'Bu bir güvenlik işlemi: ${calls.map((x) => x.$1.name).join(', ')}. Onaylıyor musun? "Evet" ya da "hayır" de.'
          : '${calls.map((x) => x.$1.name).join(', ')} için işlemi yapayım mı? Her seferinde sormamı istemiyorsan Yetki ekranından akıllı ev iznini aç.';
      return _ask(q, what, run);
    }
    return Stage6Reply(await run());
  }

  static const _strongNouns = ['lamba', 'isik', 'isig', 'avize', 'abajur', 'priz', 'klima', 'kombi', 'termostat', 'perde', 'panjur', 'stor',
    'garaj', 'vantilator', 'sahne', 'senaryo'];

  static bool _strongNoun(String target) => target.split(' ').any((w) => _strongNouns.any(w.startsWith));
}
