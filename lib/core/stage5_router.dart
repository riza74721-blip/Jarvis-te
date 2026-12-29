import '../comm/turkish_text.dart';
import 'ar_furniture.dart';
import 'business.dart';
import 'forge.dart';
import 'furniture.dart';
import 'furniture_export.dart';
import 'negotiation.dart' show formatTl;
import 'scenario.dart' show parseTurkishAmount;

/// Aşama 5: mobilya tasarımı (102), iş defteri (81), FORGE (79), dinamik
/// araç ekranları (108). AR (111) 1.10.0'dan beri: ARCore destekleyen telefonda
/// tasarımdaki dolap gerçek ölçüsüyle odaya konur; desteklemeyende açıkça söylenir.

enum Stage5Screen { none, furniture, business, text }

class Stage5Reply {
  final String speak;
  final Stage5Screen screen;
  final String? title;
  final String? detail;
  final bool expectAnswer;
  const Stage5Reply(this.speak, {this.screen = Stage5Screen.none, this.title, this.detail, this.expectAnswer = false});
}

abstract class Stage5Port {
  DateTime now();
  BusinessBook get book;
  FurnitureProject get furniture;
  set furniture(FurnitureProject p);

  /// Kulaklık bağlıysa true: rakamlar sesli okunabilir.
  bool get privateAudio;
  bool get canChat;
  Future<String?> ask(String system, String user);
  Future<String?> clipboard();

  /// Herkese açık GitHub API'sinden JSON (anahtarsız). Hata olursa null.
  Future<dynamic> githubGet(String path);

  /// Dosyayı oluşturup paylaşım penceresini açar. Dosya adını döndürür.
  Future<String?> share(String kind);
  Future<void> addReminder(String title, DateTime due);
  void save();

  /// ARCore uygunluk kodu (SUPPORTED_INSTALLED, UNSUPPORTED_DEVICE_NOT_CAPABLE...).
  Future<String?> arAvailability();

  /// AR ekranını açar; ekran kapanınca sonuç kodunu döndürür.
  Future<String?> openAr(ArPayload payload);
}

class Stage5Router {
  final Stage5Port port;
  Stage5Router(this.port);

  static String _clean(String t) => trFold(t).replaceAll(RegExp(r'[!?…;"]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  String _after(String raw, String sep) {
    final i = raw.indexOf(sep);
    return i < 0 ? '' : raw.substring(i + 1).trim();
  }

  Future<Stage5Reply?> handle(String text) async {
    final f = _clean(text);
    if (f.isEmpty) return null;
    // İnternet araştırması (rakip, müşteri, "internette ara") 1.9.0'dan beri Aşama 6'da.
    if (RegExp(r'rakip|potansiyel musteri|musteri arastir|internette ara|internetten (bul|ara)|arastir').hasMatch(f)) return null;
    final ar = await _ar(f);
    if (ar != null) return ar;
    final r = _furniture(text, f) ?? _business(text, f) ?? await _forge(text, f) ?? _misc(f);
    if (r != null && (r.title ?? '').startsWith('share:')) {
      final kind = r.title!.substring(6);
      final name = await port.share(kind);
      return Stage5Reply(name == null
          ? '${kind.toUpperCase()} dosyasını hazırlayamadım.'
          : '$name hazır, paylaşım penceresini açtım. Nereye göndereceğini sen seç.');
    }
    return r;
  }

  /// Ham metinden "X için" kişisi (Türkçe harfler korunur).
  static String? _forWho(String raw) {
    final m = RegExp(r"(\S+?)(?:['’][a-zçğıöşü]+)? için", caseSensitive: false).firstMatch(raw);
    return m == null ? null : _cap(m.group(1)!);
  }

  static final _arAsk = RegExp(r'artirilmis gerceklik|\bar ile\b|\bar da\b|odama (yerlestir|koy)|odada (goster|gor)|'
      r'sanal mobilya|\bar (ac|destek)|ar destekleniyor mu|ar var mi');

  /// "Odama yerleştir": son tasarlanan mobilyayı ARCore ile gerçek ölçüde gösterir.
  Future<Stage5Reply?> _ar(String f) async {
    if (!_arAsk.hasMatch(f)) return null;
    final onlyCheck = RegExp(r'destek|var mi').hasMatch(f);
    final support = arSupportFrom(await port.arAvailability());
    if (support == ArSupport.unsupported) {
      return const Stage5Reply('Bu telefon ARCore desteklemiyor, bu yüzden odada gösteremiyorum. '
          '3B ve patlatılmış görünüm mobilya ekranında duruyor.', screen: Stage5Screen.furniture);
    }
    if (onlyCheck) {
      return Stage5Reply(switch (support) {
        ArSupport.ready => 'Bu telefon ARCore destekliyor ve kurulu. Bir mobilya tasarlayıp "odama yerleştir" diyebilirsin.',
        ArSupport.needsInstall => 'Bu telefon ARCore destekliyor ama Google Play Hizmetleri (ARCore) kurulu ya da güncel değil. '
            'AR\'ı açınca kurulum istenir.',
        _ => 'ARCore desteğini şu an kontrol edemedim. Biraz sonra tekrar sor.',
      });
    }
    final items = port.furniture.items;
    if (items.isEmpty) {
      return const Stage5Reply('Odada göstermem için önce bir mobilya tasarla, örneğin "alt dolap 80x72x56 2 kapaklı".',
          screen: Stage5Screen.furniture);
    }
    if (support == ArSupport.unknown) {
      return const Stage5Reply('ARCore desteğini şu an kontrol edemedim, AR\'ı açmadım. Biraz sonra tekrar dene.');
    }
    final spec = items.last;
    final payload = arPayloadFor(spec, buildFurniture(spec, m: port.furniture.settings));
    final code = await port.openAr(payload);
    if (code == 'closed') {
      return Stage5Reply('${payload.label} için AR ekranını kapattım. Gördüğün yerleşim ARCore\'un ölçümüne dayanır; '
          'kesim öncesi metreyle doğrula.');
    }
    return Stage5Reply(arResultText(code));
  }

  // ── Araştırma, ekranlar ──
  Stage5Reply? _misc(String f) {
    if (RegExp(r'(mobilya|tasarim|kesim) ekranini? ac|mobilya tasarimi ac').hasMatch(f)) {
      return const Stage5Reply('Mobilya ekranını açtım.', screen: Stage5Screen.furniture);
    }
    if (RegExp(r'is defteri(ni)? (ac|goster)|^is defteri$').hasMatch(f)) {
      return const Stage5Reply('İş defterini açtım.', screen: Stage5Screen.business);
    }
    return null;
  }

  // ── Mobilya ──
  Stage5Reply? _furniture(String raw, String f) {
    final p = port.furniture;
    final newProject = RegExp(r'^(jarvis )?yeni mobilya projesi').hasMatch(f);
    if (newProject) {
      final name = _after(raw, ':');
      port.furniture = FurnitureProject(
          name: name, customer: _forWho(raw) ?? '', settings: p.settings, prices: p.prices,
          markup: p.markup, vat: p.vat);
      port.save();
      return Stage5Reply('Yeni mobilya projesi açtım${name.isEmpty ? '' : ': $name'}. Ölçüleri söyle, örneğin '
          '"alt dolap 80x72x56 2 kapaklı".', screen: Stage5Screen.furniture);
    }
    if (RegExp(r'mobilya projesini (temizle|sifirla|sil)').hasMatch(f)) {
      port.furniture = FurnitureProject(settings: p.settings, prices: p.prices, markup: p.markup, vat: p.vat);
      port.save();
      return const Stage5Reply('Mobilya projesini temizledim. Fiyatlar ve malzeme ayarları duruyor.');
    }
    if (RegExp(r'son (dolabi|urunu|parcayi) (sil|cikar)').hasMatch(f)) {
      if (p.items.isEmpty) return const Stage5Reply('Projede ürün yok.');
      final gone = p.items.removeLast();
      port.save();
      return Stage5Reply('${gone.title} projeden çıktı.', screen: Stage5Screen.furniture);
    }

    // Malzeme ayarları.
    if (f.startsWith('malzeme ayari') || f.startsWith('plaka olcusu') || f.contains('testere payi') ||
        RegExp(r'^(govde|arkalik|kapak) (kalinligi )?\d+ ?mm').hasMatch(f) || RegExp(r'^(damarli|damarsiz)').hasMatch(f)) {
      var s = p.settings;
      final changes = <String>[];
      double? n(String re) {
        final m = RegExp(re).firstMatch(f);
        return m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', '.'));
      }

      final body = n(r'govde (?:kalinligi )?(\d+(?:[.,]\d+)?) ?mm');
      final back = n(r'arkalik (?:kalinligi )?(\d+(?:[.,]\d+)?) ?mm');
      final front = n(r'kapak (?:kalinligi )?(\d+(?:[.,]\d+)?) ?mm');
      final kerf = n(r'testere payi (\d+(?:[.,]\d+)?)');
      final sheet = RegExp(r'plaka (?:olcusu )?(\d{3,4}) ?[x*] ?(\d{3,4})').firstMatch(f);
      if (body != null) {
        s = s.copyWith(bodyThickness: body);
        changes.add('gövde ${mmText(body)} mm');
      }
      if (back != null) {
        s = s.copyWith(backThickness: back);
        changes.add('arkalık ${mmText(back)} mm');
      }
      if (front != null) {
        s = s.copyWith(frontThickness: front);
        changes.add('kapak ${mmText(front)} mm');
      }
      if (kerf != null) {
        s = s.copyWith(kerf: kerf);
        changes.add('testere payı ${mmText(kerf)} mm');
      }
      if (sheet != null) {
        final a = double.parse(sheet.group(1)!), b = double.parse(sheet.group(2)!);
        s = s.copyWith(sheetLength: a > b ? a : b, sheetWidth: a > b ? b : a);
        changes.add('plaka ${mmText(s.sheetLength)}×${mmText(s.sheetWidth)}');
      }
      if (RegExp(r'damarsiz').hasMatch(f)) {
        s = s.copyWith(bodyGrain: false, frontGrain: false);
        changes.add('damarsız, parçalar döndürülebilir');
      } else if (RegExp(r'damarli').hasMatch(f)) {
        final onlyFront = f.contains('kapak');
        s = s.copyWith(frontGrain: true, bodyGrain: onlyFront ? s.bodyGrain : true);
        changes.add(onlyFront ? 'kapaklar damarlı' : 'damarlı, parçalar döndürülmez');
      }
      if (changes.isEmpty) {
        return Stage5Reply('Malzeme: gövde ${mmText(s.bodyThickness)} mm, arkalık ${mmText(s.backThickness)} mm, '
            'kapak ${mmText(s.frontThickness)} mm, plaka ${mmText(s.sheetLength)}×${mmText(s.sheetWidth)}, '
            'testere payı ${mmText(s.kerf)} mm, ${s.bodyGrain ? 'damarlı' : 'damarsız'}.');
      }
      p.settings = s;
      port.save();
      return Stage5Reply('Tamam: ${changes.join(', ')}.', screen: Stage5Screen.furniture);
    }

    // Birim fiyatlar.
    if ((f.contains('fiyat') || RegExp(r'(lira|tl)$').hasMatch(f) || f.startsWith('iscilik')) &&
        !f.contains('fiyat kaydet') && !f.contains('tedarikci')) {
      final ps = parsePriceSetting(raw);
      if (ps != null) {
        p.prices[ps.key] = ps.price;
        port.save();
        return Stage5Reply('${_cap(ps.label)} birim fiyatı ${formatTl(ps.price)} olarak kaydedildi.');
      }
    }

    // Ürün ekleme.
    final spec = parseFurnitureSpec(raw);
    final wantsCalc = RegExp(r'hesapla|ciz|tasarla|olcu|ekle|kesim|\d').hasMatch(f);
    final businessLine =
        RegExp(r'^(jarvis )?(gelir|gider|harcama|masraf|tahsilat|stok|fatura|alacak|odeme|fiyat|tedarikci)').hasMatch(f) ||
            f.contains('musteri');
    if (spec != null && wantsCalc && !businessLine) {
      p.items.add(spec);
      port.save();
      final t = p.totals();
      final r = t.results.last;
      final extra = p.items.length > 1 ? ' Projede ${p.items.length} ürün var; plaka sayısı hepsi için.' : '';
      return Stage5Reply(furnitureSummary(r, t) + extra, screen: Stage5Screen.furniture);
    }

    final askList = RegExp(r'kesim listesi|plaka (hesabi|optimizasyonu|yerlesimi|sayisi)|bant (hesabi|metresi)|aksesuar listesi|'
            r'kac plaka')
        .hasMatch(f);
    if (askList) {
      if (p.items.isEmpty) return const Stage5Reply('Projede ürün yok. Önce ölçü ver, örneğin "gardırop 180x240x60".');
      final t = p.totals();
      final sheets = t.layouts.entries
          .map((e) => '${boardNames[e.key]!.toLowerCase()} ${e.value.sheetCount} plaka (doluluk %${(e.value.utilization * 100).round()})')
          .join(', ');
      final band = t.bandMeters.entries.map((e) => '${e.key == 'kalin' ? 'kapak bandı' : 'gövde bandı'} ${mmText(e.value)} m').join(', ');
      final acc = t.accessories.values.take(4).map((a) => '${mmText(a.qty)} ${a.unit} ${a.name.toLowerCase()}').join(', ');
      return Stage5Reply(
          '${p.items.length} ürün, ${t.allParts.fold<int>(0, (a, x) => a + x.qty)} parça. ${sheets.isEmpty ? '' : '$sheets. '}'
          '${band.isEmpty ? '' : '$band. '}${acc.isEmpty ? '' : 'Aksesuar: $acc.'}',
          screen: Stage5Screen.furniture);
    }

    if (RegExp(r'(mobilya |projenin |dolabin )?maliyet(i|ini)? (hesapla|ne|kac|nedir)|^maliyet$|mobilya maliyeti').hasMatch(f)) {
      if (p.items.isEmpty) return const Stage5Reply('Projede ürün yok.');
      final c = costReport(p.totals(), p.prices);
      final missing = c.missing.map((l) => l.label.toLowerCase()).take(5).join(', ');
      final known = port.privateAudio
          ? 'Bilinen maliyet ${formatTl(c.known)}.'
          : 'Maliyeti ekrana yazdım; kulaklık takılı olmadığı için sesli okumadım.';
      return Stage5Reply('$known${c.complete ? '' : ' Fiyatı girilmeyenler: $missing. Örneğin "menteşe fiyatı 45" de.'}',
          screen: Stage5Screen.furniture);
    }

    if (RegExp(r'teklif (hazirla|olustur|yaz|cikar)').hasMatch(f)) {
      if (p.items.isEmpty) return const Stage5Reply('Teklif için projede ürün yok.');
      final mk = RegExp(r'(?:kar|kar payi|kar marji)[^0-9]{0,12}(\d+(?:[.,]\d+)?)').firstMatch(f) ??
          RegExp(r'yuzde (\d+(?:[.,]\d+)?)').firstMatch(f);
      if (mk != null) p.markup = double.parse(mk.group(1)!.replaceAll(',', '.'));
      final who = _forWho(raw);
      if (who != null) p.customer = who;
      if (f.contains('kdv dahil')) p.vat = 20;
      if (f.contains('kdv haric')) p.vat = null;
      if (p.markup == null) {
        return const Stage5Reply('Kâr payı kaç olsun? Örneğin "teklif hazırla kâr yüzde 30" de.', expectAnswer: true);
      }
      final t = p.totals();
      final c = costReport(t, p.prices);
      final q = quoteText(customer: p.customer, totals: t, cost: c, markupPct: p.markup!, vatPct: p.vat, date: port.now());
      p.lastQuote = q;
      port.save();
      return Stage5Reply(
          'Taslak teklifi hazırladım${p.customer.isEmpty ? '' : ', ${p.customer} için'}. Kâr payı %${mmText(p.markup!)}'
          '${c.complete ? '' : ', ama bazı kalemlerin fiyatı yok'}. Göndermedim; ekranda inceleyip paylaşabilirsin.',
          screen: Stage5Screen.text,
          title: 'Teklif',
          detail: q);
    }

    final share = RegExp(r'(excel|csv|pdf|dxf|cad|obj|3d model|3b model|kesim listesini?) (olarak )?(paylas|disa aktar|gonder|kaydet)|'
            r'(projeyi|mobilya projesini) disa aktar')
        .firstMatch(f);
    if (share != null) {
      if (p.items.isEmpty) return const Stage5Reply('Dışa aktaracak ürün yok.');
      final w = share.group(1) ?? 'pdf';
      final kind = w == 'excel' || w == 'csv' || w.startsWith('kesim')
          ? 'csv'
          : w == 'dxf' || w == 'cad'
              ? 'dxf'
              : w.contains('3') || w == 'obj'
                  ? 'obj'
                  : 'pdf';
      return Stage5Reply('$kind dosyasını hazırlıyorum, paylaşım penceresi açılacak.', screen: Stage5Screen.none, title: 'share:$kind');
    }
    return null;
  }

  // ── İş defteri ──
  Stage5Reply? _business(String raw, String f) {
    final book = port.book;
    final now = port.now();

    final addCustomer = RegExp(r'^(jarvis )?(yeni )?musteri ekle').hasMatch(f);
    if (addCustomer) {
      final body = _after(raw, ':').isNotEmpty ? _after(raw, ':') : raw.replaceFirst(RegExp(r'^.*?ekle\s*', caseSensitive: false), '');
      final parts = body.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      if (parts.isEmpty) return const Stage5Reply('Müşterinin adını söyle: "müşteri ekle: Elif, mutfak dolabı istiyor".');
      final name = _cap(parts.first);
      final need = parts.skip(1).join(', ');
      final area = detectArea(trFold(body)) ?? 'genel';
      if (book.customer(name) != null && BusinessBook.key(book.customer(name)!.name) == BusinessBook.key(name)) {
        final c = book.customer(name)!;
        if (need.isNotEmpty) c.need = need;
        c.lastContact = now;
        port.save();
        return Stage5Reply('$name zaten kayıtlı (${customerStatusNames[c.status]}); notunu güncelledim.');
      }
      book.customers.add(Customer(name, area, need, CustomerStatus.fresh, now, now));
      port.save();
      return Stage5Reply('$name ${businessAreas[area]!.toLowerCase()} müşterisi olarak eklendi${need.isEmpty ? '' : ': $need'}.');
    }

    if (RegExp(r'^(mobilya |yazilim |oyun |yapi market )?musterilerim|musteri listesi').hasMatch(f)) {
      final area = detectArea(f);
      final list = book.customers.where((c) => area == null || c.area == area).toList();
      if (list.isEmpty) return const Stage5Reply('Kayıtlı müşteri yok.');
      final open = list.where((c) => c.status != CustomerStatus.won && c.status != CustomerStatus.lost).toList();
      final lines = open.take(5).map((c) => '${c.name} (${customerStatusNames[c.status]}${c.need.isEmpty ? '' : ', ${c.need}'})');
      return Stage5Reply('${list.length} müşteri, ${open.length} açık. ${lines.join('; ')}.', screen: Stage5Screen.business);
    }

    final status = RegExp(r'^(\S+?)(?:[\x27\u2019][a-z]+)? (?:isi |durumu:? )?(kazanildi|alindi|kaybedildi|vazgecti|teklif verildi|'
            r'gorusuluyor|teklifi verildi)')
        .firstMatch(f);
    if (status != null) {
      final c = book.customer(status.group(1)!);
      if (c != null) {
        final s = status.group(2)!;
        c.status = s == 'kazanildi' || s == 'alindi'
            ? CustomerStatus.won
            : s == 'kaybedildi' || s == 'vazgecti'
                ? CustomerStatus.lost
                : s.startsWith('teklif')
                    ? CustomerStatus.quoted
                    : CustomerStatus.talking;
        c.lastContact = now;
        port.save();
        return Stage5Reply('${c.name}: ${customerStatusNames[c.status]}.');
      }
    }

    final follow = RegExp(r'^(\S+?)(?:[\x27\u2019][a-z]+)? (.+?) (ara|hatirlat|takip et)$').firstMatch(f);
    if (follow != null) {
      final c = book.customer(follow.group(1)!);
      final due = parseDueDate(follow.group(2)!, now);
      if (c != null && due != null) {
        c.followUp = due;
        port.save();
        port.addReminder('${c.name} ile görüş (${c.need.isEmpty ? businessAreas[c.area] : c.need})', due);
        return Stage5Reply('${dateText(due)} için ${c.name} hatırlatması kuruldu.');
      }
    }

    if (RegExp(r'satis firsatlari|takip edilecek musteri|kimi aramaliyim').hasMatch(f)) {
      final o = book.opportunities(now);
      if (o.isEmpty) return const Stage5Reply('Takip zamanı gelmiş açık müşteri yok.');
      return Stage5Reply('Takip bekleyen ${o.length} müşteri: ${o.take(5).map((c) {
        final days = now.difference(c.lastContact).inDays;
        return '${c.name} (${days == 0 ? 'bugün konuşuldu' : '$days gündür konuşulmadı'})';
      }).join(', ')}.', screen: Stage5Screen.business);
    }

    // Stok
    final stockAdd = RegExp(r'^(?:jarvis )?stok(?: ekle| girisi|a ekle)?:? (\d+(?:[.,]\d+)?) (adet|plaka|metre|kutu|paket|kg|litre)? ?(.+)$')
        .firstMatch(f);
    if (stockAdd != null) {
      final qty = double.parse(stockAdd.group(1)!.replaceAll(',', '.'));
      final unit = stockAdd.group(2) ?? 'adet';
      final name = stockAdd.group(3)!.trim();
      final s = book.stockItem(name);
      if (s == null) {
        book.stock.add(StockItem(name, unit, qty));
      } else {
        s.qty += qty;
      }
      port.save();
      final now2 = book.stockItem(name)!;
      return Stage5Reply('Stok: ${now2.name} ${mmText(now2.qty)} ${now2.unit}.');
    }
    final stockUse = RegExp(r'^(?:jarvis )?(?:stoktan dus|stoktan cikar)?:? ?(\d+(?:[.,]\d+)?) (adet|plaka|metre|kutu|paket|kg|litre)? ?(.+?)'
            r'( kullandim| sattim| stoktan dus| cikti)?$')
        .firstMatch(f);
    if (stockUse != null && (f.startsWith('stoktan') || stockUse.group(4) != null)) {
      final name = stockUse.group(3)!.trim();
      final s = book.stockItem(name);
      if (s == null) return Stage5Reply('"$name" stokta kayıtlı değil.');
      s.qty -= double.parse(stockUse.group(1)!.replaceAll(',', '.'));
      port.save();
      return Stage5Reply('${s.name} kalan ${mmText(s.qty)} ${s.unit}.${s.low ? ' En az ${mmText(s.minQty!)} olmalıydı, azaldı.' : ''}'
          '${s.qty < 0 ? ' Stok eksiye düştü, sayımı kontrol et.' : ''}');
    }
    final stockMin = RegExp(r'^(.+?) (?:en az|minimum) (\d+(?:[.,]\d+)?) (?:olsun|olmali)').firstMatch(f);
    if (stockMin != null) {
      final s = book.stockItem(stockMin.group(1)!);
      if (s != null) {
        s.minQty = double.parse(stockMin.group(2)!.replaceAll(',', '.'));
        port.save();
        return Stage5Reply('${s.name} ${mmText(s.minQty!)} ${s.unit} altına düşünce söyleyeceğim.');
      }
    }
    if (RegExp(r'stok durumu|stokta ne var|stoklarim|azalan stok').hasMatch(f)) {
      if (book.stock.isEmpty) return const Stage5Reply('Stok kaydı yok.');
      final low = book.stock.where((s) => s.low).toList();
      final list = book.stock.take(6).map((s) => '${s.name} ${mmText(s.qty)} ${s.unit}').join(', ');
      return Stage5Reply('${low.isEmpty ? '' : 'Azalan: ${low.map((s) => s.name).join(', ')}. '}$list.', screen: Stage5Screen.business);
    }

    // Gelir / gider
    final money = RegExp(r'^(?:jarvis )?(gelir|gider|harcama|masraf|tahsilat)(?: ekle)?:? (.+)$').firstMatch(f);
    if (money != null) {
      final body = money.group(2)!;
      final amount = parseTurkishAmount(body);
      if (amount == null || amount <= 0) return const Stage5Reply('Tutarı anlayamadım. Örneğin "gelir: 15 bin, mobilya, Elif mutfak".');
      final income = money.group(1) == 'gelir' || money.group(1) == 'tahsilat';
      final area = detectArea(body) ?? 'genel';
      final rawBody = _after(raw, ':').isNotEmpty ? _after(raw, ':') : body;
      final note = rawBody.replaceFirst(RegExp(r'^[\d.,]+\s*(bin|milyon)?\s*(tl|lira)?\s*,?\s*', caseSensitive: false), '').trim();
      book.ledger.add(LedgerEntry(now, income, amount, area, note));
      port.save();
      return Stage5Reply('${income ? 'Gelir' : 'Gider'} kaydedildi: ${formatTl(amount)}, ${businessAreas[area]!.toLowerCase()}.');
    }
    if (RegExp(r'kar zarar|kar-zarar|ne kadar kazandim|bu ay kar').hasMatch(f)) {
      final from = f.contains('bu yil') ? DateTime(now.year) : DateTime(now.year, now.month);
      final label = f.contains('bu yil') ? 'Bu yıl' : 'Bu ay';
      final pl = book.profitLoss(from, now.add(const Duration(seconds: 1)), area: detectArea(f));
      final text = profitLossText(pl, label);
      return Stage5Reply(port.privateAudio ? text : 'Kâr-zarar özetini ekrana yazdım; kulaklık takılı değil, sesli okumadım.',
          screen: Stage5Screen.text, title: 'Kâr-zarar', detail: text);
    }

    // Tedarikçi fiyatları
    final sp = RegExp(r'^(?:jarvis )?(?:fiyat kaydet|tedarikci fiyati):? (.+?) (\d+(?:[.,]\d+)?)\s*(bin)?\s*(?:tl|lira)?$').firstMatch(f);
    if (sp != null) {
      final rawBody = _after(raw, ':');
      final words = (rawBody.isEmpty ? sp.group(1)! : rawBody.replaceAll(RegExp(r'\s*[\d.,]+\s*(bin)?\s*(tl|lira)?\s*$', caseSensitive: false), ''))
          .split(RegExp(r'\s+'))
          .toList();
      if (words.length < 2) return const Stage5Reply('Tedarikçi ve ürünü söyle: "fiyat kaydet: Kerem Kereste, beyaz sunta 1850".');
      final comma = rawBody.indexOf(',');
      final supplier = comma > 0 ? rawBody.substring(0, comma).trim() : words.take(words.length ~/ 2).join(' ');
      final item = comma > 0
          ? rawBody.substring(comma + 1).replaceAll(RegExp(r'\s*[\d.,]+\s*(bin)?\s*(tl|lira)?\s*$', caseSensitive: false), '').trim()
          : words.skip(words.length ~/ 2).join(' ');
      var price = double.parse(sp.group(2)!.replaceAll('.', '').replaceAll(',', '.'));
      if (sp.group(3) != null) price *= 1000;
      book.prices.add(SupplierPrice(item, supplier, price, now));
      port.save();
      final all = book.pricesFor(item);
      final cheapest = all.isEmpty ? null : all.first;
      return Stage5Reply('$supplier: $item ${formatTl(price)}.'
          '${cheapest != null && all.length > 1 ? ' En ucuz ${cheapest.supplier} (${formatTl(cheapest.price)}).' : ''}');
    }
    final cmp = RegExp(r'^(?:fiyat karsilastir|fiyatlarini karsilastir):? (.+)$').firstMatch(f) ??
        RegExp(r'^(.+?) fiyatlari$').firstMatch(f);
    if (cmp != null) {
      final list = book.pricesFor(cmp.group(1)!);
      if (list.isEmpty) return Stage5Reply('"${cmp.group(1)}" için kayıtlı tedarikçi fiyatı yok.');
      return Stage5Reply(list
              .take(4)
              .map((p) => '${p.supplier} ${formatTl(p.price)} (${dateText(p.at)})')
              .join(', ') +
          '. Tarihler fiyatı kaydettiğin gün.');
    }

    // Alacak / fatura hatırlatma
    final rec = RegExp(r'^(?:fatura|alacak|odeme) hatirlat:? (\S+?) (\d[\d.,]*\s*(?:bin)?)\s*(?:tl|lira)? (.+)$').firstMatch(f);
    if (rec != null) {
      final amount = parseTurkishAmount(rec.group(2)!);
      final due = parseDueDate(rec.group(3)!, now);
      if (amount == null || due == null) return const Stage5Reply('Kişi, tutar ve tarih lazım: "fatura hatırlat: Kerem 8 bin 15 ocak".');
      final who = _cap(rec.group(1)!);
      book.receivables.add(Receivable(who, amount, due, book.customer(who)?.area ?? 'genel'));
      port.save();
      port.addReminder('$who ödemesi: ${formatTl(amount)}', due);
      return Stage5Reply('$who için ${formatTl(amount)} alacak kaydedildi, ${dateText(due)} günü hatırlatacağım.');
    }
    final paid = RegExp(r'^(\S+?) (odedi|odemesini yapti|parayi yatirdi)').firstMatch(f);
    if (paid != null) {
      final k = BusinessBook.key(paid.group(1)!);
      final r = book.receivables.where((r) => !r.paid && BusinessBook.key(r.who) == k).firstOrNull;
      if (r != null) {
        r.paid = true;
        book.ledger.add(LedgerEntry(now, true, r.amount, r.area, '${r.who} ödemesi'));
        port.save();
        return Stage5Reply('${r.who} ödemesi kapandı ve ${formatTl(r.amount)} gelir olarak yazıldı.');
      }
    }
    if (RegExp(r'alacaklarim|kim borclu|odenmeyen faturalar|geciken odemeler').hasMatch(f)) {
      final open = book.receivables.where((r) => !r.paid).toList()..sort((a, b) => a.due.compareTo(b.due));
      if (open.isEmpty) return const Stage5Reply('Açık alacak yok.');
      final late = book.overdue(now).length;
      final text = open.take(5).map((r) => '${r.who} ${formatTl(r.amount)}, ${dateText(r.due)}').join('; ');
      return Stage5Reply(port.privateAudio ? '${open.length} açık alacak${late > 0 ? ', $late tanesi gecikmiş' : ''}. $text.' :
          '${open.length} açık alacak${late > 0 ? ', $late tanesi gecikmiş' : ''}. Tutarları ekrana yazdım.',
          screen: Stage5Screen.text, title: 'Alacaklar', detail: text);
    }
    return null;
  }

  // ── FORGE ──
  Future<Stage5Reply?> _forge(String raw, String f) async {
    final repo = parseRepoRef(raw);
    if (repo != null && RegExp(r'github|depo').hasMatch(f) && RegExp(r'incele|bak|ozetle|analiz').hasMatch(f)) {
      final info = await port.githubGet('repos/${repo.owner}/${repo.repo}');
      if (info is! Map<String, dynamic>) {
        return Stage5Reply('${repo.owner}/${repo.repo} deposuna ulaşamadım. Yalnızca herkese açık depolara bakabiliyorum; '
            'ad yanlış olabilir ya da internet yok.');
      }
      final langs = await port.githubGet('repos/${repo.owner}/${repo.repo}/languages');
      final rel = await port.githubGet('repos/${repo.owner}/${repo.repo}/releases/latest');
      final facts = repoFacts(info, langs is Map<String, dynamic> ? langs : null, rel is Map<String, dynamic> ? rel : null);
      var detail = facts;
      if (port.canChat) {
        final readme = await port.githubGet('repos/${repo.owner}/${repo.repo}/readme');
        final text = readme is Map && readme['text'] is String ? (readme['text'] as String) : '';
        final summary = await port.ask(forgeSystem,
            'GitHub deposu bilgileri:\n$facts\n\nREADME (ilk kısım):\n${text.length > 3000 ? text.substring(0, 3000) : text}\n\n'
            'Bu depo ne işe yarıyor, olgunluğu nasıl, kullanmadan önce nelere bakılmalı? Kısa yaz. Kodu çalıştırmadın.');
        if (summary != null && summary.trim().isNotEmpty) detail = '$facts\n\n$summary';
      }
      return Stage5Reply(facts, screen: Stage5Screen.text, title: '${repo.owner}/${repo.repo}', detail: detail);
    }

    final job = parseForge(raw);
    if (job == null) return null;
    var input = job.input;
    if (job.usesClipboard || input.isEmpty) {
      input = (await port.clipboard())?.trim() ?? '';
      if (input.isEmpty) return const Stage5Reply('Panoda bir şey yok. Kodu ya da hatayı kopyalayıp tekrar söyle.');
    }
    if (!port.canChat) {
      return const Stage5Reply('Bunun için yapay zekâ bağlantısı gerekiyor; Ayarlar\'dan kendi anahtarını ekleyebilirsin.');
    }
    final out = await port.ask(forgeSystem, forgePrompt(job.task, input));
    if (out == null || out.trim().isEmpty) return const Stage5Reply('FORGE cevap üretemedi. İnternet ya da yapay zekâ bağlantısı olmayabilir.');
    final lines = '\n'.allMatches(out).length + 1;
    return Stage5Reply('${_cap(forgeTaskNames[job.task]!)} hazır, ekrana yazdım ($lines satır). Kodu çalıştırmadım; denemeden kullanma.',
        screen: Stage5Screen.text, title: 'FORGE · ${forgeTaskNames[job.task]}', detail: out);
  }

  static String _cap(String s) {
    final t = s.trim();
    if (t.isEmpty) return t;
    final first = t[0] == 'i' ? 'İ' : t[0].toUpperCase();
    return first + t.substring(1);
  }
}
