import 'dart:async';

import 'package:flutter/foundation.dart';

/// JARVIS CORE (Madde 93): tek kimlik, tek karar merkezi. Aşağıdaki
/// yetenekler ayrı asistan değil, JARVIS'in arka planda kullandığı modüllerdir.
/// Bu liste kullanıcıya dürüst durum göstermek içindir: "çalışıyor" yalnızca
/// kodu gerçekten var olan modüller içindir.
enum CoreBranch { memory, decision, sensing, communication, work, device }

const coreBranchLabels = {
  CoreBranch.memory: 'Ortak hafıza ve kişilik',
  CoreBranch.decision: 'Karar ve görev yönetimi',
  CoreBranch.sensing: 'Algılama (kamera, ekran, ses)',
  CoreBranch.communication: 'İletişim (WhatsApp, aramalar, sohbet)',
  CoreBranch.work: 'İş ve araştırma',
  CoreBranch.device: 'Cihaz kontrolü (telefon, bilgisayar, akıllı ev)',
};

enum ModuleState { working, partial, planned, notPossible }

const moduleStateLabels = {
  ModuleState.working: 'Çalışıyor',
  ModuleState.partial: 'Kısmen',
  ModuleState.planned: 'Henüz yok',
  ModuleState.notPossible: 'Android izin vermiyor',
};

class CoreModule {
  final String id;
  final String name;
  final CoreBranch branch;
  final ModuleState state;
  final String note;
  final String? plannedVersion;
  const CoreModule(this.id, this.name, this.branch, this.state, this.note, {this.plannedVersion});
}

/// Modül haritası. Sürüm ilerledikçe durumlar güncellenir.
const coreModules = <CoreModule>[
  // Hafıza ve kişilik
  CoreModule('memory', 'Ortak hafıza', CoreBranch.memory, ModuleState.working,
      'Konuşma hafızası ve kişi profilleri; kişiler arası geçmiş birbirine karışmaz.'),
  CoreModule('deep_memory', 'DEEP MEMORY', CoreBranch.memory, ModuleState.working,
      '10 katman, kaynak/tarih/güven, çelişki tespiti, şifreli saklama. Anlamsal arama isteğe bağlı (Gemini).'),
  CoreModule('soul', 'JARVIS SOUL', CoreBranch.memory, ModuleState.working,
      'Karakter ve üslup kuralları; bilinç iddiası yok, "efendim" seyrek.'),
  CoreModule('persona', 'Kişilik hafızası', CoreBranch.memory, ModuleState.working,
      'Kişilik türleri ve duygu ipuçları.'),
  CoreModule('emotion', 'EMOTION', CoreBranch.memory, ModuleState.planned,
      'Ses tonuna göre üslup. Ses kaydı cihazda kalır.', plannedVersion: 'sonraki'),
  CoreModule('evolution', 'EVOLUTION', CoreBranch.memory, ModuleState.partial,
      'Düzeltmeleri, tekrar eden hataları ve başarısız görevleri sayar, öneri hazırlar; kendi kodunu ve izinlerini değiştirmez, ayrı test ortamı ve geri alma yok.',
      plannedVersion: 'sonraki'),
  CoreModule('digital_twin', 'DIGITAL TWIN', CoreBranch.memory, ModuleState.partial,
      'Hafızadaki kayıtlarla beş yönlü karşılaştırma ve karar denetimi; yapay zekâ anahtarı gerekir.', plannedVersion: 'sonraki'),
  CoreModule('time_machine', 'TIME MACHINE', CoreBranch.memory, ModuleState.partial,
      'Günlük, haftalık, aylık, yıllık özet ve geçen haftayla karşılaştırma; iş defterindeki gelir-gider ve müşteri kayıtları dahil. Fotoğraf ve e-posta yok.',
      plannedVersion: 'sonraki'),
  // Karar
  CoreModule('decision', 'Karar merkezi', CoreBranch.decision, ModuleState.working,
      'Komutu doğru modüle yönlendirir; bir modül çökerse uygulama devam eder.'),
  CoreModule('authority', 'Yetki merkezi', CoreBranch.decision, ModuleState.working,
      '3 seviye izin; JARVIS kendi iznini değiştiremez; tek komutla her şeyi durdur.'),
  CoreModule('mission_control', 'MISSION CONTROL', CoreBranch.decision, ModuleState.working,
      'Ekran görevlerinin durumu, adım, süre, hata; uygulama kapanırsa "yarıda kaldı" olarak korunur.'),
  CoreModule('stability', 'Kararlılık', CoreBranch.decision, ModuleState.partial,
      'Hata türü günlüğü, modül çökünce uygulama devam eder, buluttaki yük testi; düşük pilde arka plan işleri yavaşlar. '
          '24 saat kesintisiz çalışma testi telefonda yapılmadı.',
      plannedVersion: 'sonraki'),
  CoreModule('fallback', 'Yedek yapay zekâ sağlayıcısı', CoreBranch.decision, ModuleState.working,
      'Ana sağlayıcı hata verirse yedeğe geçer.'),
  CoreModule('multi_agent', 'MULTI-AGENT', CoreBranch.decision, ModuleState.partial,
      'Sekiz uzman aynı modelin ayrı görev tanımlarıyla sırayla çalışır, JARVIS birleştirir; uzmanlar internette aramaz.', plannedVersion: 'sonraki'),
  CoreModule('prediction', 'PREDICTION', CoreBranch.decision, ModuleState.partial,
      'Varsayılan kapalı; açılırsa cihazdaki komut ve uygulama açılış saatlerinden tahmin, kesin bilgi diye söylenmez.', plannedVersion: 'sonraki'),
  CoreModule('dream', 'DREAM', CoreBranch.decision, ModuleState.partial,
      'Varsayılan kapalı; şarjda, gece saatinde, uygulama açıkken cihazda bakım ve sabah özeti. WorkManager yok, ücretli servis yok.',
      plannedVersion: 'sonraki'),
  CoreModule('initiative', 'INITIATIVE', CoreBranch.decision, ModuleState.partial,
      'Gerçek kayda dayanan konu açma ve günde en fazla bir merak sorusu; şimdilik sen "gündemin ne" deyince.', plannedVersion: 'sonraki'),
  CoreModule('ideas', 'Fikir motoru', CoreBranch.work, ModuleState.working,
      'Fikirleri cihazda şifreli saklar; geliştirme yapay zekâ ile, internet araştırması yok.'),
  CoreModule('scenario', 'Senaryo simülasyonu', CoreBranch.work, ModuleState.working,
      'İyimser, normal, kötümser hesap cihazda; senin sayıların ve varsayımlar ayrı söylenir.'),
  CoreModule('personal_search', 'Kişisel arama', CoreBranch.memory, ModuleState.partial,
      'Hafıza, not, yapılacak, eşya yeri ve fikirlerde; fotoğraf, belge, e-posta yok.', plannedVersion: 'sonraki'),
  CoreModule('teach', 'Göstererek öğretme', CoreBranch.device, ModuleState.partial,
      '"Bunu öğren" ile adımları kaydeder, şifre alanını yazmaz; telefonda denenmedi.', plannedVersion: 'sonraki'),
  CoreModule('offline', 'OFFLINE CORE', CoreBranch.decision, ModuleState.partial,
      'İnternetsiz: Türkçe sesli hesap, not, hatırlatma, alarm, uygulama açma, hafıza, telefonda nesne/yazı tanıma. '
          'Cihaza gömülü dil modeli yok; RAM ve işlemciye göre hangi boy modelin uygun olduğunu söyler.',
      plannedVersion: 'sonraki'),
  // Algı
  CoreModule('live', 'JARVIS LIVE (ekran)', CoreBranch.sensing, ModuleState.working,
      'Varsayılan kapalı; yalnızca açtığında ekran yazılarını okur.'),
  CoreModule('ghost_hud', 'GHOST HUD', CoreBranch.sensing, ModuleState.partial,
      'Taşınabilir baloncuk: tek dokunuş konuş, hızlı komutlar, saydamlık. Telefonda denenmedi.', plannedVersion: 'sonraki'),
  CoreModule('marking', 'Ekranda işaretleme', CoreBranch.sensing, ModuleState.partial,
      'Gerçek ekran öğesinin etrafına kutu, daire ya da ok; yazısı olmayan öğeleri bulamaz.', plannedVersion: 'sonraki'),
  CoreModule('vision', 'VISION (canlı kamera)', CoreBranch.sensing, ModuleState.partial,
      'Canlı kamera, telefonda nesne/barkod/yazı, hareket izleme. Gerçek ölçek yalnızca mobilya AR ekranında; makro lens yok.',
      plannedVersion: 'sonraki'),
  CoreModule('camera_center', 'Kamera merkezi', CoreBranch.sensing, ModuleState.partial,
      'Yetkili kameralardan anlık görüntü; internetteki kamerada görüntü tarihi okunur, tarih yoksa canlı olduğu doğrulanamaz denir. RTSP/ONVIF canlı akış yok.',
      plannedVersion: 'sonraki'),
  CoreModule('identity', 'IDENTITY', CoreBranch.sensing, ModuleState.partial,
      'İsteğe bağlı: kalıcı silme, güvenlik ayarı, kilit/alarm gibi kritik işlemlerde telefon kilidi (parmak izi, yüz, ekran kilidi) ya da JARVIS PIN\'i. '
          'Ses tek başına yetki sayılmaz. Ses ve kulaklık tanıma yok. Telefonda denenmedi.',
      plannedVersion: 'sonraki'),
  // İletişim
  CoreModule('whatsapp', 'WhatsApp', CoreBranch.communication, ModuleState.working,
      'Kişiyi doğrulayıp onayla gönderir; gönderildiğini ekrandan kontrol eder.'),
  CoreModule('style', 'Yazışma tarzı', CoreBranch.communication, ModuleState.working,
      'İçe aktarılan yazışmalardan senin tarzını öğrenir.'),
  CoreModule('calls', 'Telefon sekreteri', CoreBranch.communication, ModuleState.partial,
      'Arayanı bildirir, aç/reddet; arama içinde konuşma Android izin vermediği için yok.', plannedVersion: 'sonraki'),
  CoreModule('human_analysis', 'HUMAN ANALYSIS', CoreBranch.communication, ModuleState.partial,
      'İçe aktarılmış sohbetlerden sayısal gözlem, telefonda; teşhis yok.', plannedVersion: 'sonraki'),
  CoreModule('translator', 'TRANSLATOR', CoreBranch.communication, ModuleState.partial,
      'İki yönlü sesli tercüme, 15 dil; internet gerekir, çevrimdışı yok.', plannedVersion: 'sonraki'),
  CoreModule('negotiator', 'NEGOTIATOR', CoreBranch.communication, ModuleState.partial,
      'Senin verdiğin taban fiyat ve sınırlarla; gizli rakam kulaklık yoksa ekranda; taahhüt vermez. Mobilya maliyetini kendisi almaz, sen söylersin.',
      plannedVersion: 'sonraki'),
  // İş
  CoreModule('midas', 'MIDAS', CoreBranch.work, ModuleState.partial,
      'Kişisel finans ve iş defteri; döviz (TCMB) ve kripto (CoinGecko) anahtarsız. Altın ve borsa için ücretsiz resmi kaynak yok. Alım satım yapmaz.',
      plannedVersion: 'sonraki'),
  CoreModule('forge', 'FORGE', CoreBranch.work, ModuleState.partial,
      'Kod yazma, inceleme, hata ve derleme çıktısı analizi, test senaryosu, doküman (yapay zekâ anahtarı gerekir); herkese açık GitHub depo özeti. Kodu derlemez ve çalıştırmaz.',
      plannedVersion: 'sonraki'),
  CoreModule('business', 'BUSINESS', CoreBranch.work, ModuleState.partial,
      'Müşteri, durum, takip hatırlatması, stok, gelir-gider, kâr-zarar, tedarikçi fiyatı, alacak; mobilya, yapı market, yazılım, oyun ayrı. İnternetten rakip ve müşteri araştırması kendi arama anahtarınla (Brave), kaynak gösterir.',
      plannedVersion: 'sonraki'),
  CoreModule('furniture', 'Mobilya tasarımı', CoreBranch.work, ModuleState.working,
      '7 ürün tipi, mm hassas parça ölçüsü, testere payı, damar yönü, bant, aksesuar, plaka yerleşimi, maliyet, taslak teklif; PDF, CSV, DXF, OBJ. Fiyatları sen girersin.'),
  CoreModule('dynamic_ui', 'Dinamik arayüz', CoreBranch.work, ModuleState.partial,
      'Komuta göre mobilya, iş defteri ve sonuç ekranı açılır; her görev için ayrı arayüz üretmez.', plannedVersion: 'sonraki'),
  CoreModule('ar', 'AR (artırılmış gerçeklik)', CoreBranch.work, ModuleState.partial,
      'ARCore destekleyen telefonda tasarladığın mobilyayı gerçek ölçüsüyle zemine koyar; döndürme, kapak rengi, önce/sonra. '
          'Duvar algılama, kapak modeli, tezgah değiştirme yok. Ölçü ARCore\'a dayanır; kesimden önce metreyle doğrula. Telefonda denenmedi.',
      plannedVersion: 'sonraki'),
  CoreModule('atlas', 'ATLAS', CoreBranch.work, ModuleState.partial,
      'Deprem (AFAD, USGS), hava (Open-Meteo), döviz, kripto, haber (RSS), uzay istasyonu, uçuş (OpenSky), gemi (kendi AIS anahtarınla). '
          'Veri yoksa uydurmaz. Canlı sunucular telefonda denenmedi; uydu yörüngesi yok.',
      plannedVersion: 'sonraki'),
  CoreModule('sentinel', 'SENTINEL', CoreBranch.work, ModuleState.partial,
      'Bağlantı ve mesajda dolandırıcılık işaretleri (sahte banka/kargo, IBAN değişikliği, kod isteme), güvenlik yaması yaşı, ekran kilidi, '
          'geliştirici seçenekleri, uygulama izinleri. Kurala dayalı tahmin; kesin hüküm vermez, internetten adres sorgulamaz.',
      plannedVersion: 'sonraki'),
  // Cihaz
  CoreModule('phone', 'Telefon kontrolü', CoreBranch.device, ModuleState.working, 'Erişilebilirlik ile uygulama kontrolü.'),
  CoreModule('smart_home', 'SMART HOME', CoreBranch.device, ModuleState.partial,
      'Home Assistant ile cihazı adıyla bulur, sonucu kontrol eder; kilit, alarm, garaj onay ister. MQTT ve Matter yalnızca Home Assistant üzerinden.',
      plannedVersion: 'sonraki'),
  CoreModule('remote_pc', 'REMOTE PC', CoreBranch.device, ModuleState.partial,
      'QR ile eşleşme, AES-256-GCM şifre; yalnızca bilgisayarda izin verdiğin komut ve uygulamalar, dosya gönderme, durum. Uzak masaüstü yok.',
      plannedVersion: 'sonraki'),
  CoreModule('continuity', 'Cihazlar arası devamlılık', CoreBranch.device, ModuleState.partial,
      'Son konuşmalar bilgisayardaki sayfada; oradan yazdığını uygulama açıkken alır. Uygulama kapalıyken çalışmaz.',
      plannedVersion: 'sonraki'),
];

/// Modül hatasını yakalar: bir modül çökerse uygulama kapanmaz.
class JarvisCore {
  JarvisCore._();
  static final JarvisCore instance = JarvisCore._();

  final Map<String, int> failures = {};

  Future<T?> run<T>(String moduleId, Future<T> Function() body, {Duration? timeout}) async {
    try {
      final f = body();
      return timeout == null ? await f : await f.timeout(timeout);
    } catch (e) {
      failures[moduleId] = (failures[moduleId] ?? 0) + 1;
      if (kDebugMode) debugPrint('[JarvisCore] $moduleId hata verdi (${e.runtimeType})');
      return null;
    }
  }
}
