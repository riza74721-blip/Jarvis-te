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
      'Ses tonuna göre üslup. Ses kaydı cihazda kalır.', plannedVersion: '1.5.0'),
  CoreModule('evolution', 'EVOLUTION', CoreBranch.memory, ModuleState.partial,
      'Hermes notları var; hatalardan öğrenip öneri hazırlama Aşama 4. Değişikliğe sen karar verirsin.', plannedVersion: '1.7.0'),
  CoreModule('digital_twin', 'DIGITAL TWIN', CoreBranch.memory, ModuleState.planned, '', plannedVersion: '1.7.0'),
  CoreModule('time_machine', 'TIME MACHINE', CoreBranch.memory, ModuleState.planned, 'Kişisel zaman çizelgesi.', plannedVersion: '1.7.0'),
  // Karar
  CoreModule('decision', 'Karar merkezi', CoreBranch.decision, ModuleState.working,
      'Komutu doğru modüle yönlendirir; bir modül çökerse uygulama devam eder.'),
  CoreModule('authority', 'Yetki merkezi', CoreBranch.decision, ModuleState.working,
      '3 seviye izin; JARVIS kendi iznini değiştiremez; tek komutla her şeyi durdur.'),
  CoreModule('mission_control', 'MISSION CONTROL', CoreBranch.decision, ModuleState.working,
      'Ekran görevlerinin durumu, adım, süre, hata; uygulama kapanırsa "yarıda kaldı" olarak korunur.'),
  CoreModule('stability', 'Kararlılık', CoreBranch.decision, ModuleState.partial,
      'Hata türü günlüğü ve kullanım sayacı var; 24 saat kesintisiz çalışma testi yapılmadı.', plannedVersion: '1.10.0'),
  CoreModule('fallback', 'Yedek yapay zekâ sağlayıcısı', CoreBranch.decision, ModuleState.working,
      'Ana sağlayıcı hata verirse yedeğe geçer.'),
  CoreModule('multi_agent', 'MULTI-AGENT', CoreBranch.decision, ModuleState.planned, '', plannedVersion: '1.7.0'),
  CoreModule('prediction', 'PREDICTION', CoreBranch.decision, ModuleState.planned, '', plannedVersion: '1.7.0'),
  CoreModule('dream', 'DREAM', CoreBranch.decision, ModuleState.planned, 'Şarjdayken değerlendirme.', plannedVersion: '1.7.0'),
  CoreModule('offline', 'OFFLINE CORE', CoreBranch.decision, ModuleState.planned,
      'Cihazda yerel model; telefonun kapasitesi ölçülmedi.', plannedVersion: '1.10.0'),
  // Algı
  CoreModule('live', 'JARVIS LIVE (ekran)', CoreBranch.sensing, ModuleState.working,
      'Varsayılan kapalı; yalnızca açtığında ekran yazılarını okur.'),
  CoreModule('ghost_hud', 'GHOST HUD', CoreBranch.sensing, ModuleState.partial,
      'Taşınabilir baloncuk: tek dokunuş konuş, hızlı komutlar, saydamlık. Telefonda denenmedi.', plannedVersion: '1.10.0'),
  CoreModule('marking', 'Ekranda işaretleme', CoreBranch.sensing, ModuleState.partial,
      'Gerçek ekran öğesinin etrafına kutu, daire ya da ok; yazısı olmayan öğeleri bulamaz.', plannedVersion: '1.10.0'),
  CoreModule('vision', 'VISION (canlı kamera)', CoreBranch.sensing, ModuleState.partial,
      'Canlı kamera, telefonda nesne/barkod/yazı, hareket izleme. Gerçek ölçek (AR) ve makro lens yok.', plannedVersion: '1.8.0'),
  CoreModule('camera_center', 'Kamera merkezi', CoreBranch.sensing, ModuleState.partial,
      'Yetkili kameralardan anlık görüntü; RTSP/ONVIF canlı akış yok.', plannedVersion: '1.9.0'),
  CoreModule('identity', 'IDENTITY', CoreBranch.sensing, ModuleState.planned,
      'Hassas işlemlerde Android biyometrik doğrulama; yalnızca sesle kilit açılmaz.', plannedVersion: '1.10.0'),
  // İletişim
  CoreModule('whatsapp', 'WhatsApp', CoreBranch.communication, ModuleState.working,
      'Kişiyi doğrulayıp onayla gönderir; gönderildiğini ekrandan kontrol eder.'),
  CoreModule('style', 'Yazışma tarzı', CoreBranch.communication, ModuleState.working,
      'İçe aktarılan yazışmalardan senin tarzını öğrenir.'),
  CoreModule('calls', 'Telefon sekreteri', CoreBranch.communication, ModuleState.partial,
      'Arayanı bildirir, aç/reddet; arama içinde konuşma Android izin vermediği için yok.', plannedVersion: '1.5.0'),
  CoreModule('human_analysis', 'HUMAN ANALYSIS', CoreBranch.communication, ModuleState.partial,
      'İçe aktarılmış sohbetlerden sayısal gözlem, telefonda; teşhis yok.', plannedVersion: '1.7.0'),
  CoreModule('translator', 'TRANSLATOR', CoreBranch.communication, ModuleState.partial,
      'İki yönlü sesli tercüme, 15 dil; internet gerekir, çevrimdışı yok.', plannedVersion: '1.10.0'),
  CoreModule('negotiator', 'NEGOTIATOR', CoreBranch.communication, ModuleState.partial,
      'Senin verdiğin taban fiyat ve sınırlarla; gizli rakam kulaklık yoksa ekranda; taahhüt vermez.', plannedVersion: '1.8.0'),
  // İş
  CoreModule('midas', 'MIDAS', CoreBranch.work, ModuleState.partial, 'Finans takibi var; piyasa verisi Aşama 5.', plannedVersion: '1.8.0'),
  CoreModule('forge', 'FORGE', CoreBranch.work, ModuleState.planned, '', plannedVersion: '1.8.0'),
  CoreModule('business', 'BUSINESS', CoreBranch.work, ModuleState.planned, '', plannedVersion: '1.8.0'),
  CoreModule('atlas', 'ATLAS', CoreBranch.work, ModuleState.partial,
      'Uçuş radarı gerçek OpenSky verisiyle; veri yoksa uydurmaz. Uydu, deprem, gemi Aşama 6.', plannedVersion: '1.9.0'),
  CoreModule('sentinel', 'SENTINEL', CoreBranch.work, ModuleState.partial,
      'Mevcut güvenlik uyarıları var; dolandırıcılık bağlantı kontrolü Aşama 7.', plannedVersion: '1.10.0'),
  // Cihaz
  CoreModule('phone', 'Telefon kontrolü', CoreBranch.device, ModuleState.working, 'Erişilebilirlik ile uygulama kontrolü.'),
  CoreModule('smart_home', 'SMART HOME', CoreBranch.device, ModuleState.partial,
      'Home Assistant bağlantısı; kendi sunucun gerekir.', plannedVersion: '1.9.0'),
  CoreModule('remote_pc', 'REMOTE PC', CoreBranch.device, ModuleState.planned,
      'Bilgisayarda küçük bir yardımcı program gerekir; yalnızca yetkilendirdiğin bilgisayar.', plannedVersion: '1.9.0'),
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
