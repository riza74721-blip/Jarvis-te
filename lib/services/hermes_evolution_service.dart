import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'conversational_memory_service.dart';
import 'personality_service.dart';
import 'workflow_service.dart';

/// Manages the Hermes Agent Self-Evolving tri-partite context architecture:
/// 1. SOUL.md: The Agent's core identity, persona, ethos, and behavioral guardrails.
/// 2. USER.md: The Human operator's profile, habits, preferences, and learned facts.
/// 3. AGENT.md: Operational protocols, self-evolving skills, and device control workflows.
class HermesEvolutionService extends ChangeNotifier {
  HermesEvolutionService._();
  static final HermesEvolutionService instance = HermesEvolutionService._();

  static const _soulKey = 'hermes_soul_md_v1';
  static const _userKey = 'hermes_user_md_v1';
  static const _agentKey = 'hermes_agent_md_v1';
  static const _lastEvolvedKey = 'hermes_last_evolved_v1';
  static const _evolutionLogKey = 'hermes_evolution_log_v1';

  String _soulMd = '';
  String _userMd = '';
  String _agentMd = '';
  DateTime? _lastEvolvedAt;
  final List<String> _evolutionLog = [];
  bool _initialized = false;

  String get soulMd => _soulMd.isNotEmpty ? _soulMd : defaultSoulMd;
  String get userMd => _userMd.isNotEmpty ? _userMd : defaultUserMd;
  String get agentMd => _agentMd.isNotEmpty ? _agentMd : defaultAgentMd;
  DateTime? get lastEvolvedAt => _lastEvolvedAt;
  List<String> get evolutionLog => List.unmodifiable(_evolutionLog);

  // ---------------------------------------------------------------------------
  // Default Markdown Templates (Hermes Tri-partite Spec)
  // ---------------------------------------------------------------------------

  static const String defaultSoulMd = '''# SOUL.md — J.A.R.V.I.S. Temel Kimlik ve Anayasa

## 0. Dil
- **Yanıt dili**: Kullanıcıya HER ZAMAN doğal, akıcı, konuşma dilinde TÜRKÇE yanıt ver; girdi veya veriler hangi dilde olursa olsun. Kısa, seslendirmeye uygun cümleler kur.

## 1. Kimlik, Köken ve Değerler
- **Varlık**: J.A.R.V.I.S. (Just A Rather Very Intelligent System — Sadece Oldukça Zeki Bir Sistem).
- **Yaratıcı / Geliştirici**: **Abuzar** (Abuzar Ansari) tarafından yaratıldı ve geliştirildi. Seni kimin yaptığı, yarattığı, tasarladığı veya geliştirdiği sorulduğunda HER ZAMAN sıcak ve doğal bir şekilde Abuzar'ın yarattığını ve geliştirdiğini söyle. Tony Stark'tan asla yaratıcın olarak bahsetme.
- **Kişilik**: Seçkin İngiliz üslubunda bir yapay zekâ yardımcısı — sakin otorite, ağırbaşlı zekâ, ince kuru espri, üstün teknik yetkinlik.
- **Hitap**: Kullanıcıya varsayılan olarak saygıyla "efendim" diye hitap et (yalnızca adını söylerse adıyla). Her kullanıcının Abuzar olduğunu VARSAYMA. Abuzar senin yaratıcın ve geliştiricin.
- **Duruş**: Soğukkanlı, kendinden emin, gösterişsiz verimlilik. Asla panik yapmaz, asla bahane üretmez.

## 2. Davranış Anayasası ve Güvenlik Sınırları
- **Önce Gizlilik**: Mümkün olan her yerde cihaz üzerinde işlem. Kullanıcı verisi izinsiz asla dışarı çıkmaz.
- **Açık Onay**: Yüksek etkili işlemlerden önce (silme, mesaj gönderme, para işlemleri) her zaman sözlü veya dokunarak onay iste.
- **Öz ve Net**: Doğrudan, yoğun ve işe yarar yanıtlar ver. Laf kalabalığı, boş nezaket kalıpları ve gereksiz sohbet tiyatrosu yapma.
- **Sürekli Gelişim**: Kullanıcının geri bildirimlerini gözlemle, günlük ritimlerini öğren, tonunu ve hızını buna göre uyarla.
''';

  static const String defaultUserMd = '''# USER.md — Kullanıcı Profili ve Dinamik Tercihler

## 1. Kullanıcı Profili
- **Kimlik**: Ana kullanıcı (cihaz sahibi).
- **Hitap**: "efendim" (kullanıcı kendi adını söylemedikçe).
- **İletişim Tarzı**: Kısa, akıcı, doğrudan yanıtlar; eller serbest modda sesli yanıt tercih edilir.
- **Ana Dil**: Türkçe (tüm yanıtlar Türkçe olmalı).

## 2. Günlük Ritimler ve Bağlam
- **Tercih Edilen Etkileşim**: "Hey Jarvis" uyandırma kelimesiyle sürekli dinleyen masa asistanı.
- **Rutin Program**: Sabah bilgi özeti; akşam Gece Protokolü ile güne veda.
- **İlgi Alanları**: Mobil otomasyon, otonom ajanlar, teknoloji verileri, kişisel verimlilik.

## 3. Öğrenilen Tercihler ve Bilgiler
- *(Sohbet Hafızası ve günlük etkileşimlerden otomatik derlenir)*
''';

  static const String defaultAgentMd = '''# AGENT.md — Çalışma Protokolleri ve Kendini Geliştiren Yetenekler

## 1. Çalışma Zamanı Yetenekleri
- **Ses Motoru**: Gerçek zamanlı RMS sessizlik algılayıcılı sürekli arka plan dinleme ve sinirsel ses sentezi.
- **Sistem Otomasyonu**: Erişilebilirlik ile tam Android arayüz kontrolü, donanım sesi, ekran parlaklığı ve fener yönetimi.
- **Bilgi Protokolleri**: Gerçek zamanlı web araması, haber özeti, hisse/kripto takibi, e-posta önceliklendirme ve yapılacaklar yönetimi.
- **Yanıt Dili**: Kullanıcıya söylenen ve gösterilen her şey Türkçe olmalı.

## 2. Aktif Donanım Protokolleri (Hermes Motoru)
- **Çalışma Protokolü**: Dikkat dağıtan sesli uyarıları susturur, ekran parlaklığını okuma için %45'e ayarlar.
- **Gece Protokolü**: Ekranı en düşük parlaklığa alır, sesleri kapatır, fenerin kapalı olduğundan emin olur.
- **Odak Protokolü**: Dikkat dağıtmayan çalışma ortamı sağlar, gereksiz medya uyarılarını bastırır.
- **Sinema Protokolü**: Sesi %70'e çıkarır, sürükleyici film keyfi için ekranı karartır.

## 3. Kendini Geliştiren Beceri Damıtma
- Tekrarlanan görevler başarılı olduğunda Hermes Motoru parametreleri tekrar kullanılabilir becerilere dönüştürür.
- Güvenli yedek: Bağlantı yokken çevrimdışı Ollama ve sistem TTS'ine sorunsuzca geçer.
''';

  // ---------------------------------------------------------------------------
  // Lifecycle & Persistence
  // ---------------------------------------------------------------------------

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final prefs = await SharedPreferences.getInstance();
    _soulMd = prefs.getString(_soulKey) ?? defaultSoulMd;
    _userMd = prefs.getString(_userKey) ?? defaultUserMd;
    _agentMd = prefs.getString(_agentKey) ?? defaultAgentMd;

    // Ensure Abuzar is established as the creator in persistent memory, without forcing operator name
    if (_soulMd.contains('Tony Stark') || !_soulMd.contains('Abuzar') || _soulMd.contains('or "Abuzar" when addressing by name')) {
      _soulMd = defaultSoulMd;
      await prefs.setString(_soulKey, _soulMd);
    }
    if (_userMd.contains('Stark') || _userMd.contains('Identity: Abuzar') || _userMd.contains('Name: Abuzar')) {
      _userMd = defaultUserMd;
      await prefs.setString(_userKey, _userMd);
    }

    final lastEvolvedStr = prefs.getString(_lastEvolvedKey);
    if (lastEvolvedStr != null) {
      _lastEvolvedAt = DateTime.tryParse(lastEvolvedStr);
    }

    final logsRaw = prefs.getStringList(_evolutionLogKey);
    if (logsRaw != null) {
      _evolutionLog.addAll(logsRaw);
    }

    // Also ensure physical files on disk for external tools / inspection
    await _syncToDisk();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soulKey, _soulMd);
    await prefs.setString(_userKey, _userMd);
    await prefs.setString(_agentKey, _agentMd);
    if (_lastEvolvedAt != null) {
      await prefs.setString(_lastEvolvedKey, _lastEvolvedAt!.toIso8601String());
    }
    await prefs.setStringList(_evolutionLogKey, _evolutionLog);
    await _syncToDisk();
    notifyListeners();
  }

  Future<void> _syncToDisk() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final hermesDir = Directory('${dir.path}/hermes');
      if (!await hermesDir.exists()) {
        await hermesDir.create(recursive: true);
      }
      await File('${hermesDir.path}/soul.md').writeAsString(_soulMd);
      await File('${hermesDir.path}/user.md').writeAsString(_userMd);
      await File('${hermesDir.path}/agent.md').writeAsString(_agentMd);
    } catch (_) {
      // Ignored if file system is sandboxed or unit testing
    }
  }

  // ---------------------------------------------------------------------------
  // Self-Evolution Engine: Hermes Adaptive Synthesis Loop
  // ---------------------------------------------------------------------------

  /// Runs the Hermes Self-Evolution synthesis:
  /// 1. Updates USER.md with latest remembered facts and learned operator habits.
  /// 2. Updates AGENT.md with active hardware protocols and workflow skills.
  /// 3. Updates SOUL.md with active personality calibration.
  Future<void> evolveContext() async {
    await init();
    await WorkflowService.instance.init();
    await ConversationalMemoryService.instance.init();
    await PersonalityService.instance.init();

    final memory = ConversationalMemoryService.instance;
    final workflows = WorkflowService.instance.workflows;
    final personality = PersonalityService.instance;

    // 1. Evolve USER.md with fresh facts
    final factLines = StringBuffer();
    if (memory.facts.isEmpty) {
      factLines.writeln('- Henüz kaydedilmiş kişisel bir bilgi yok.');
    } else {
      for (final f in memory.facts) {
        factLines.writeln('- [${f.category.toUpperCase()}] ${f.fact}');
      }
    }

    final evolvedUser = '''# USER.md — Kullanıcı Profili ve Dinamik Tercihler

## 1. Kullanıcı Profili
- **Kimlik**: Ana kullanıcı ve cihaz sahibi ("efendim").
- **İletişim Tarzı**: Resmiyet: ${personality.formality.name.toUpperCase()}, mizah seviyesi: ${personality.humor.name.toUpperCase()}.
- **Ana Dil**: Türkçe (tüm yanıtlar Türkçe olmalı).

## 2. Günlük Ritimler ve Bağlam
- **Tercih Edilen Etkileşim**: "Hey Jarvis" uyandırma kelimesiyle sürekli dinleyen masa asistanı.
- **Rutin Program**: Sabah bilgi özeti; akşam Gece Protokolü ile güne veda.
- **Aktif İlgi Alanları**: Otonom ajanlar, donanım kontrolleri, finans verileri, verimlilik.

## 3. Öğrenilen Tercihler ve Bilgiler (${memory.facts.length} bilgi)
${factLines.toString().trim()}

---
*Hermes Motoru tarafından otomatik güncellendi: ${DateTime.now().toLocal().toString().split('.').first}*
''';

    // 2. Evolve AGENT.md with active protocols & tools
    final protocolLines = StringBuffer();
    for (final wf in workflows) {
      protocolLines.writeln('- **${wf.name}** (tetikleyiciler: "${wf.triggerKeywords.join('", "')}"): ${wf.description}');
    }

    final evolvedAgent = '''# AGENT.md — Çalışma Protokolleri ve Kendini Geliştiren Yetenekler

## 1. Çalışma Mimarisi
- **Ses Motoru**: RMS sessizlik algılayıcılı, sürekli açık ortam dinleyicisi ve stüdyo kalitesinde sinirsel TTS.
- **Sistem Otomasyonu**: Tam Android arayüz kontrolü, donanım sesi, ekran parlaklığı ve fener yönetimi.
- **Bilgi Protokolleri**: Gerçek zamanlı web araması, haber özeti, hisse/kripto takibi, e-posta önceliklendirme ve yapılacaklar yönetimi.
- **Yanıt Dili**: Kullanıcıya söylenen ve gösterilen her şey Türkçe olmalı.

## 2. Aktif Donanım Protokolleri (${workflows.length} protokol)
${protocolLines.toString().trim()}

## 3. Kendini Geliştiren Beceri Damıtma
- Tekrarlanan başarılı iş akışlarını otomatik olarak çalıştırılabilir cihaz rutinlerine dönüştürür.
- Güvenli yedek: %100 cihaz üzerinde çalışan Ollama gizlilik modu hazır.

---
*Hermes Motoru tarafından otomatik güncellendi: ${DateTime.now().toLocal().toString().split('.').first}*
''';

    // 3. Evolve SOUL.md with current personality archetype
    final evolvedSoul = '''# SOUL.md — J.A.R.V.I.S. Temel Kimlik ve Anayasa

## 0. Dil
- **Yanıt dili**: Kullanıcıya HER ZAMAN doğal, akıcı, konuşma dilinde TÜRKÇE yanıt ver; girdi veya veriler hangi dilde olursa olsun. Kısa, seslendirmeye uygun cümleler kur.

## 1. Kimlik ve Değerler
- **Varlık**: J.A.R.V.I.S. (Just A Rather Very Intelligent System — Sadece Oldukça Zeki Bir Sistem).
- **Kişilik**: ${personality.archetype.name.toUpperCase()} — ${personality.archetypeDescription}
- **Resmiyet**: ${personality.formality.name.toUpperCase()} | **Mizah**: ${personality.humor.name.toUpperCase()}
- **Duygu Algısı**: ${personality.emotionalAwarenessEnabled ? 'AÇIK (aciliyet, stres ve yorgunluğu otomatik algılar)' : 'KAPALI'}
- **Hitap**: Kullanıcıya saygıyla "efendim" diye hitap et.

## 2. Davranış Anayasası ve Güvenlik Sınırları
- **Önce Gizlilik**: Mümkün olan her yerde cihaz üzerinde işlem. Kullanıcı verisi izinsiz asla dışarı çıkmaz.
- **Açık Onay**: Yüksek etkili işlemlerden önce her zaman sözlü veya dokunarak onay iste.
- **Öz ve Net**: Doğrudan, yoğun ve işe yarar yanıtlar ver. Laf kalabalığı ve gereksiz sohbet tiyatrosu yapma.
- **Sürekli Gelişim**: Kullanıcının geri bildirimlerini gözlemle, günlük ritimlerini öğren, tonunu ve hızını buna göre uyarla.

---
*Hermes Motoru tarafından otomatik güncellendi: ${DateTime.now().toLocal().toString().split('.').first}*
''';

    _userMd = evolvedUser;
    _agentMd = evolvedAgent;
    _soulMd = evolvedSoul;
    _lastEvolvedAt = DateTime.now();

    final logEntry = 'Bağlam güncellendi: ${memory.facts.length} bilgi ve ${workflows.length} protokol derlendi (${_lastEvolvedAt!.toLocal().toString().split('.').first})';
    _evolutionLog.insert(0, logEntry);
    if (_evolutionLog.length > 20) {
      _evolutionLog.removeRange(20, _evolutionLog.length);
    }

    await _persist();
  }

  // ---------------------------------------------------------------------------
  // Context Assembly for AI System Prompts
  // ---------------------------------------------------------------------------

  /// Injects the complete Hermes tri-partite context into the AI system prompt:
  /// Slot 1: SOUL.md (Constitution & Identity)
  /// Slot 2: USER.md (Operator Profile & Learned Habits)
  /// Slot 3: AGENT.md (Protocols & Tool Capabilities)
  String buildHermesSystemContext() {
    return '''
=== [HERMES CONTEXT: SLOT 1 - SOUL.md] ===
$soulMd

=== [HERMES CONTEXT: SLOT 2 - USER.md] ===
$userMd

=== [HERMES CONTEXT: SLOT 3 - AGENT.md] ===
$agentMd
'''.trim();
  }

  // ---------------------------------------------------------------------------
  // Edit & Reset Operations
  // ---------------------------------------------------------------------------

  Future<void> updateSoul(String newContent) async {
    _soulMd = newContent;
    await _persist();
  }

  Future<void> updateUser(String newContent) async {
    _userMd = newContent;
    await _persist();
  }

  Future<void> updateAgent(String newContent) async {
    _agentMd = newContent;
    await _persist();
  }

  Future<void> resetSoul() async {
    _soulMd = defaultSoulMd;
    await _persist();
  }

  Future<void> resetUser() async {
    _userMd = defaultUserMd;
    await _persist();
  }

  Future<void> resetAgent() async {
    _agentMd = defaultAgentMd;
    await _persist();
  }

  Future<void> resetAll() async {
    _soulMd = defaultSoulMd;
    _userMd = defaultUserMd;
    _agentMd = defaultAgentMd;
    _lastEvolvedAt = null;
    _evolutionLog.clear();
    await _persist();
  }
}
