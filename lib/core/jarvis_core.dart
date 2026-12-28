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
  CoreModule('persona', 'Kişilik hafızası', CoreBranch.memory, ModuleState.working,
      'Değerlendirmeler, kullanılan espriler, kabul edilen hatalar saklanır.'),
  CoreModule('deep_memory', 'DEEP MEMORY', CoreBranch.memory, ModuleState.partial,
      'Uzun vadeli notlar var; aylar öncesini konu bazlı hatırlama sonraki sürümde.', plannedVersion: '1.6.0'),
  CoreModule('evolution', 'EVOLUTION', CoreBranch.memory, ModuleState.planned,
      'Hatalardan öğrenip geliştirme önerisi hazırlama. Değişikliğe sen karar verirsin.', plannedVersion: '1.6.0'),
  CoreModule('digital_twin', 'DIGITAL TWIN', CoreBranch.memory, ModuleState.planned, '', plannedVersion: '1.6.0'),
  CoreModule('time_machine', 'TIME MACHINE', CoreBranch.memory, ModuleState.planned, '', plannedVersion: '1.6.0'),
  CoreModule('emotion', 'EMOTION', CoreBranch.memory, ModuleState.planned,
      'Ses tonuna göre üslup. Ses kaydı cihazda kalır.', plannedVersion: '1.6.0'),
  // Karar ve görev
  CoreModule('decision', 'Karar merkezi', CoreBranch.decision, ModuleState.working,
      'Hangi yeteneğin kullanılacağına JARVIS karar verir; mod seçmen gerekmez.'),
  CoreModule('fallback', 'Yedek yapay zekâ sağlayıcısı', CoreBranch.decision, ModuleState.working,
      'Ana sağlayıcı çalışmazsa yedek devreye girer (Ayarlar > Yedek sağlayıcı; boşsa yedek yok).'),
  CoreModule('mission_control', 'MISSION CONTROL', CoreBranch.decision, ModuleState.partial,
      'Mevcut görev yöneticisi var; uzun süreli görev raporları sonraki sürümde.', plannedVersion: '1.6.0'),
  CoreModule('multi_agent', 'MULTI-AGENT', CoreBranch.decision, ModuleState.planned, '', plannedVersion: '1.6.0'),
  CoreModule('prediction', 'PREDICTION', CoreBranch.decision, ModuleState.planned, '', plannedVersion: '1.6.0'),
  CoreModule('dream', 'DREAM', CoreBranch.decision, ModuleState.planned, 'Şarjdayken değerlendirme.', plannedVersion: '1.6.0'),
  CoreModule('offline', 'OFFLINE CORE', CoreBranch.decision, ModuleState.planned,
      'Cihazda yerel model; telefonun kapasitesi ölçülmedi.', plannedVersion: '1.6.0'),
  // Algılama
  CoreModule('live', 'JARVIS LIVE (ekran)', CoreBranch.sensing, ModuleState.working,
      'Varsayılan kapalı. Hassas ekranlarda bakmaz, ekran görüntüsü saklamaz.'),
  CoreModule('ghost_hud', 'GHOST HUD', CoreBranch.sensing, ModuleState.partial,
      'Mevcut yüzen baloncuk var; hareketli küçük arayüz sonraki sürümde.', plannedVersion: '1.6.0'),
  CoreModule('vision', 'VISION (canlı kamera)', CoreBranch.sensing, ModuleState.planned,
      'Fotoğrafla analiz var; canlı kamera oturumu 1.4.0.', plannedVersion: '1.4.0'),
  CoreModule('identity', 'IDENTITY', CoreBranch.sensing, ModuleState.planned,
      'Hassas işlemlerde Android biyometrik doğrulama; yalnızca sesle kilit açılmaz.', plannedVersion: '1.6.0'),
  // İletişim
  CoreModule('whatsapp', 'WhatsApp', CoreBranch.communication, ModuleState.working,
      'Rehberden kişi, doğrulanmış sohbet, yalnızca açık onayla gönderim.'),
  CoreModule('style', 'Yazışma tarzı', CoreBranch.communication, ModuleState.working,
      'İçe aktarılan sohbetlerden yalnızca senin mesajlarınla öğrenir.'),
  CoreModule('calls', 'Telefon sekreteri', CoreBranch.communication, ModuleState.partial,
      'Arayanı duyurur, sesle aç/reddet. Arama içinde konuşma Android\'de mümkün değil.'),
  CoreModule('human_analysis', 'HUMAN ANALYSIS', CoreBranch.communication, ModuleState.planned,
      'Yalnızca izin verdiğin konuşmalarda, gözlem olarak.', plannedVersion: '1.6.0'),
  CoreModule('translator', 'TRANSLATOR', CoreBranch.communication, ModuleState.partial,
      'Mevcut çeviri (Polyglot) var; anlık konuşma çevirisi sonraki sürümde.', plannedVersion: '1.6.0'),
  CoreModule('negotiator', 'NEGOTIATOR', CoreBranch.communication, ModuleState.planned, '', plannedVersion: '1.6.0'),
  // İş ve araştırma
  CoreModule('atlas', 'ATLAS', CoreBranch.work, ModuleState.planned, 'Uydu, uçuş, deprem, hava, haber.', plannedVersion: '1.5.0'),
  CoreModule('midas', 'MIDAS', CoreBranch.work, ModuleState.partial, 'Finans takibi var; piyasa verisi 1.5.0.', plannedVersion: '1.5.0'),
  CoreModule('forge', 'FORGE', CoreBranch.work, ModuleState.planned, '', plannedVersion: '1.6.0'),
  CoreModule('business', 'BUSINESS', CoreBranch.work, ModuleState.planned, '', plannedVersion: '1.6.0'),
  CoreModule('sentinel', 'SENTINEL', CoreBranch.work, ModuleState.partial,
      'Mevcut güvenlik uyarıları var; dolandırıcılık bağlantı kontrolü sonraki sürümde.', plannedVersion: '1.6.0'),
  // Cihaz
  CoreModule('phone', 'Telefon kontrolü', CoreBranch.device, ModuleState.working, 'Erişilebilirlik ile uygulama kontrolü.'),
  CoreModule('smart_home', 'SMART HOME', CoreBranch.device, ModuleState.partial,
      'Mevcut akıllı ev servisi; desteklenen cihazlarla sınırlı.'),
  CoreModule('remote_pc', 'REMOTE PC', CoreBranch.device, ModuleState.planned,
      'Bilgisayarda küçük bir yardımcı program gerekir; yalnızca yetkilendirdiğin bilgisayar.', plannedVersion: '1.6.0'),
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
