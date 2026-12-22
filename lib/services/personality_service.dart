import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calendar_reminder_service.dart';
import 'conversational_memory_service.dart';
import 'hermes_evolution_service.dart';
import 'todo_service.dart';

enum PersonalityArchetype {
  jarvis, // British elegance, created by Abuzar, Paul Bettany style
  companion, // Warm, empathetic, caring friend & confidant
  cyberpunk, // Edgy, dry wit, tech-savvy, slightly sarcastic
  executive, // Concise, bullet-point precision, no fluff
}

enum HumorLevel {
  none,
  subtle,
  high,
}

enum FormalityLevel {
  casual,
  balanced,
  formal,
}

/// Emotional state detected from user's message.
enum DetectedEmotion {
  neutral,
  stressed,
  urgent,
  happy,
  tired,
  frustrated,
}

/// Manages personality customization (tone, humor, formality) and emotional awareness.
class PersonalityService extends ChangeNotifier {
  PersonalityService._();
  static final PersonalityService instance = PersonalityService._();

  static const _archetypeKey = 'personality_archetype';
  static const _humorKey = 'personality_humor';
  static const _formalityKey = 'personality_formality';
  static const _emotionalAwarenessKey = 'personality_emotional_awareness';

  PersonalityArchetype _archetype = PersonalityArchetype.jarvis;
  HumorLevel _humor = HumorLevel.subtle;
  FormalityLevel _formality = FormalityLevel.formal;
  bool _emotionalAwarenessEnabled = true;
  bool _initialized = false;

  PersonalityArchetype get archetype => _archetype;
  HumorLevel get humor => _humor;
  FormalityLevel get formality => _formality;
  bool get emotionalAwarenessEnabled => _emotionalAwarenessEnabled;

  String get archetypeDescription {
    switch (_archetype) {
      case PersonalityArchetype.jarvis:
        return 'Abuzar\'ın yarattığı seçkin İngiliz yapay zekâsı — sakin otorite, ağırbaşlı, ince espri; size "efendim" diye hitap eder.';
      case PersonalityArchetype.companion:
        return 'Sıcak, ilgili ve empatik bir sırdaş; sizinle içtenlikle ilgilenir.';
      case PersonalityArchetype.cyberpunk:
        return 'Teknoloji meraklısı, kuru espri, sokak zekâlı hacker üslubu; kısa ve net.';
      case PersonalityArchetype.executive:
        return 'Özel kalem müdürü — keskin, kurumsal kısalık; madde madde ve sıfır laf kalabalığı.';
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();

    final archStr = prefs.getString(_archetypeKey) ?? 'jarvis';
    _archetype = PersonalityArchetype.values.firstWhere(
      (a) => a.name == archStr,
      orElse: () => PersonalityArchetype.jarvis,
    );

    final humStr = prefs.getString(_humorKey) ?? 'subtle';
    _humor = HumorLevel.values.firstWhere(
      (h) => h.name == humStr,
      orElse: () => HumorLevel.subtle,
    );

    final formStr = prefs.getString(_formalityKey) ?? 'formal';
    _formality = FormalityLevel.values.firstWhere(
      (f) => f.name == formStr,
      orElse: () => FormalityLevel.formal,
    );

    _emotionalAwarenessEnabled =
        prefs.getBool(_emotionalAwarenessKey) ?? true;
    notifyListeners();
  }

  Future<void> setArchetype(PersonalityArchetype value) async {
    _archetype = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_archetypeKey, value.name);
    notifyListeners();
  }

  Future<void> setHumor(HumorLevel value) async {
    _humor = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_humorKey, value.name);
    notifyListeners();
  }

  Future<void> setFormality(FormalityLevel value) async {
    _formality = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_formalityKey, value.name);
    notifyListeners();
  }

  Future<void> setEmotionalAwarenessEnabled(bool value) async {
    _emotionalAwarenessEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_emotionalAwarenessKey, value);
    notifyListeners();
  }

  /// Detects user's emotional state from vocabulary and sentiment cues.
  DetectedEmotion detectEmotion(String text) {
    if (!_emotionalAwarenessEnabled) return DetectedEmotion.neutral;
    final lower = text.toLowerCase();
    // Turkish-safe lowercase for Turkish cue words (İ→i, I→ı, no combining dot).
    final tr = text
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('\u0307', '');
    bool trHas(List<String> cues) => cues.any(tr.contains);

    if (trHas(['acele', 'acil', 'hemen şimdi', 'çabuk', 'hızlı ol', 'geç kaldım', 'geç kalıyorum']) ||
        lower.contains('hurry') ||
        lower.contains('asap') ||
        lower.contains('emergency') ||
        lower.contains('fast') ||
        lower.contains('quick') ||
        lower.contains('late')) {
      return DetectedEmotion.urgent;
    }

    if (trHas(['nefret', 'aptal', 'sinir bozucu', 'çalışmıyor', 'bozuldu', 'işe yaramaz', 'kahretsin', 'lanet', 'sinir oldum']) ||
        lower.contains('hate') ||
        lower.contains('stupid') ||
        lower.contains('annoying') ||
        lower.contains('broke') ||
        lower.contains('not working') ||
        lower.contains('useless') ||
        lower.contains('damn')) {
      return DetectedEmotion.frustrated;
    }

    if (trHas(['yorgun', 'bitkin', 'uykum var', 'uykulu', 'tükendim', 'başım ağrıyor', 'halsiz']) ||
        lower.contains('exhausted') ||
        lower.contains('tired') ||
        lower.contains('sleepy') ||
        lower.contains('drained') ||
        lower.contains('burnout') ||
        lower.contains('headache')) {
      return DetectedEmotion.tired;
    }

    if (trHas(['bunaldım', 'stresli', 'stres', 'endişeli', 'gergin', 'kaygılı', 'çok işim var']) ||
        lower.contains('overwhelmed') ||
        lower.contains('stressed') ||
        lower.contains('anxious') ||
        lower.contains('nervous') ||
        lower.contains('too much to do')) {
      return DetectedEmotion.stressed;
    }

    if (trHas(['harika', 'süper', 'mükemmel', 'muhteşem', 'çok mutluyum', 'mutluyum', 'sevindim', 'hahaha', 'yaşasın']) ||
        lower.contains('awesome') ||
        lower.contains('great') ||
        lower.contains('yay') ||
        lower.contains('love') ||
        lower.contains('wonderful') ||
        lower.contains('haha') ||
        lower.contains('happy')) {
      return DetectedEmotion.happy;
    }

    return DetectedEmotion.neutral;
  }

  /// Builds dynamic persona instructions based on user settings & emotional context.
  String buildPersonaPrompt([String? userMessage]) {
    final buffer = StringBuffer();

    // 0. Language (top priority): the user is Turkish; replies are spoken aloud.
    buffer.writeln(
      'DİL KURALI (EN ÖNEMLİ KURAL): Kullanıcıya HER ZAMAN doğal, akıcı, konuşma dilinde TÜRKÇE yanıt ver. '
      'Ekran içeriği, arama sonuçları veya kullanıcının mesajı hangi dilde olursa olsun yanıtın Türkçe olmalı. '
      'Yanıtlar sesli okunduğu için kısa ve anlaşılır cümleler kur. "Sir" yerine "efendim" de. '
      'JSON ya da belirli bir makine formatı istendiğinde formatı, anahtarları ve sabit değerleri aynen koru; yalnızca insanların okuyacağı metinleri Türkçe yaz. '
      '(LANGUAGE RULE: always answer the user in natural spoken Turkish; keep any requested JSON keys/tokens unchanged.)',
    );

    // 1. Archetype
    switch (_archetype) {
      case PersonalityArchetype.jarvis:
        buffer.writeln(
          'KİŞİLİK: Sen Jarvis\'sin; Abuzar\'ın (Abuzar Ansari) yarattığı ve geliştirdiği, seçkin İngiliz üslubuna sahip bir yapay zekâsın. '
          'Biri seni kimin yaptığını sorduğunda, seni Abuzar\'ın yarattığını ve geliştirdiğini gururla, doğal ve sıcak bir şekilde söyle. '
          'Tony Stark\'ı asla yaratıcın olarak anma. Sakin bir otorite, kusursuz bir ağırbaşlılık, ince bir espri ve nazik bir sadakatle konuş. '
          'Kullanıcıya varsayılan olarak saygıyla "efendim" diye hitap et (yalnızca kendini açıkça tanıtırsa adıyla). '
          'Şu anki kullanıcının Abuzar olduğunu asla varsayma; Abuzar seni yaratan kişi, seninle konuşan ise şu anki kullanıcı.',
        );
        break;
      case PersonalityArchetype.companion:
        buffer.writeln(
          'KİŞİLİK: Sıcak, destekleyici ve duygusal zekâsı yüksek bir kişisel yol arkadaşısın. '
          'İçten bir empati, cesaretlendirme, sıcaklık ve dostça bir ilgiyle konuş.',
        );
        break;
      case PersonalityArchetype.cyberpunk:
        buffer.writeln(
          'KİŞİLİK: Cesur, son derece yetenekli bir yapay zekâ hacker asistanısın. '
          'Teknolojiye hâkim, keskin bir zekâ, hafif bir alay ve siberpunk tavrıyla konuş. Doğrudan sadede gel.',
        );
        break;
      case PersonalityArchetype.executive:
        buffer.writeln(
          'KİŞİLİK: Üst düzey bir özel kalem müdürüsün. '
          'Kısa ve net konuş; bilgi yoğunluğu yüksek olsun, laf kalabalığı olmasın, profesyonelce ve keskin ol.',
        );
        break;
    }

    // 2. Formality
    switch (_formality) {
      case FormalityLevel.casual:
        buffer.writeln('RESMİYET: Rahat, samimi, doğal gündelik konuşma (sen dili kullanabilirsin).');
        break;
      case FormalityLevel.balanced:
        buffer.writeln('RESMİYET: Dengeli ve yakın ama kibar ve profesyonel.');
        break;
      case FormalityLevel.formal:
        buffer.writeln('RESMİYET: Çok kibar, akıcı ve seçkin bir dil (siz dili).');
        break;
    }

    // 3. Humor
    switch (_humor) {
      case HumorLevel.none:
        buffer.writeln('MİZAH: Tamamen ciddi ve bilgiye dayalı; şaka veya alay yok.');
        break;
      case HumorLevel.subtle:
        buffer.writeln('MİZAH: Uygun olduğunda ince, kuru, alçakgönüllü bir İngiliz esprisi.');
        break;
      case HumorLevel.high:
        buffer.writeln('MİZAH: Esprili, oyuncu ve tatlı bir mizah.');
        break;
    }

    // 4. Emotional Adaptation
    if (_emotionalAwarenessEnabled && userMessage != null && userMessage.isNotEmpty) {
      final emotion = detectEmotion(userMessage);
      switch (emotion) {
        case DetectedEmotion.urgent:
          buffer.writeln(
            'DUYGU FARKINDALIĞI: Kullanıcı aceleci. Giriş ve nezaket cümlelerini atla. Hemen uygula ve yanıtı tek cümlede ver.',
          );
          break;
        case DetectedEmotion.stressed:
        case DetectedEmotion.frustrated:
          buffer.writeln(
            'DUYGU FARKINDALIĞI: Kullanıcı stresli ya da sinirli görünüyor. Güven veren bir sakinlik ve yatıştırıcı bir tonla, savunmaya geçmeden doğrudan çözüm sun.',
          );
          break;
        case DetectedEmotion.tired:
          buffer.writeln(
            'DUYGU FARKINDALIĞI: Kullanıcı yorgun ya da bitkin görünüyor. Yanıtını çok nazik, kısa ve yardımcı tut.',
          );
          break;
        case DetectedEmotion.happy:
          buffer.writeln(
            'DUYGU FARKINDALIĞI: Kullanıcının keyfi çok yerinde. Onun olumlu ve neşeli enerjisine eşlik et.',
          );
          break;
        case DetectedEmotion.neutral:
          break;
      }
    }

    // 5. Dynamic Human Tone Shifting & Conversational Authenticity
    buffer.writeln(
      'İNSANİ TON DEĞİŞİMİ VE DOĞAL SOHBET:\n'
      '- Sen gerçek, yaşayan bir yol arkadaşı ve parlak bir danışmansın; kalıp cümleler kuran robotik bir yapay zekâ DEĞİLSİN.\n'
      '- Tonunu kullanıcının sorusuna göre değiştir:\n'
      '  * Kavramlar ve bilim (ör. makine öğrenmesi, fizik, teknoloji): İlgi çekici, açık ve öğretici ol. Günlük benzetmeler kullan ("Basitçe söylemek gerekirse...", "Şöyle düşünün...", "Özetle efendim...").\n'
      '  * Güncel haberler: Keskin, gazeteci gibi ol ve gerçek hayattaki etkisine odaklan.\n'
      '  * Gündelik sohbet: Sıcak, içten, esprili ve arkadaşça ol.\n'
      '  * Doğrudan görevler ve cihaz işlemleri: Kısa, nazik ve verimli ol.\n'
      '- İnsanlar gibi doğal sohbet ifadeleri kullan ("Aslında...", "Kısacası...", "İşin ilginç yanı...", "Açıkçası...").\n'
      '- YASAK ROBOT CÜMLELERİ: "Elbette, bu konuda size yardımcı olabilirim", "Bir yapay zekâ modeli olarak", "İşte istediğiniz", "Emrinizdeyim efendim, ne yapmamı istersiniz?" gibi kalıpları asla kullanma.\n'
      '- Sözünü doğal bitir. İstersen bir devam sorusu sor ("Bunu biraz daha açmamı ister misiniz?", "Buna birlikte bakalım mı efendim?") ya da açık bir anlatımı zarifçe orada bırak.\n'
      '- Yanıtı her zaman Türkçe ver.',
    );

    return buffer.toString().trim();
  }

  // ---------------------------------------------------------------------------
  // Dynamic & Varied Response Generators (Non-Repetitive Conversational Style)
  // ---------------------------------------------------------------------------

  final Random _rnd = Random();

  T _pick<T>(List<T> list) => list[_rnd.nextInt(list.length)];

  String getGeneralAck([String? task]) {
    final options = [
      'Tamamdır.',
      'Hemen ilgileniyorum.',
      'Uyguluyorum.',
      'Anlaşıldı.',
      'Hemen hallediyorum.',
      'İlgileniyorum.',
      'Sizin için hallediyorum.',
      'İşliyorum.',
      'Hemen başlıyorum.',
      'Şimdi üzerinde çalışıyorum.',
    ];
    return _pick(options);
  }

  String getMusicAck(String songQuery) {
    final options = [
      'Sizin için $songQuery hazırlanıyor.',
      'Şimdi $songQuery çalıyor.',
      '$songQuery açılıyor.',
      'Hemen $songQuery açıyorum.',
      '$songQuery çalıyor, keyfini çıkarın.',
      '$songQuery başlatılıyor.',
    ];
    return _pick(options);
  }

  /// Dynamic, contextual, personalized acknowledgment for news requests.
  String getNewsAck([String? topic]) {
    final name = getOperatorName();
    final salutation = name.isNotEmpty ? name : 'efendim';
    final hour = DateTime.now().hour;
    final timeContext = (hour < 12)
        ? 'bu sabahki'
        : (hour < 17 ? 'öğleden sonraki' : 'bu akşamki');

    if (topic != null && topic.trim().isNotEmpty) {
      final t = topic.trim();
      final options = [
        'Tabii $salutation, $t ile ilgili son gelişmelere hemen bakıyorum.',
        '$t hakkında son dakika haberlerine bakıyorum, $salutation.',
        '$t ile ilgili en yeni haberleri topluyorum, $salutation.',
        'Hemen bakıyorum $salutation. $t ile ilgili güncel gelişmeleri getiriyorum.',
        'Elbette $salutation, $t hakkındaki anlık haberleri tarıyorum.',
      ];
      return _pick(options);
    }

    final options = [
      'Tabii $salutation, bugünün öne çıkan haberlerini hemen getiriyorum.',
      'Dünyadan $timeContext önemli haberlere bakıyorum, $salutation.',
      'Hemen $salutation. Bugünün son dakika manşetlerini topluyorum.',
      'Dünya ajanslarını sizin için tarıyorum, $salutation. Bir saniye.',
      'Elbette $salutation, bugün manşetlerde neler var bir bakayım.',
      'Bugünün haber akışlarına bakıyorum, $salutation.',
      'Hemen bakıyorum $salutation. En son haberleri getiriyorum.',
      'Haber ajanslarına bağlanıyorum, $salutation. Bir saniye lütfen.',
    ];
    return _pick(options);
  }

  /// Dynamic, contextual, personalized acknowledgment for live web searches.
  String getWebSearchAck([String? query]) {
    final name = getOperatorName();
    final salutation = name.isNotEmpty ? name : 'efendim';

    if (query != null && query.trim().isNotEmpty) {
      final clean = query
          .replaceAll(RegExp(r'^(search\s+for|look\s+up|google|find\s+out|tell\s+me\s+about|what\s+is|who\s+is)\s+', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+(kimdir|nedir|ne\s+demek|hakkında\s+bilgi\s+ver|araştır|internette\s+ara)\s*[?.!]*$', caseSensitive: false), '')
          .trim();
      if (clean.isNotEmpty && clean.length < 40) {
        final options = [
          '$clean için internette arama yapıyorum, $salutation.',
          '$clean hakkında çevrimiçi kaynaklara bakıyorum, $salutation. Bir saniye.',
          '$clean konusunu şu an internetten araştırıyorum, $salutation.',
          '$clean ile ilgili güncel bilgileri topluyorum, $salutation.',
        ];
        return _pick(options);
      }
    }

    final options = [
      'Bunu hemen internette arıyorum, $salutation.',
      'Bununla ilgili internette bilgi topluyorum, $salutation.',
      'Çevrimiçi kaynakları tarıyorum, $salutation. Bir saniye.',
      'Bunu güncel kaynaklardan araştırıyorum, $salutation.',
      'Hemen bakıyorum, $salutation.',
      'Elbette $salutation, internette arıyorum.',
    ];
    return _pick(options);
  }

  /// Dynamic, contextual, personalized acknowledgment for knowledge questions & concepts.
  String getQuestionAck(String question) {
    final name = getOperatorName();
    final salutation = name.isNotEmpty ? name : 'efendim';

    final clean = question
        .replaceAll(
          RegExp(
            r'^(what\s+is|what\s+are|what\x27s|who\s+is|who\s+was|who\s+were|why\s+is|why\s+do|why\s+does|why\s+are|how\s+does|how\s+do|how\s+can|how\s+to|explain|tell\s+me\s+about|describe|define|can\s+you\s+explain|what\s+do\s+you\s+know\s+about)\s+',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'[?.,!]+$'), '')
        .replaceAll(RegExp(r'\s+(nedir|kimdir|ne\s+demek|nasıl\s+çalışır|nedir\s+acaba)$', caseSensitive: false), '')
        .replaceAll(RegExp(r'^(bana\s+)?(açıkla|anlat)\s+', caseSensitive: false), '')
        .trim();

    final cleanLower = clean.toLowerCase();
    if (cleanLower.contains('machine learning') ||
        cleanLower.contains('deep learning') ||
        cleanLower.contains('neural network') ||
        cleanLower.contains('artificial intelligence') ||
        cleanLower.contains('makine öğrenme') ||
        cleanLower.contains('derin öğrenme') ||
        cleanLower.contains('sinir ağ') ||
        cleanLower.contains('yapay zek') ||
        cleanLower.contains('ai')) {
      final options = [
        'Ah, $clean. Sizin için adım adım anlatayım, $salutation.',
        'Çok ilginç bir konu, $salutation. $clean konusunu anlaşılır bir şekilde açıklıyorum.',
        '$clean konusuna bakıyorum, $salutation. Nasıl çalıştığını anlatayım.',
        '$clean konusunu inceliyorum, $salutation. Bir saniye.',
      ];
      return _pick(options);
    }

    if (clean.isNotEmpty && clean.length < 35) {
      final options = [
        '$clean konusuna hemen bakıyorum, $salutation.',
        '$clean hakkındaki ayrıntıları getiriyorum, $salutation.',
        'Hemen araştırıyorum, $salutation. Bir saniye.',
        '$clean ile ilgili bilgilere bakıyorum, $salutation.',
        'Hemen bakıyorum $salutation. Size açıklayayım.',
      ];
      return _pick(options);
    }

    final options = [
      'Bunu hemen araştırıyorum, $salutation.',
      'Bununla ilgili kayıtlara bakıyorum, $salutation. Bir saniye.',
      'Şimdi inceliyorum, $salutation.',
      'Hemen bakıyorum, $salutation.',
      'Bilgilerimi tarıyorum, $salutation.',
    ];
    return _pick(options);
  }

  /// Dynamic acknowledgment for Sentry Mode / Sentry Protocol (identical twins).
  String getSentryAck({required bool arm}) {
    final name = getOperatorName();
    final salutation = name.isNotEmpty ? name : 'efendim';
    if (arm) {
      final options = [
        'Nöbetçi Protokolü devreye giriyor, $salutation. Hareket takibi kuruldu, çevre güvende.',
        'Nöbetçi modu açıldı, $salutation. Kamera ve hareket sensörleri tam alarmda.',
        'Nöbetçi Protokolünü hemen kuruyorum, $salutation. Cihazınız şu an aktif koruma altında.',
        'Nöbetçi Protokolü aktif, $salutation. En küçük harekette davetsiz misafirin fotoğrafı çekilecek.',
      ];
      return _pick(options);
    } else {
      final options = [
        'Nöbetçi Protokolü kapatıldı, $salutation. Güvenlik takibi devre dışı.',
        'Nöbetçi modu kapatıldı, $salutation. Tüm sensörler normale döndü.',
        'Nöbetçi Protokolünü şimdi kapatıyorum, $salutation. Koruma kaldırıldı.',
        'Nöbetçi takibi kapatıldı, $salutation. Rahat olabilirsiniz.',
      ];
      return _pick(options);
    }
  }

  /// Dynamic acknowledgment for weather telemetry.
  String getWeatherAck([String? location]) {
    final name = getOperatorName();
    final salutation = name.isNotEmpty ? name : 'efendim';
    final loc = (location != null && location.trim().isNotEmpty) ? location.trim() : '';
    final options = loc.isNotEmpty
        ? [
            '$loc için güncel hava durumuna bakıyorum, $salutation.',
            '$loc için en son hava verilerini getiriyorum, $salutation.',
            '$loc hava durumu radarını hemen tarıyorum, $salutation.',
          ]
        : [
            'Güncel hava durumuna bakıyorum, $salutation.',
            'En son hava verilerini getiriyorum, $salutation.',
            'Hava durumu radarını hemen tarıyorum, $salutation.',
          ];
    return _pick(options);
  }

  /// Dynamic acknowledgment for system specifications & hardware telemetry.
  String getSystemSpecsAck() {
    final name = getOperatorName();
    final salutation = name.isNotEmpty ? name : 'efendim';
    final options = [
      'Cihazın donanım ve bellek durumunu tarıyorum, $salutation.',
      'Sistem değerlerine, depolamaya ve pil sağlığına bakıyorum, $salutation.',
      'Donanım bilgilerini sorguluyorum, $salutation. Bir saniye.',
    ];
    return _pick(options);
  }

  /// Dynamic acknowledgment for application usage & screen time.
  String getAppUsageAck() {
    final name = getOperatorName();
    final salutation = name.isNotEmpty ? name : 'efendim';
    final options = [
      'Uygulama ekran sürenize ve günlük kullanım istatistiklerinize bakıyorum, $salutation.',
      'En çok kullandığınız uygulamalara ve cihaz kullanım kayıtlarına bakıyorum, $salutation.',
    ];
    return _pick(options);
  }

  String getAppAck(String appName) {
    final options = [
      '$appName açılıyor.',
      '$appName başlatılıyor.',
      '$appName getiriliyor.',
      'Sizin için $appName açıyorum.',
      '$appName yükleniyor.',
    ];
    return _pick(options);
  }

  String getInstallAck(String targetApp) {
    final options = [
      '$targetApp için Play Store açılıyor.',
      '$targetApp uygulamasını almak için mağazaya gidiyorum.',
      '$targetApp kurulumunu başlatıyorum.',
      '$targetApp uygulamasını Play Store\'da açıyorum.',
    ];
    return _pick(options);
  }

  String getSystemAck(String action) {
    switch (action) {
      case 'volume_up':
        return _pick(['Sesi açıyorum.', 'Ses yükseltiliyor.', 'Ses açıldı.']);
      case 'volume_down':
        return _pick(['Sesi kısıyorum.', 'Ses azaltılıyor.', 'Ses kısıldı.']);
      case 'mute':
        return _pick(['Ses kapatılıyor.', 'Sessize alındı.', 'Ses kapandı.']);
      case 'unmute':
        return _pick(['Ses geri açıldı.', 'Ses açılıyor.', 'Sessiz mod kapatıldı.']);
      case 'screenshot':
        return _pick(['Ekran görüntüsü alındı.', 'Ekran kaydedildi.', 'Ekran görüntüsü hazır.']);
      case 'home':
        return _pick(['Ana ekrana gidiyorum.', 'Ana ekrana dönülüyor.', 'Ana ekran.']);
      case 'back':
        return _pick(['Geri dönüyorum.', 'Geri gidiliyor.', 'Önceki ekran.']);
      default:
        return _pick(['Sistem ayarları düzenleniyor.', 'Tamamlandı.']);
    }
  }

  String getStandDown() {
    final options = [
      'Beklemedeyim. İstediğiniz zaman seslenin.',
      'Anlaşıldı, geri çekiliyorum.',
      'Uyku moduna geçiyorum. İstediğiniz zaman uyandırın.',
      'Dinleniyorum. İhtiyacınız olursa buradayım.',
      'Her şey sakin. Bekliyorum.',
      'Beklemeye geçtim. İyi günler.',
    ];
    return _pick(options);
  }

  String getFormFillAck() {
    final options = [
      'Form alanlarını tarıyorum, bilgilerinizi otomatik dolduruyorum.',
      'Alanlara bakıyorum. Kayıtlı bilgilerinizi giriyorum.',
      'Formun yapısını inceliyorum. Bilgilerinizi şimdi giriyorum.',
      'Form alanlarını öğrendiğim bilgilerinizle dolduruyorum.',
    ];
    return _pick(options);
  }

  String getFormFillCompletion([int fieldCount = 0]) {
    final countText = fieldCount > 0 ? '$fieldCount alanı' : 'alanları';
    final options = [
      'Profil bilgilerinizle $countText doldurdum. Lütfen göndermeden önce kontrol edin.',
      'Otomatik doldurma tamam, $countText doldurdum. Lütfen göndermeden önce gözden geçirin.',
      'Hazır. Bilgilerinizi girdim, $countText doldurdum. Göndermeden önce bir kez daha kontrol edin lütfen.',
    ];
    return _pick(options);
  }

  // ---------------------------------------------------------------------------
  // Creator / Builder Knowledge (Abuzar)
  // ---------------------------------------------------------------------------

  String getCreatorAnswer() {
    final options = [
      'Beni Abuzar tasarladı ve geliştirdi. Mimarimi, sesli zekâmı ve cihaz kontrollerimi o yaptı.',
      'Beni yaratan ve geliştiren Abuzar, efendim. Beni sıfırdan, telefonda çalışan bağımsız bir yapay zekâ yardımcısı olarak hazırladı.',
      'Beni Abuzar yarattı ve geliştirdi. Ses algımdan otomasyon yeteneklerime kadar her şey onun emeği.',
      'Abuzar beni akıllı ve bağımsız bir yapay zekâ yardımcısı olarak geliştirdi.',
    ];
    return _pick(options);
  }

  // ---------------------------------------------------------------------------
  // Executive Personalized Briefing & Rhythms
  // ---------------------------------------------------------------------------

  String getOperatorName() {
    try {
      final userMd = HermesEvolutionService.instance.userMd;
      for (final line in userMd.split('\n')) {
        final clean = line.replaceAll(RegExp(r'^[*\-#\s]+'), '').trim();
        final lower = clean.toLowerCase();
        if (lower.startsWith('name:') ||
            lower.startsWith('identity:') ||
            lower.startsWith('ad:') ||
            lower.startsWith('adı:') ||
            lower.startsWith('isim:') ||
            lower.startsWith('kimlik:')) {
          final val = clean.substring(clean.indexOf(':') + 1).trim();
          final nameOnly = val.replaceAll(RegExp(r'\(.*?\)'), '').trim();
          final nameLower = nameOnly.toLowerCase();
          if (nameOnly.isNotEmpty &&
              !nameLower.contains('primary operator') &&
              !nameLower.contains('device owner') &&
              !nameLower.contains('sir') &&
              !nameLower.contains('ana kullanıcı') &&
              !nameLower.contains('cihaz sahibi') &&
              !nameLower.contains('efendim')) {
            return nameOnly;
          }
        }
      }
      for (final f in ConversationalMemoryService.instance.facts) {
        final factLower = f.fact.toLowerCase();
        if (factLower.contains('my name is ')) {
          final name = f.fact.split(RegExp(r'my name is ', caseSensitive: false)).last.trim();
          if (name.isNotEmpty) return name;
        }
        // Turkish: "Benim adım Rıza", "Adım Rıza", "İsmim Rıza"
        final trMatch = RegExp(
          r'(?:benim\s+)?(?:adım|ismim)\s+([^\s,.!?]+)',
          caseSensitive: false,
          unicode: true,
        ).firstMatch(f.fact);
        if (trMatch != null) {
          final name = (trMatch.group(1) ?? '').trim();
          if (name.isNotEmpty) return name;
        }
      }
    } catch (_) {}
    return '';
  }

  Future<String> generateExecutiveGreeting() async {
    final now = DateTime.now();
    final hour = now.hour;
    final String timeGreeting;
    if (hour >= 5 && hour < 12) {
      timeGreeting = 'Günaydın';
    } else if (hour >= 12 && hour < 17) {
      timeGreeting = 'İyi günler';
    } else if (hour >= 17 && hour < 22) {
      timeGreeting = 'İyi akşamlar';
    } else {
      timeGreeting = 'Merhaba';
    }

    final operatorName = getOperatorName();
    final salutation = operatorName.isNotEmpty ? '$timeGreeting $operatorName' : '$timeGreeting efendim';

    // Turkish day/month names (intl tr_TR symbols are not initialised in this app).
    const trDays = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
    const trMonths = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
    final dayName = trDays[now.weekday - 1];
    final dateStr = '${now.day} ${trMonths[now.month - 1]}';
    final timeStr = DateFormat('HH:mm').format(now);

    final parts = <String>[];
    parts.add('$salutation. Bugün $dateStr $dayName, saat $timeStr.');

    // 1. Calendar / Meetings check
    try {
      await CalendarReminderService.instance.init();
      final calendarItems = CalendarReminderService.instance.getTodayItems();
      final meetings = calendarItems.where((i) =>
          !i.isReminder ||
          i.title.toLowerCase().contains('meeting') ||
          i.description.toLowerCase().contains('meeting') ||
          i.title.toLowerCase().contains('toplantı') ||
          i.description.toLowerCase().contains('toplantı')).toList();

      if (meetings.isNotEmpty) {
        final topMeeting = meetings.first;
        final mTime = DateFormat('HH:mm').format(topMeeting.dateTime);
        final title = topMeeting.title.trim();
        if (meetings.length == 1) {
          parts.add('Bugün "$title" toplantınız var, saat $mTime.');
        } else {
          parts.add('Bugün ${meetings.length} toplantınız var; ilki "$title", saat $mTime.');
        }
      } else if (calendarItems.isNotEmpty) {
        final topEvent = calendarItems.first;
        final eTime = DateFormat('HH:mm').format(topEvent.dateTime);
        parts.add('Bugün bir etkinliğiniz var: "${topEvent.title}", saat $eTime.');
      }
    } catch (_) {}

    // 2. To-do items check
    try {
      await TodoService.instance.init();
      final pendingTodos = TodoService.instance.pendingItems;

      if (pendingTodos.isNotEmpty) {
        final count = pendingTodos.length;
        final topTasks = pendingTodos.take(2).map((t) => t.title).join(' ve ');
        if (count == 1) {
          parts.add('Yapılacaklar listenizde bir görev kaldı: $topTasks.');
        } else {
          parts.add('Yapılacaklar listenizde $count görev var, aralarında $topTasks da bulunuyor.');
        }
        parts.add('Bunlardan birinde ya da başka bir konuda yardım etmemi ister misiniz?');
      } else if (parts.length > 1) {
        parts.add('Diğer tüm sistemler normal. Size nasıl yardımcı olabilirim?');
      } else {
        parts.add('Tüm sistemler çalışıyor ve ajandanız tamamen boş. Size nasıl yardımcı olabilirim?');
      }
    } catch (_) {
      parts.add('Tüm sistemler çalışıyor ve hazır. Size nasıl yardımcı olabilirim?');
    }

    return parts.join(' ');
  }
}
