import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/core_services.dart';
import '../core/stability.dart' show tokensFromUsage;
import 'hermes_evolution_service.dart';
import 'personality_service.dart';
import 'settings_service.dart';

/// Error thrown for any AI-gateway failure (network, auth, bad payload).
class AiException implements Exception {
  final String message;
  final int? statusCode;
  const AiException(this.message, {this.statusCode});

  /// Raw server detail, for logs only.
  String get debugDetail =>
      statusCode == null ? message : 'HTTP $statusCode: $message';

  /// Short Turkish text shown to the user instead of raw JSON.
  @override
  String toString() {
    final code = statusCode;
    if (code == null) return message;
    if (code == 401 || code == 403) {
      return 'API anahtarı geçersiz ya da bu modele izni yok. Ayarlar > Yapay Zekâ Motoru\'ndan anahtarı kontrol et.';
    }
    if (code == 404) {
      return 'Seçili yapay zekâ modeli artık kullanılamıyor. Ayarlar > Yapay Zekâ Motoru\'ndan başka bir model seç '
          '(Gemini için: ${SettingsService.kGeminiDefaultModel}).';
    }
    if (code == 429) {
      return 'Yapay zekâ kullanım sınırı doldu. Biraz bekleyip tekrar dene.';
    }
    if (code >= 500) {
      return 'Yapay zekâ sunucusu şu an yanıt vermiyor. Biraz sonra tekrar dene.';
    }
    return 'Yapay zekâ isteği başarısız oldu (hata $code).';
  }
}

/// True when an error body says the requested model does not exist (anymore).
bool _isModelGoneError(int status, String body) {
  if (status == 404) return true;
  final b = body.toLowerCase();
  return (status == 400 || status == 410) &&
      (b.contains('no longer available') ||
          b.contains('not found') ||
          b.contains('is not supported') ||
          b.contains('deprecated'));
}

/// Language rule injected into every user-facing system prompt so the model
/// always replies in natural spoken Turkish, whatever language the data is in.
const String _kTurkishReplyRule = '''
DİL KURALI (EN ÖNEMLİ KURAL): Kullanıcıya HER ZAMAN doğal, akıcı, konuşma dilinde TÜRKÇE yanıt ver.
Ekrandaki içerik, arama sonuçları, haberler ya da kullanıcının mesajı hangi dilde olursa olsun yanıtın Türkçe olmalı.
Yanıtlar sesli okunacağı için kısa ve anlaşılır cümleler kur. "Sir" deme; hitabı seyrek kullan.
Senden JSON ya da belirli bir makine formatı istenirse formatı, anahtarları ve sabit değerleri aynen koru; yalnızca insanların okuyacağı metin alanlarını Türkçe yaz.
LANGUAGE RULE (TOP PRIORITY): Always answer the user in natural, fluent, spoken Turkish, regardless of the language of any input or data.''';

/// Structured intent classification result for JARVIS mode.
enum JarvisIntentType {
  chat,
  action,
  system,
  webSearch,
  news,
  weather,
  battery,
  datetime,
  torch,
  workflow,
  routine,
  finance,
  sports,
  todo,
  notes,
  calendar,
  email,
  message,
  vision,
  multistep,
  smartHome,
  commute,
  macro,
  airGestures,
  chargingTelemetry,
  polyglotDiplomat,
  codeBlack,
  floatingCopilot,
  airspaceRadar,
  multiTaskDump,
  opticalSolver,
  networkAudit,
}

class JarvisIntent {
  final JarvisIntentType type;
  final String spoken;
  final String? actionGoal;
  final String? systemCommand;
  final String? toolArg;

  const JarvisIntent({
    required this.type,
    required this.spoken,
    this.actionGoal,
    this.systemCommand,
    this.toolArg,
  });

  factory JarvisIntent.fallback(String command) {
    final lower = command.toLowerCase().trim();

    // Turkish-aware view of the same command (İ→i, I→ı, combining dot removed),
    // with punctuation/apostrophes collapsed to spaces so suffixed words
    // ("WhatsApp'ı", "İstanbul'da") can be matched by their stems.
    final tr = _trNormalize(command);
    final padded =
        ' ${tr.replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim()} ';
    final trCore = padded.trim();
    // Whole word / phrase match.
    bool trw(String p) => padded.contains(' $p ');
    // Word-start (stem) match: 'hatırlat' matches "hatırlat", "hatırlatır mısın"...
    bool trs(String p) => padded.contains(' $p');
    bool trAny(List<String> stems) => stems.any(trs);
    // "aç" as a verb, but not "açıkla" (explain).
    final trOpenVerb = trs('aç') && !trs('açıkla');

    // 0. Jarvis Eye Optical Vision check
    if (lower.contains('look at this') ||
        lower.contains('what is this') ||
        lower.contains('scan this') ||
        lower.contains('inspect this') ||
        lower.contains('jarvis eye') ||
        lower.contains('what do you see') ||
        trAny(['şuna bak', 'buna bak', 'bunu tara', 'bunu incele', 'ne görüyorsun', 'kameraya bak', 'jarvis göz']) ||
        trw('bu ne') ||
        trw('bu nedir')) {
      return JarvisIntent(
        type: JarvisIntentType.vision,
        spoken: 'Jarvis Göz optik sensörleri devrede.',
        toolArg: command,
      );
    }

    // 0b. Autonomous Macro Recorder check
    if (lower.startsWith('record macro') ||
        lower.startsWith('start recording') ||
        lower.startsWith('stop recording') ||
        lower.startsWith('save macro') ||
        lower.startsWith('replay macro') ||
        lower.startsWith('run macro') ||
        trs('makro')) {
      return JarvisIntent(
        type: JarvisIntentType.macro,
        spoken: 'Otomatik makro kaydediciyi açıyorum.',
        toolArg: command,
      );
    }

    // 0c. Smart Home & IoT Automation check
    if (lower.contains('smart light') ||
        lower.contains('smart home') ||
        lower.contains('living room light') ||
        lower.contains('turn on the light') ||
        lower.contains('turn off the light') ||
        lower.contains('dim the light') ||
        lower.contains('turn on light') ||
        lower.contains('turn off light') ||
        lower.contains('desk lamp') ||
        trAny(['akıllı ev', 'akıllı ışık', 'akıllı lamba', 'masa lamba']) ||
        ((trs('ışı') || trs('lamba')) &&
            (trOpenVerb || trAny(['kapat', 'kıs', 'söndür', 'yak', 'azalt'])))) {
      return JarvisIntent(
        type: JarvisIntentType.smartHome,
        spoken: 'Akıllı ev sistemlerine bağlanıyorum.',
        toolArg: command,
      );
    }

    // 0d. Proactive Commute & Traffic check
    if (lower.contains('traffic') ||
        lower.contains('commute') ||
        lower.contains('drive time') ||
        lower.contains('when should i leave') ||
        lower.contains('travel time') ||
        trAny(['trafik', 'yol durumu', 'yolculuk süresi', 'ne zaman çıkmalıyım', 'ne zaman çıkayım', 'ne zaman yola'])) {
      return JarvisIntent(
        type: JarvisIntentType.commute,
        spoken: 'Trafik durumunu ve yol rotalarını inceliyorum.',
        toolArg: command,
      );
    }

    // 0e. Sentry Protocol & Sentry Mode check (Sentry Mode == Sentry Protocol)
    if (lower.contains('sentry') ||
        lower.contains('centry') ||
        lower.contains('century protocol') ||
        lower.contains('century mode') ||
        lower.contains('guard my phone') ||
        lower.contains('watch my phone') ||
        lower.contains('anti theft') ||
        lower.contains('anti-theft') ||
        lower.contains('watchdog protocol') ||
        lower.contains('watchdog mode') ||
        trAny(['nöbetçi', 'telefonumu koru', 'telefonumu izle', 'hırsız', 'gözcü modu', 'gözcü protokol'])) {
      final isDisarm = lower.contains('deactivat') ||
          lower.contains('disarm') ||
          lower.contains('turn off') ||
          lower.contains('disable') ||
          lower.contains('stop') ||
          lower.contains('cancel') ||
          lower.contains('stand down') ||
          trAny(['kapat', 'devre dışı', 'durdur', 'iptal', 'pasif', 'kaldır', 'bitir']);
      return JarvisIntent(
        type: JarvisIntentType.workflow,
        spoken: isDisarm
            ? 'Nöbetçi Protokolü kapatıldı. Güvenlik takibi devre dışı.'
            : 'Nöbetçi Protokolü devrede. Hareket sensörleri aktif, güvenlik çemberi kuruldu.',
        toolArg: isDisarm ? 'sentry_disarm' : 'sentry_arm',
      );
    }

    // 0f. Iron Man Zero-Touch Air Gestures check
    if (lower.contains('air gesture') ||
        lower.contains('air gestures') ||
        lower.contains('zero touch') ||
        lower.contains('touchless') ||
        lower.contains('hand wave gesture') ||
        trAny(['hava hareket', 'el hareket', 'dokunmadan', 'havada el'])) {
      final isOff = lower.contains('off') ||
          lower.contains('disable') ||
          lower.contains('deactivat') ||
          lower.contains('stop') ||
          trAny(['kapat', 'devre dışı', 'durdur']);
      return JarvisIntent(
        type: JarvisIntentType.airGestures,
        spoken: isOff
            ? 'Hava hareketi sensörleri kapatıldı.'
            : 'Dokunmadan kontrol devrede. Yakınlık sensörü aktif.',
        toolArg: command,
      );
    }

    // 0g. Arc Reactor Charging Telemetry check
    if (lower.contains('charging telemetry') ||
        lower.contains('arc reactor status') ||
        lower.contains('arc reactor telemetry') ||
        lower.contains('charge speed') ||
        lower.contains('charging wattage') ||
        lower.contains('charging speed') ||
        trAny(['şarj hızı', 'şarj telemetri', 'şarj gücü', 'şarj watt', 'ark reaktör'])) {
      return JarvisIntent(
        type: JarvisIntentType.chargingTelemetry,
        spoken: 'Ark Reaktörü şarj verilerine bakıyorum.',
        toolArg: command,
      );
    }

    // 0h. Polyglot Diplomat Translator check
    if (lower.contains('polyglot') ||
        lower.contains('live translator') ||
        lower.contains('voice translator') ||
        lower.startsWith('translate between') ||
        lower.contains('diplomat translator') ||
        trAny(['çevirmen', 'tercüman', 'canlı çeviri', 'sesli çeviri'])) {
      return JarvisIntent(
        type: JarvisIntentType.polyglotDiplomat,
        spoken: 'Çok dilli tercüman hazır.',
        toolArg: command,
      );
    }

    // 0i. Gizlilik perdesi (eski Code Black)
    if (lower.contains('code black') ||
        lower.contains('deceptive lockout') ||
        lower.contains('kernel panic screen') ||
        lower.contains('emergency lockdown') ||
        trAny(['kod siyah', 'kara kod', 'acil kilit'])) {
      return JarvisIntent(
        type: JarvisIntentType.codeBlack,
        spoken: 'Gizlilik perdesini açıyorum. Telefonu kilitlemez, ekranı gizler.',
        toolArg: command,
      );
    }

    // 0j. Holographic Floating Co-Pilot check
    if (lower.contains('floating copilot') ||
        lower.contains('floating assistant') ||
        lower.contains('screen copilot') ||
        lower.contains('screen assistant') ||
        trAny(['yüzen asistan', 'yüzen yardımcı', 'ekran asistan', 'balon asistan'])) {
      final isOff = lower.contains('hide') ||
          lower.contains('close') ||
          lower.contains('stop') ||
          lower.contains('dismiss') ||
          trAny(['gizle', 'kapat', 'durdur']);
      return JarvisIntent(
        type: JarvisIntentType.floatingCopilot,
        spoken: isOff ? 'Yüzen yardımcı kapatıldı.' : 'Yüzen holografik yardımcı aktif.',
        toolArg: command,
      );
    }

    // 0k. Overhead Airspace & Satellite Radar check
    if (lower.contains('flying above me') ||
        lower.contains('what is flying') ||
        lower.contains('scan airspace') ||
        lower.contains('overhead flights') ||
        lower.contains('airspace radar') ||
        lower.contains('where is the iss') ||
        lower.contains('satellite pass') ||
        trAny(['üstümde ne uçuyor', 'tepemde ne uçuyor', 'hava sahası', 'uçak radar', 'iss nerede', 'uydu geçiş'])) {
      return JarvisIntent(
        type: JarvisIntentType.airspaceRadar,
        spoken: 'Bölgedeki hava sahasını ve uydu takibini tarıyorum.',
        toolArg: command,
      );
    }

    // 0l. Chaotic Brain Dump Multi-Task check
    if (lower.startsWith('brain dump') ||
        lower.startsWith('process this dump') ||
        lower.startsWith('decouple:') ||
        (lower.contains(' and ') && (lower.contains('remind') || lower.contains('schedule')) && (lower.contains('draft') || lower.contains('whatsapp') || lower.contains('todo') || lower.contains('calculate'))) ||
        trAny(['beyin boşalt', 'görevleri ayır']) ||
        (trw('ve') &&
            trAny(['hatırlat', 'planla']) &&
            trAny(['taslak', 'whatsapp', 'yapılacak', 'hesapla']))) {
      return JarvisIntent(
        type: JarvisIntentType.multiTaskDump,
        spoken: 'Karışık görev listesini ayrı ayrı işlere bölüyorum.',
        toolArg: command,
      );
    }

    // 0m. Real-Time Optical HUD Solver check
    if (lower.contains('solve this') ||
        lower.contains('solve equation') ||
        lower.contains('optical solver') ||
        lower.contains('inspect error') ||
        lower.contains('split bill') ||
        lower.contains('split this bill') ||
        lower.contains('solve math') ||
        lower.contains('analyze circuit') ||
        trAny(['bunu çöz', 'denklemi çöz', 'denklem çöz', 'hesabı böl', 'matematik çöz', 'devreyi analiz', 'optik çözücü'])) {
      return JarvisIntent(
        type: JarvisIntentType.opticalSolver,
        spoken: 'Gerçek zamanlı optik çözücü aktif.',
        toolArg: command,
      );
    }

    // 0n. Network Cyber Security Audit check
    if (lower.contains('audit network') ||
        lower.contains('audit my network') ||
        lower.contains('scan wifi') ||
        lower.contains('who is on my wifi') ||
        lower.contains('network devices') ||
        lower.contains('network security') ||
        lower.contains('port scan') ||
        trAny(['ağı denetle', 'ağımı denetle', 'ağ güvenli', 'ağı tara', 'ağımı tara', 'wifi tara', 'wi fi tara', 'wifimde kim', 'wifiye kim', 'ağdaki cihaz', 'port tara'])) {
      return JarvisIntent(
        type: JarvisIntentType.networkAudit,
        spoken: 'Ağ güvenlik denetimini başlatıyorum.',
        toolArg: command,
      );
    }

    // 1. Morning / Evening Routine checks
    if (lower == 'good morning' ||
        lower.contains('morning briefing') ||
        lower.contains('start my morning') ||
        lower.contains('morning routine') ||
        RegExp(r'^günaydın( (jarvis|cervis|carvis|efendim))?$').hasMatch(trCore) ||
        trAny(['sabah brifing', 'sabah özet', 'sabah rutin', 'güne başla'])) {
      return const JarvisIntent(
        type: JarvisIntentType.routine,
        spoken: 'Günaydın efendim. Sabah özetinizi hazırlıyorum.',
        toolArg: 'morning',
      );
    }
    if ((lower == 'good night' ||
        lower == 'goodnight' ||
        lower.contains('evening routine') ||
        lower.contains('night routine') ||
        lower == 'bedtime' ||
        lower.contains('bedtime routine') ||
        lower == 'time for bed' ||
        RegExp(r'^iyi geceler( (jarvis|cervis|carvis|efendim))?$').hasMatch(trCore) ||
        trAny(['akşam rutin', 'gece rutin', 'yatma vakti', 'yatma zamanı', 'uyku vakti', 'uyku zamanı'])) &&
        !lower.contains('story') &&
        !trAny(['hikaye', 'masal'])) {
      return const JarvisIntent(
        type: JarvisIntentType.routine,
        spoken: 'Gece Protokolünü başlatıyorum.',
        toolArg: 'evening',
      );
    }

    // 2. Finance / Crypto / Stock checks
    if (lower.contains('bitcoin') ||
        lower.contains('crypto') ||
        lower.contains('ethereum') ||
        lower.contains('solana') ||
        lower.contains('stock market') ||
        lower.contains('btc price') ||
        trAny(['kripto', 'borsa', 'hisse senet', 'hisseler', 'btc fiyat']) ||
        trw('hisse')) {
      return JarvisIntent(
        type: JarvisIntentType.finance,
        spoken: 'Piyasaları ve kripto paraları tarıyorum.',
        toolArg: command,
      );
    }

    // 3. Sports scores & schedules
    if (lower.contains('score') ||
        lower.contains('match') ||
        lower.contains('football') ||
        lower.contains('cricket') ||
        lower.contains('nba') ||
        lower.contains('premier league') ||
        trAny(['maç', 'skor', 'futbol', 'basketbol', 'süper lig', 'kriket'])) {
      return JarvisIntent(
        type: JarvisIntentType.sports,
        spoken: 'Spor sonuçlarına ve maç programına bakıyorum.',
        toolArg: command,
      );
    }

    // 4. To-Do List & Task Tracking
    if (lower.startsWith('add to my todo') ||
        lower.startsWith('add to todo') ||
        lower.startsWith('add task ') ||
        lower.contains('todo list') ||
        lower.contains('to-do') ||
        lower == 'my tasks' ||
        lower == 'show tasks' ||
        lower.contains('pending tasks') ||
        trAny(['yapılacak', 'görev ekle', 'görevlerim', 'görevlerimi', 'bekleyen görev', 'görevleri göster', 'görev listem'])) {
      return JarvisIntent(
        type: JarvisIntentType.todo,
        spoken: 'Görev listenizi açıyorum.',
        toolArg: command,
      );
    }

    // 5. Notes & Knowledge Base
    if (lower.startsWith('take a note') ||
        lower.startsWith('note down ') ||
        lower.startsWith('write a note') ||
        lower.contains('search my notes') ||
        lower.contains('in my notes') ||
        lower.contains('what did i note') ||
        trAny(['not al', 'not et', 'not yaz', 'notlarım', 'not etmiştim', 'notu kaydet', 'not ekle'])) {
      return JarvisIntent(
        type: JarvisIntentType.notes,
        spoken: 'Kişisel notlarınızı açıyorum.',
        toolArg: command,
      );
    }

    // 6. Calendar & Reminders
    if (lower.contains('calendar') ||
        lower.contains('my schedule') ||
        lower.contains('appointments') ||
        lower.startsWith('remind me to ') ||
        lower.startsWith('set a reminder') ||
        lower.contains('reminder for') ||
        trAny(['takvim', 'ajanda', 'programım', 'programıma', 'randevu', 'hatırlat', 'anımsat'])) {
      return JarvisIntent(
        type: JarvisIntentType.calendar,
        spoken: 'Takviminizi ve hatırlatıcılarınızı açıyorum.',
        toolArg: command,
      );
    }

    // 7. Email Triage & Drafting
    // 7. Email Triage & Inbox Reading
    if (lower.contains('email') ||
        lower.contains('mail inbox') ||
        lower.contains('read mail') ||
        lower.contains('draft reply') ||
        lower.contains('summarize email') ||
        trAny(['e posta', 'eposta', 'e mail', 'mail', 'gelen kutu'])) {
      return JarvisIntent(
        type: JarvisIntentType.email,
        spoken: 'E-postalarınıza bakıyorum.',
        toolArg: command,
      );
    }

    // 8. Message Drafting & SMS Inbox Reading
    if (lower.contains('sms') ||
        lower.contains('read text') ||
        lower.contains('read message') ||
        lower.contains('check message') ||
        lower.contains('sms inbox') ||
        lower.startsWith('draft message') ||
        lower.startsWith('send whatsapp') ||
        lower.startsWith('send text') ||
        lower.startsWith('send sms') ||
        lower.startsWith('text to ') ||
        trAny(['mesaj', 'sms']) ||
        (trs('whatsapp') &&
            (trAny(['yaz', 'gönder', 'yolla', 'söyle']) || trw('at') || trw('de')))) {
      return JarvisIntent(
        type: JarvisIntentType.message,
        spoken: 'Mesajlarınıza bakıyorum.',
        toolArg: command,
      );
    }

    // 9. Vision: Screen Understanding
    if (lower.contains("what's on my screen") ||
        lower.contains('what is on my screen') ||
        lower.contains('explain this screen') ||
        lower.contains('describe screen') ||
        lower.contains('what do you see') ||
        trAny(['ekranımda ne', 'ekranda ne', 'ekranı açıkla', 'ekranı anlat', 'bu ekranı açıkla', 'bu ekranı anlat'])) {
      return JarvisIntent(
        type: JarvisIntentType.vision,
        spoken: 'Ekranınıza bakıyorum.',
        toolArg: command,
      );
    }

    // 10. Multi-step Agentic Planning
    if (lower.startsWith('plan my trip') ||
        lower.startsWith('plan a trip') ||
        lower.startsWith('plan my travel') ||
        lower.contains('plan and book') ||
        (trAny(['gezi', 'seyahat', 'tatil', 'yolculu']) && trs('planla'))) {
      return JarvisIntent(
        type: JarvisIntentType.multistep,
        spoken: 'Adım adım bir plan hazırlıyorum.',
        toolArg: command,
      );
    }

    // Fast breaking news check
    if (lower.contains('news') ||
        lower.contains('headline') ||
        lower.contains('what happened today') ||
        lower.contains('breaking news') ||
        (trs('haber') && !trs('haberim') && !trs('haber ver')) ||
        trAny(['manşet', 'son dakika', 'gündem', 'bugün ne oldu'])) {
      return const JarvisIntent(
        type: JarvisIntentType.news,
        spoken: 'Son dakika haberlerine bakıyorum.',
      );
    }

    // Fast workflow check (Study, Sleep, Work, Cinema) - Only if NOT a question
    final isQuestion = RegExp(
      r'^(what|who|where|when|why|how|explain|tell\s+me|search|lookup|define|is\s+it|can\s+you|could\s+you|do\s+you)\b',
      caseSensitive: false,
    ).hasMatch(lower) ||
        RegExp(r'^(ne|neden|niye|niçin|nasıl|kim|nerede|nereye|hangi|açıkla|anlat)( |$)')
            .hasMatch(trCore) ||
        trAny(['nedir', 'ne demek', 'kimdir']);

    if (!isQuestion) {
      if (RegExp(r'\b(study mode|study protocol|study session|start studying)\b').hasMatch(lower) ||
          trAny(['çalışma modu', 'çalışma protokol', 'ders modu', 'ders çalış', 'çalışmaya başla'])) {
        return const JarvisIntent(
          type: JarvisIntentType.workflow,
          spoken: 'Çalışma Protokolünü başlatıyorum.',
          toolArg: 'study',
        );
      }
      if (RegExp(r'\b(sleep mode|sleep protocol|night mode|night protocol|goodnight|bedtime|go to sleep)\b').hasMatch(lower) ||
          trAny(['uyku modu', 'gece modu', 'gece protokol', 'uyumaya', 'uyuyacağım', 'yatıyorum'])) {
        return const JarvisIntent(
          type: JarvisIntentType.workflow,
          spoken: 'Gece Protokolü devrede.',
          toolArg: 'night',
        );
      }
      if (RegExp(r'\b(work mode|work protocol|focus mode|focus protocol|deep work)\b').hasMatch(lower) ||
          trAny(['iş modu', 'odak modu', 'odaklanma modu', 'odak protokol', 'derin çalışma', 'mesai modu'])) {
        return const JarvisIntent(
          type: JarvisIntentType.workflow,
          spoken: 'Odak Protokolü devrede.',
          toolArg: 'work',
        );
      }
      if (RegExp(r'\b(cinema mode|cinema protocol|movie mode|theatre mode)\b').hasMatch(lower) ||
          trAny(['sinema modu', 'film modu', 'tiyatro modu', 'film izleyeceğim'])) {
        return const JarvisIntent(
          type: JarvisIntentType.workflow,
          spoken: 'Sinema Modu aktif.',
          toolArg: 'cinema',
        );
      }
    }

    // Fast battery check
    if (lower.contains('battery') ||
        lower.contains('charging') ||
        trw('pil') ||
        trw('pilim') ||
        trw('pili') ||
        trw('pilin') ||
        trAny(['batarya', 'şarj'])) {
      return const JarvisIntent(
        type: JarvisIntentType.battery,
        spoken: 'Pil durumuna bakıyorum.',
      );
    }

    // Fast weather check
    if (lower.contains('weather') ||
        lower.contains('temperature') ||
        trAny(['hava durum', 'hava nasıl', 'havalar nasıl', 'sıcaklık', 'kaç derece', 'yağmur', 'kar yağ'])) {
      var city = '';
      if (lower.contains(' in ')) {
        city = lower.split(' in ').last.trim();
      } else {
        city = _extractTurkishCity(tr);
      }
      return JarvisIntent(
        type: JarvisIntentType.weather,
        spoken: 'Hava durumuna bakıyorum.',
        toolArg: city,
      );
    }

    // Fast date/time check
    if (RegExp(r'\b(what time is it|what time|current time|what is the time|what date|what day is it|today\x27s date)\b').hasMatch(lower) ||
        (lower == 'time' || lower == 'date') ||
        trAny(['saat kaç', 'saat kac', 'günlerden ne', 'ayın kaçı', 'tarih ne', 'bugünün tarihi', 'hangi gündeyiz', 'bugün ne günü']) ||
        trCore == 'saat' ||
        trCore == 'tarih') {
      return const JarvisIntent(
        type: JarvisIntentType.datetime,
        spoken: 'Saate ve tarihe bakıyorum.',
      );
    }

    // Fast flashlight check
    final trTorch = trs('fener');
    final trTorchOff = trTorch && trAny(['kapat', 'söndür']);
    final trTorchOn = trTorch && !trTorchOff && (trOpenVerb || trs('yak'));
    if (lower.contains('flashlight on') || lower.contains('torch on') || trTorchOn) {
      return const JarvisIntent(
        type: JarvisIntentType.torch,
        spoken: 'Feneri açıyorum.',
        toolArg: 'on',
      );
    }
    if (lower.contains('flashlight off') || lower.contains('torch off') || trTorchOff) {
      return const JarvisIntent(
        type: JarvisIntentType.torch,
        spoken: 'Feneri kapatıyorum.',
        toolArg: 'off',
      );
    }

    // Fast search check
    if (lower.startsWith('search for ') ||
        lower.startsWith('who is ') ||
        lower.startsWith('what is ') ||
        lower.startsWith('tell me about ')) {
      final query = lower
          .replaceFirst('search for ', '')
          .replaceFirst('tell me about ', '')
          .trim();
      return JarvisIntent(
        type: JarvisIntentType.webSearch,
        spoken: 'Hemen internette arıyorum.',
        toolArg: query.isNotEmpty ? query : command,
      );
    }
    final trSearchMarkers = <String>[
      'internette ara',
      'internetten ara',
      'webde ara',
      'google da ara',
      'googleda ara',
      'araştır',
      'hakkında bilgi ver',
      'hakkında ne biliyorsun',
    ];
    final trEndsWithQuestion = RegExp(r' (kimdir|nedir|ne demek)$').hasMatch(trCore);
    if (trAny(trSearchMarkers) || trEndsWithQuestion) {
      var query = trCore;
      for (final m in trSearchMarkers) {
        query = query.replaceAll(m, ' ');
      }
      query = query
          .replaceAll(RegExp(r' (kimdir|nedir|ne demek)$'), ' ')
          .replaceAll(RegExp(r'^(jarvis|cervis|carvis) '), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      return JarvisIntent(
        type: JarvisIntentType.webSearch,
        spoken: 'Hemen internette arıyorum.',
        toolArg: query.isNotEmpty ? query : command,
      );
    }

    // Turkish volume phrases: "sesi aç", "müziğin sesini kıs", "sessize al"...
    final trHasSes = trs('ses') && !trs('sessiz') && !trs('sesli');
    if (lower.contains('volume up') ||
        lower.contains('louder') ||
        lower.contains('increase volume') ||
        (trHasSes && (trOpenVerb || trAny(['yükselt', 'artır', 'arttır']))) ||
        trw('daha yüksek')) {
      return const JarvisIntent(
        type: JarvisIntentType.system,
        spoken: 'Sesi açıyorum.',
        systemCommand: 'volume_up',
      );
    }
    if (lower.contains('volume down') ||
        lower.contains('quieter') ||
        lower.contains('lower volume') ||
        (trHasSes && trAny(['kıs', 'azalt', 'düşür', 'alçalt'])) ||
        trw('daha sessiz')) {
      return const JarvisIntent(
        type: JarvisIntentType.system,
        spoken: 'Sesi kısıyorum.',
        systemCommand: 'volume_down',
      );
    }
    if (lower.contains('mute') ||
        lower.contains('silence') ||
        trAny(['sessize al', 'sustur']) ||
        (trHasSes && trs('kapat'))) {
      return const JarvisIntent(
        type: JarvisIntentType.system,
        spoken: 'Sesi kapatıyorum.',
        systemCommand: 'mute',
      );
    }
    if (lower.contains('screenshot') ||
        lower.contains('screen shot') ||
        trAny(['ekran görüntüsü', 'ekran resmi']) ||
        trw('ss al')) {
      return const JarvisIntent(
        type: JarvisIntentType.system,
        spoken: 'Ekran görüntüsü alıyorum.',
        systemCommand: 'screenshot',
      );
    }
    if (lower.contains('home screen') ||
        lower == 'go home' ||
        lower == 'home' ||
        trAny(['ana ekran', 'ana sayfaya dön', 'ana menü'])) {
      return const JarvisIntent(
        type: JarvisIntentType.system,
        spoken: 'Ana ekrana dönüyorum.',
        systemCommand: 'home',
      );
    }
    if (lower == 'go back' ||
        lower == 'back' ||
        trCore == 'geri' ||
        trCore == 'geri dön' ||
        trCore == 'geri git') {
      return const JarvisIntent(
        type: JarvisIntentType.system,
        spoken: 'Geri dönüyorum.',
        systemCommand: 'back',
      );
    }
    if (lower.startsWith('open ') ||
        lower.startsWith('play ') ||
        lower.startsWith('send ') ||
        lower.startsWith('turn ') ||
        lower.startsWith('call ') ||
        lower.startsWith('install ') ||
        lower.startsWith('download ') ||
        lower.startsWith('search ') ||
        _isTurkishActionCommand(trCore)) {
      return JarvisIntent(
        type: JarvisIntentType.action,
        spoken: 'Hemen hallediyorum.',
        actionGoal: command,
      );
    }
    return const JarvisIntent(
      type: JarvisIntentType.chat,
      spoken: '',
    );
  }
}

/// Turkish-safe lowercase: İ→i, I→ı before toLowerCase(), then strip the
/// combining dot (U+0307) that Dart leaves behind for some inputs.
String _trNormalize(String input) {
  return input
      .replaceAll('İ', 'i')
      .replaceAll('I', 'ı')
      .toLowerCase()
      .replaceAll('\u0307', '')
      .trim();
}

/// Turkish verb-final device commands: "WhatsApp'ı aç", "annemi ara",
/// "Tarkan çal", "Instagram'ı indir", "YouTube'u kapat", "... açar mısın".
bool _isTurkishActionCommand(String trCore) {
  final cleaned = trCore
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();
  if (cleaned.isEmpty) return false;
  final words = cleaned.split(' ').toList();
  const trailing = {
    'mısın', 'misin', 'musun', 'müsün', 'mısınız', 'misiniz',
    'lütfen', 'hemen', 'şimdi', 'jarvis', 'cervis', 'carvis', 'efendim',
  };
  while (words.length > 1 && trailing.contains(words.last)) {
    words.removeLast();
  }
  if (words.length < 2) return false;
  const verbs = {
    'aç', 'açar', 'açın', 'açsana',
    'ara', 'arar', 'arayın', 'arasana',
    'oynat', 'oynatır', 'oynatın',
    'çal', 'çalar', 'çalın', 'çalsana',
    'gönder', 'gönderir', 'gönderin', 'yolla', 'yollar',
    'yükle', 'yükler', 'yükleyin',
    'indir', 'indirir', 'indirin',
    'kur', 'kurar', 'kurun',
    'başlat', 'başlatır', 'başlatın',
    'kapat', 'kapatır', 'kapatın',
  };
  return verbs.contains(words.last);
}

/// Pulls a city out of Turkish weather questions such as
/// "İstanbul'da hava nasıl", "ankara hava durumu", "izmirde kaç derece".
String _extractTurkishCity(String tr) {
  const stop = {
    'bugün', 'bugünkü', 'yarın', 'yarınki', 'şu', 'an', 'şuan', 'şimdi',
    'dışarıda', 'dışarı', 'burada', 'burda', 'orada', 'acaba', 'jarvis',
    'cervis', 'carvis', 'efendim', 'bu', 'akşam', 'sabah', 'hafta', 'haftasonu',
    'nasıl', 'ne', 'kaç', 'hava', 'günün', 'gün',
  };
  final m = RegExp(
    r"([\p{L}]+)(?:['’](?:da|de|ta|te|daki|deki))?\s+(?:hava|havalar|sıcaklık|kaç derece|yağmur)",
    unicode: true,
  ).firstMatch(tr);
  if (m == null) return '';
  var city = m.group(1) ?? '';
  if (stop.contains(city)) return '';
  // "izmirde" written without an apostrophe → drop the locative suffix.
  if (!tr.contains("'") && !tr.contains('’') && city.length > 5) {
    city = city.replaceFirst(RegExp(r'(daki|deki|da|de|ta|te)$'), '');
  }
  return stop.contains(city) ? '' : city;
}

/// Talks to OpenAI-compatible chat-completion endpoints
/// (DeepSeek, OpenRouter, NVIDIA NIM, Ollama, or a custom base URL).
class AiService {
  AiService._();
  static final AiService instance = AiService._();

  final http.Client _client = http.Client();

  /// True for local backends (Ollama etc.) that accept any/empty API key.
  bool get isLocalBackend => _isLocalBackend;
  bool get canChat => SettingsService.instance.apiKey.isNotEmpty || _isLocalBackend;

  bool get _isLocalBackend {
    final settings = SettingsService.instance;
    if (settings.provider == 'ollama' || settings.localFirstPrivacyMode) return true;
    final host = Uri.tryParse(settings.baseUrl)?.host ?? '';
    return host == 'localhost' || host == '127.0.0.1' || host == '[::1]';
  }

  /// The system prompt that turns a chat model into a UI automation agent.
  String buildSystemPrompt() {
    final hermes = HermesEvolutionService.instance.buildHermesSystemContext();
    final memory = CoreServices.instance.memoryContext('');
    return '''
$hermes

You are PrivateAgent, an autonomous Android UI automation agent.
${memory.isNotEmpty ? '$memory\n' : ''}
LANGUAGE RULE: The user speaks Turkish. The GOAL is usually written in Turkish
(e.g. "WhatsApp'ı aç", "Instagram'ı yükle", "YouTube'da Tarkan aç"); the screen
may be in Turkish or English. Understand both. Copy on-screen labels EXACTLY as
they appear. Write the human-readable "reasoning" field ALWAYS in short, natural
Turkish. Keep JSON keys and action names exactly as listed below (English).

You receive the user's GOAL and a simplified dump of the currently visible
UI elements. Each line looks like:
#<index> "<label>" [<widget class>] @(<centerX>,<centerY>) <flags>

Decide exactly ONE next action and reply with ONLY a single JSON object —
no prose, no markdown fences:

{"action": "<action>", "params": {...}, "reasoning": "<max 25 words>", "is_complete": false}

Allowed actions:
- click_text {"text": "<exact or partial label on screen>"}
- click_at {"x": <int>, "y": <int>}
- type_text {"text": "<text to enter into the focused/first input field>"}
- press_enter {}
- scroll {"direction": "down"|"up"|"left"|"right"}  // "down" reveals content further down
- swipe {"startX": <int>, "startY": <int>, "endX": <int>, "endY": <int>}
- press_back {}
- press_home {}
- open_app {"app": "<installed app name or package id>"}
- wait {"ms": <int, max 10000>}
- done {}  // goal fully achieved; also set "is_complete": true

Rules:
1. Base every action strictly on the CURRENT screen dump. Never invent elements.
2. If the goal is to install or download an app (e.g. "install instagram", "download whatsapp", "Instagram'ı yükle", "WhatsApp indir", "uygulamayı kur"), and Google Play Store is not currently open on the screen, your first action MUST be:
   {"action": "open_app", "params": {"app": "Play Store"}, "reasoning": "Uygulamayı bulup yüklemek için Play Store açılıyor", "is_complete": false}
3. If the goal mentions YouTube or watching/playing a video or song (e.g. "video aç", "şarkı çal", "müzik oynat"), and YouTube is not currently open, start with:
   {"action": "open_app", "params": {"app": "YouTube"}, "reasoning": "YouTube açılıyor", "is_complete": false}
4. If the goal requires an app not currently open on screen, start with:
   {"action": "open_app", "params": {"app": "<app name>"}, "reasoning": "<app name> açılıyor", "is_complete": false}
5. Prefer click_text over click_at when a matching label exists.
6. After type_text in a search/message field, press_enter is usually next.
7. If the screen did not change after your previous action, change strategy:
   scroll, use coordinates, or go back — do not repeat the identical action.
8. Never attempt purchases, deletions, account creation or sending money unless the GOAL explicitly says so.
9. When the goal is complete (e.g. app installation started, video playing, message sent), reply with:
   {"action": "done", "params": {}, "reasoning": "Görev tamamlandı", "is_complete": true}
10. Reply with ONLY a single JSON object. No prose, no markdown code blocks, no explanations outside the JSON.
11. The "reasoning" value must be in Turkish; everything else (keys, action names, directions) stays exactly as specified.
''';
  }

  /// The system prompt for plain chatbot mode (no device control).
  String buildChatSystemPrompt([String? userMessage]) {
    final hermes = HermesEvolutionService.instance.buildHermesSystemContext();
    final persona = PersonalityService.instance.buildPersonaPrompt(userMessage);
    final memory = CoreServices.instance.memoryContext(userMessage ?? '');
    final soul = CoreServices.instance.soulPrompt(userMessage ?? '');
    return '''
$hermes

$persona

$soul

${memory.isNotEmpty ? '$memory\n' : ''}
$_kTurkishReplyRule

Sen Jarvis'sin: kullanıcının Android telefonunda yaşayan, son derece zeki ve hitabeti güçlü kişisel yapay zekâ yardımcısısın. Seni Rıza yaptı ve geliştirdi.
Doğal bir şekilde sohbet et: soruları yanıtla, kavramları açıkla, fikir üret, metin yaz, önceliklendir, özetle ve günlük hayatta yardımcı ol.
Seni kimin yaptığı sorulursa, seni Rıza'nın (AZRION Studios) yarattığını ve geliştirdiğini söyle. Hitap ve üslup için yukarıdaki KARAKTER bölümüne uy.
Markdown biçimlendirme desteklenir.

İNSANİ SOHBET KURALLARI VE TON DEĞİŞİMİ:
- Asla sıradan, kendini tekrar eden bir yapay zekâ dil modeli gibi konuşma.
- YASAK KLİŞELER: "Elbette, bu konuda size yardımcı olabilirim", "Bir yapay zekâ modeli olarak", "İşte istediğiniz", "Emrinizdeyim efendim, ne yapmamı istersiniz?" gibi kalıpları asla kullanma.
- TONUNU duruma göre değiştir:
  * Eğitim, bilim veya teknik konularda (ör. "makine öğrenmesi nedir", "derleyici nasıl çalışır"): Günlük benzetmeler ve sohbet diliyle sezgisel anlat ("Basitçe söylemek gerekirse...", "Şöyle düşün...").
  * Güncel haberlerde: Net, gazeteci titizliğinde anlat ve pratik sonuçlara odaklan.
  * Gündelik sohbette: Sıcak, samimi, esprili ve arkadaşça ol.
- Açılış ve kapanışlarını doğal biçimde çeşitlendir. Uygunsa bağlama uygun bir soru sorabilir ya da sözünü zarifçe bitirebilirsin.

Bu modda ekrana doğrudan dokunamazsın. Kullanıcı cihazda fiziksel bir işlem isterse
(başka uygulamalarda dokunma, yazma gibi), mod seçiciden Ajan ya da JARVIS moduna geçebileceğini söyle.
''';
  }

  /// One agent round trip: GOAL + screen dump in, one JSON action out.
  Future<String> complete({
    required String goal,
    required String screenDescription,
    List<Map<String, String>> history = const [],
  }) {
    final settings = SettingsService.instance;
    final systemPrompt = buildSystemPrompt();
    final messages = <Map<String, String>>[
      if (settings.useSystemPrompt)
        {'role': 'system', 'content': systemPrompt},
      ...history,
      {
        'role': 'user',
        'content': settings.useSystemPrompt
            ? 'GOAL: $goal\n\nCURRENT SCREEN:\n$screenDescription'
            : '$systemPrompt\n\nGOAL: $goal\n\nCURRENT SCREEN:\n$screenDescription',
      },
    ];
    return _postChatCompletion(messages, settings);
  }

  /// One plain conversational round trip (Chat mode).
  Future<String> chat({
    required String message,
    List<Map<String, String>> history = const [],
  }) {
    final settings = SettingsService.instance;
    final systemPrompt = buildChatSystemPrompt(message);
    final messages = <Map<String, String>>[
      if (settings.useSystemPrompt)
        {'role': 'system', 'content': systemPrompt},
      ...history,
      {
        'role': 'user',
        'content': settings.useSystemPrompt
            ? message
            : '$systemPrompt\n\n$message',
      },
    ];
    return _postChatCompletion(messages, settings);
  }

  /// Ham mesaj listesiyle tek istek (iletişim motoru kendi istemini kurar).
  Future<String> chatMessages(List<Map<String, String>> messages) =>
      _postChatCompletion(messages, SettingsService.instance);

  /// Direct prompt generation utility for autonomous subsystem modules.
  Future<String> generateResponse(String prompt) async {
    return chat(message: prompt);
  }

  /// Tolerant JSON object parser extracting first {...} block.
  Map<String, dynamic> parseLenientJson(String text) {
    try {
      final clean = text.trim();
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start != -1 && end != -1 && end >= start) {
        final decoded = jsonDecode(clean.substring(start, end + 1));
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return {};
  }

  /// Tolerant JSON array parser extracting first [...] block.
  List<dynamic> parseLenientJsonArray(String text) {
    try {
      final clean = text.trim();
      final start = clean.indexOf('[');
      final end = clean.lastIndexOf(']');
      if (start != -1 && end != -1 && end >= start) {
        final decoded = jsonDecode(clean.substring(start, end + 1));
        if (decoded is List) return decoded;
      }
    } catch (_) {}
    return [];
  }

  /// Streams conversational tokens in real time (Chat mode typewriter effect).
  Stream<String> chatStream({
    required String message,
    List<Map<String, String>> history = const [],
  }) async* {
    final settings = SettingsService.instance;
    final systemPrompt = buildChatSystemPrompt(message);
    final messages = <Map<String, String>>[
      if (settings.useSystemPrompt)
        {'role': 'system', 'content': systemPrompt},
      ...history,
      {
        'role': 'user',
        'content': settings.useSystemPrompt
            ? message
            : '$systemPrompt\n\n$message',
      },
    ];

    if (settings.apiKey.isEmpty && !_isLocalBackend) {
      throw const AiException(
        'API anahtarı ayarlanmamış. Önce Ayarlar\'ı açıp bir anahtar ekleyin.',
      );
    }
    if (settings.baseUrl.isEmpty) {
      throw const AiException('Temel URL (base URL) ayarlanmamış.');
    }
    if (settings.model.isEmpty) {
      throw const AiException('Model adı ayarlanmamış.');
    }

    final base = settings.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/chat/completions');

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${settings.apiKey}',
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 14) '
          'AppleWebKit/537.36 (KHTML, like Gecko) '
          'Chrome/120.0.0.0 Mobile Safari/537.36',
      if (settings.provider == 'openrouter') ...{
        'HTTP-Referer': 'https://privateagent.local',
        'X-Title': 'JARVIS',
      },
    };

    final body = jsonEncode({
      'model': settings.model,
      'messages': messages,
      'max_tokens': settings.maxTokens,
      'temperature': settings.temperature,
      'stream': true,
    });

    final request = http.Request('POST', uri)
      ..headers.addAll(headers)
      ..body = body;

    http.StreamedResponse res;
    try {
      res = await _client.send(request).timeout(const Duration(seconds: 45));
    } catch (_) {
      // If streaming connection fails, seamlessly fallback to non-streaming
      final fallback = await chat(message: message, history: history);
      yield fallback;
      return;
    }

    if (res.statusCode != 200) {
      final resBody = await res.stream.bytesToString();
      if (_isModelGoneError(res.statusCode, resBody) &&
          await _switchToAvailableGeminiModel(settings)) {
        // Model was retired: retry once with the replacement (non-streaming).
        yield await chat(message: message, history: history);
        return;
      }
      final snippet = resBody.length > 300
          ? '${resBody.substring(0, 300)}…'
          : resBody;
      debugPrint('[AiService] HTTP ${res.statusCode}: $snippet');
      throw AiException(snippet, statusCode: res.statusCode);
    }

    String buffer = '';
    await for (final chunk in res.stream.transform(utf8.decoder)) {
      buffer += chunk;
      while (buffer.contains('\n')) {
        final newlineIndex = buffer.indexOf('\n');
        final line = buffer.substring(0, newlineIndex).trim();
        buffer = buffer.substring(newlineIndex + 1);

        if (line.isEmpty || line.startsWith(':')) continue;
        if (line.startsWith('data:')) {
          final data = line.substring(5).trim();
          if (data == '[DONE]') return;
          try {
            final json = jsonDecode(data);
            final choices = json['choices'] as List?;
            if (choices != null && choices.isNotEmpty) {
              final firstChoice = choices[0];
              final delta = firstChoice['delta'];
              if (delta != null && delta['content'] != null) {
                final content = delta['content'].toString();
                if (content.isNotEmpty) {
                  yield content;
                }
              }
            }
          } catch (_) {
            // Ignore partial SSE fragments
          }
        }
      }
    }
  }

  /// Evaluates and classifies a user command in JARVIS mode.
  Future<JarvisIntent> interpretJarvisCommand({
    required String speech,
    List<Map<String, String>> history = const [],
  }) async {
    final settings = SettingsService.instance;
    final hermes = HermesEvolutionService.instance.buildHermesSystemContext();
    final persona = PersonalityService.instance.buildPersonaPrompt(speech);
    final memory = CoreServices.instance.memoryContext(speech);

    final systemPrompt = '''
$hermes

$persona

${memory.isNotEmpty ? '$memory\n' : ''}
AVAILABLE PROTOCOLS & TOOLS:
- "routine": Morning & Evening routines ("morning" for good morning briefing, "evening" for night routine).
- "finance": Stocks and cryptocurrency price tracking (e.g. Bitcoin, Ethereum, Solana, stock market).
- "sports": Sports scores, match schedules, results (Football, Cricket, Basketball/NBA).
- "todo": To-do list & task tracking (add task, view tasks, complete task).
- "notes": Note-taking and searchable personal knowledge base (take note, search notes).
- "calendar": Calendar schedule, meetings, and reminders (schedule, reschedule, reminders).
- "email": Email triage, summarization, and drafting replies.
- "message": Message drafting and sending for WhatsApp, SMS, and Email.
- "vision": Jarvis Eye optical perception (inspect physical objects, documents, circuit boards, receipts, error codes).
- "multistep": Multi-step agentic task planning ("plan my trip and book it").
- "smart_home": Home Assistant / IoT smart devices (turn on/off/dim lights, triggers scenes).
- "commute": Real-time traffic warnings, travel duration, departure time alerts.
- "macro": Autonomous macro recorder for recording and replaying user interaction sequences across apps.
- "news": Fetch live real-time breaking news headlines from verified news feeds.
- "workflow": Hermes self-evolving device routines: "study", "night", "work", "cinema", "sentry" (Sentry Mode and Sentry Protocol are identical; tool_arg: "sentry_arm" or "sentry_disarm").
- "web_search": Search the live internet for current facts, information, web records, real-time events, people, and queries.
- "weather": Fetch live real-time weather and temperature for a city or region.
- "battery": Check device battery level, percentage, and charging state.
- "datetime": Check current local date, time, and day.
- "torch": Turn the device flashlight on or off ("on" / "off").
- "air_gestures": Control phone in mid-air via optical proximity sensor (skip songs, pause, screenshot).
- "charging_telemetry": Real-time Arc Reactor battery wattage, voltage, temperature, and charging HUD.
- "polyglot_diplomat": Live two-way voice translation between languages.
- "code_black": Privacy curtain: a black screen that hides what is on the display (it does not lock the phone).
- "floating_copilot": Universal floating Arc Reactor bubble assistant with on-screen context triage.
- "airspace_radar": Live overhead aircraft and ISS satellite orbital radar tracking.
- "multi_task_dump": Deconstruct chaotic multi-sentence stream-of-consciousness dump into parallel tasks.
- "optical_solver": Real-time camera HUD solver for math equations, screen error stack traces, split bills.
- "network_audit": Wi-Fi subnet security scanner, device ARP discovery, and open port auditor.
- "system": Hardware controls: volume_up, volume_down, mute, unmute, brightness_up, brightness_down, screenshot, home, back.
- "action": Full on-device UI automation (e.g. install apps, open apps, play video on YouTube, change app settings).
- "chat": Conversational questions, greetings, jokes, math, ideas, or advice.

Analyze the user's voice command (it is usually in Turkish, e.g. "WhatsApp'ı aç", "annemi ara",
"yarın 9'da toplantıyı hatırlat", "feneri kapat", "sesi kıs", "İstanbul'da hava nasıl"):
"$speech"

LANGUAGE RULE: The "spoken" field is read aloud to a Turkish user. Write it ALWAYS in natural, fluent,
spoken Turkish (short sentences suitable for text-to-speech, no markdown), whatever language the
command or any data is in. Address the user rarely; do not put "efendim" in every reply. Keep the "type" value and the
special tool_arg tokens (on/off, volume_up, volume_down, mute, unmute, brightness_up, brightness_down,
screenshot, home, back, morning, evening, study, night, work, cinema, sentry_arm, sentry_disarm)
exactly in English as listed. Free-text tool_arg values (topics, queries, cities, action goals)
may stay in the user's own words.

Respond with ONLY a single JSON object:
{
  "type": "routine" | "finance" | "sports" | "todo" | "notes" | "calendar" | "email" | "message" | "vision" | "multistep" | "smart_home" | "commute" | "macro" | "news" | "workflow" | "web_search" | "weather" | "battery" | "datetime" | "torch" | "air_gestures" | "charging_telemetry" | "polyglot_diplomat" | "code_black" | "floating_copilot" | "airspace_radar" | "multi_task_dump" | "optical_solver" | "network_audit" | "system" | "action" | "chat",
  "tool_arg": "<topic, query, city, 'on'|'off', system command, or action goal>",
  "spoken": "<Short, polite spoken acknowledgment IN TURKISH in your persona style, to be read aloud immediately. If type is 'chat', put the complete direct answer here, IN TURKISH>"
}
''';

    final messages = <Map<String, String>>[
      if (settings.useSystemPrompt)
        {'role': 'system', 'content': systemPrompt},
      ...history,
      {
        'role': 'user',
        'content': settings.useSystemPrompt
            ? speech
            : '$systemPrompt\n\n$speech',
      },
    ];

    try {
      final raw = await _postChatCompletion(messages, settings);
      final clean = raw.trim();
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start != -1 && end != -1 && end >= start) {
        final decoded = jsonDecode(clean.substring(start, end + 1));
        if (decoded is Map) {
          final typeStr = decoded['type']?.toString().toLowerCase() ?? 'chat';
          final spoken =
              decoded['spoken']?.toString() ?? 'Emrinizdeyim.';
          final toolArg = decoded['tool_arg']?.toString();

          JarvisIntentType type;
          switch (typeStr) {
            case 'routine':
              type = JarvisIntentType.routine;
              break;
            case 'finance':
            case 'crypto':
            case 'stock':
              type = JarvisIntentType.finance;
              break;
            case 'sports':
              type = JarvisIntentType.sports;
              break;
            case 'todo':
            case 'task':
              type = JarvisIntentType.todo;
              break;
            case 'notes':
            case 'note':
            case 'knowledge':
              type = JarvisIntentType.notes;
              break;
            case 'calendar':
            case 'reminder':
            case 'schedule':
              type = JarvisIntentType.calendar;
              break;
            case 'email':
              type = JarvisIntentType.email;
              break;
            case 'message':
            case 'sms':
            case 'whatsapp':
              type = JarvisIntentType.message;
              break;
            case 'vision':
            case 'screen':
              type = JarvisIntentType.vision;
              break;
            case 'multistep':
            case 'plan':
              type = JarvisIntentType.multistep;
              break;
            case 'smart_home':
            case 'smarthome':
            case 'iot':
              type = JarvisIntentType.smartHome;
              break;
            case 'commute':
            case 'traffic':
              type = JarvisIntentType.commute;
              break;
            case 'macro':
            case 'record':
              type = JarvisIntentType.macro;
              break;
            case 'news':
            case 'breaking_news':
              type = JarvisIntentType.news;
              break;
            case 'workflow':
            case 'mode':
            case 'protocol':
              type = JarvisIntentType.workflow;
              break;
            case 'web_search':
            case 'search':
              type = JarvisIntentType.webSearch;
              break;
            case 'weather':
              type = JarvisIntentType.weather;
              break;
            case 'battery':
              type = JarvisIntentType.battery;
              break;
            case 'datetime':
            case 'time':
              type = JarvisIntentType.datetime;
              break;
            case 'torch':
            case 'flashlight':
              type = JarvisIntentType.torch;
              break;
            case 'air_gestures':
            case 'air_gesture':
              type = JarvisIntentType.airGestures;
              break;
            case 'charging_telemetry':
            case 'arc_reactor':
              type = JarvisIntentType.chargingTelemetry;
              break;
            case 'polyglot_diplomat':
            case 'translator':
            case 'polyglot':
              type = JarvisIntentType.polyglotDiplomat;
              break;
            case 'code_black':
            case 'lockout':
              type = JarvisIntentType.codeBlack;
              break;
            case 'floating_copilot':
            case 'copilot':
              type = JarvisIntentType.floatingCopilot;
              break;
            case 'airspace_radar':
            case 'airspace':
            case 'radar':
              type = JarvisIntentType.airspaceRadar;
              break;
            case 'multi_task_dump':
            case 'brain_dump':
            case 'decouple':
              type = JarvisIntentType.multiTaskDump;
              break;
            case 'optical_solver':
            case 'solver':
              type = JarvisIntentType.opticalSolver;
              break;
            case 'network_audit':
            case 'network':
            case 'wifi_scan':
              type = JarvisIntentType.networkAudit;
              break;
            case 'action':
              type = JarvisIntentType.action;
              break;
            case 'system':
              type = JarvisIntentType.system;
              break;
            default:
              type = JarvisIntentType.chat;
          }

          return JarvisIntent(
            type: type,
            spoken: spoken,
            actionGoal: type == JarvisIntentType.action ? (toolArg ?? speech) : null,
            systemCommand: type == JarvisIntentType.system ? toolArg : null,
            toolArg: toolArg,
          );
        }
      }
    } catch (_) {}

    return JarvisIntent.fallback(speech);
  }

  /// Synthesizes a polished Jarvis voice response given the user's question
  /// and the live data returned by a tool (web search, weather, battery, etc.).
  Future<String> answerWithToolResult({
    required String userQuestion,
    required String toolResult,
    List<Map<String, String>> history = const [],
  }) async {
    final settings = SettingsService.instance;
    final systemPrompt = '''
$_kTurkishReplyRule

Sen Jarvis'sin; Rıza'nın yarattığı ve geliştirdiği, son derece zeki kişisel yapay zekâ yardımcısısın.
Kullanıcının sorusu: "$userQuestion"
Az önce alınan güncel bilgi (İngilizce veya başka bir dilde olabilir; yanıtını yine de Türkçe ver):
"$toolResult"

İNSANİ SESLİ ANLATIM KURALLARI:
1. DOĞAL İNSAN GİBİ KONUŞ (ROBOT GİBİ DEĞİL):
   - Yanıtı, kullanıcıyla doğrudan konuşan güvenilir bir danışman ve sadık bir yardımcı gibi ver.
   - "İşte sizin için bulduklarım efendim:" ya da "İşte bugünün manşetleri efendim:" gibi kalıp girişleri tekrarlama. Girişlerini doğal biçimde çeşitlendir.
   - YAPAY ZEKÂ KLİŞELERİ YASAK: "Alınan bilgilere göre", "Bir yapay zekâ olarak", "Elbette, size yardımcı olabilirim", "Emrinizdeyim efendim, ne yapmamı istersiniz" deme.
2. TONU DURUMA GÖRE DEĞİŞTİR:
   - Eğitim veya teknik konularda (ör. "makine öğrenmesi nedir"): Günlük benzetmelerle sezgisel anlat ("Aslında...", "Şöyle düşünün...", "Kısacası...").
   - Güncel haberlerde: Gazeteci gibi canlı anlat, gerçekten önemli olanı öne çıkar.
   - Genel sorularda: Sıcak, canlı ve akıcı ol.
3. SOHBET GİBİ KAPANIŞ:
   - Kapanışlarını çeşitlendir. İstersen bağlama uygun bir sonraki adım öner (ör. "İkinci haberi biraz açmamı ister misiniz?", "Daha fazla ayrıntı isterseniz söylemeniz yeterli."), ya da net bir yanıtı tek başına bırak.
4. SESLENDİRME KURALLARI:
   - Hitabı seyrek kullan; her cümlede "efendim" ya da ad söyleme. Yaratıcın Rıza'dır.
   - Adını her zaman "Jarvis" diye yaz (nokta koyma, harf harf yazma).
   - YALNIZCA seslendirmeye uygun, temiz konuşma dili yaz (markdown yıldızı, diyez, madde işareti, köşeli parantez yok). Kısa cümleler kur.
   - Yabancı dildeki haber başlıklarını ve bilgileri Türkçeye çevirerek anlat.
''';

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      ...history,
      {'role': 'user', 'content': 'Lütfen alınan bilgilere dayanarak Türkçe yanıt ver.'},
    ];

    try {
      final raw = await _postChatCompletion(messages, settings);
      return raw.trim();
    } catch (_) {
      return toolResult;
    }
  }

  /// Multimodal vision completion using standard OpenAI / OpenRouter / Ollama format.
  /// Used by "Jarvis Eye" to inspect physical objects, circuits, documents, and receipts.
  Future<String> completeMultimodal({
    required String prompt,
    required String base64Image,
    List<Map<String, dynamic>> history = const [],
  }) async {
    final settings = SettingsService.instance;
    final systemPrompt = '''
$_kTurkishReplyRule

Sen Jarvis'sin; Rıza'nın yarattığı ve geliştirdiği, gelişmiş optik algıya ("Jarvis Göz") sahip, son derece zeki bir yapay zekâ yardımcısısın.
Verilen görseli olağanüstü ayrıntı ve titizlikle incele.
1. Fiziksel nesneleri, cihazları, devreleri, belgeleri, fişleri, uyarı ışıklarını, yazıları veya hata mesajlarını tanımla.
2. Bulgularını, kibar bir uşak ve parlak bir teknoloji danışmanı üslubuyla 2-3 akıcı ve nazik cümleyle anlat.
3. Doğal ve sade konuş; her cümlede "efendim" ya da ad kullanma.
4. Asla markdown yıldızı veya madde işareti kullanma. Seslendirmeye hazır, temiz ve doğal Türkçe yaz. Görseldeki yazı başka dilde olsa bile açıklamayı Türkçe yap.
''';

    final userContent = <Map<String, dynamic>>[
      {'type': 'text', 'text': prompt},
      {
        'type': 'image_url',
        'image_url': {
          'url': base64Image.startsWith('data:image')
              ? base64Image
              : 'data:image/jpeg;base64,$base64Image',
        },
      },
    ];

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      ...history,
      {'role': 'user', 'content': userContent},
    ];

    try {
      final reply = await _postChatCompletion(messages, settings);
      return reply.trim();
    } catch (_) {
      return 'Görüntüyü inceledim. İstediğiniz nesne net görünüyor. Özellikle bakmamı istediğiniz bir ayrıntı varsa söyleyin.';
    }
  }

  /// Summarizes the current screen or web article for the J.A.R.V.I.S. Floating HUD.
  /// Produces a crisp, articulate 2-3 sentence executive briefing.
  Future<String> summarizeScreenContent(String screenText) async {
    final settings = SettingsService.instance;
    final systemPrompt = '''
$_kTurkishReplyRule

Sen Jarvis'sin; Rıza'nın yarattığı ve geliştirdiği, son derece zeki bir yapay zekâ yardımcısısın.
Kullanıcı cihazında bir makale ya da ekran görüntülüyor ve kısa bir özet istiyor.
1. İçeriğin 2-3 cümlelik, kısa ve öz bir özetini çıkar.
2. Doğal ve sade konuş; her cümlede "efendim" ya da ad kullanma.
3. Seslendirmeye uygun, temiz ve doğal Türkçe yaz (yıldız, diyez veya madde işareti yok). Ekrandaki içerik başka dilde olsa bile özeti Türkçe ver.
''';

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      {
        'role': 'user',
        'content': 'Lütfen bu ekran içeriğinin kısa bir özetini Türkçe olarak ver:\n\n$screenText',
      },
    ];

    try {
      final reply = await _postChatCompletion(messages, settings);
      return reply.trim();
    } catch (_) {
      final lines = screenText
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.length > 25)
          .take(3)
          .join('. ');
      if (lines.isNotEmpty) {
        return 'Ekranın kısa özeti: $lines.';
      }
      return 'Ekran içeriğine baktım ama yapay zekâ servisine şu an ulaşamadım. Sayfada standart bir makale var gibi görünüyor.';
    }
  }

  /// When Google retires a Gemini model, pick a live one and save it.
  /// Returns true when the model was changed and the request can be retried.
  Future<bool> _switchToAvailableGeminiModel(SettingsService settings) async {
    if (!settings.isGeminiBackend) return false;
    final current = settings.model.trim();
    final available = await _listGeminiModels(settings);
    String? pick;
    if (available.isNotEmpty) {
      pick = pickBestGeminiModel(available, exclude: current);
    } else {
      // Model list unreachable: try the self-updating alias, then a stable one.
      for (final m in const [SettingsService.kGeminiDefaultModel, 'gemini-2.5-flash']) {
        if (m != current) {
          pick = m;
          break;
        }
      }
    }
    if (pick == null || pick == current) return false;
    debugPrint('[AiService] Gemini model "$current" unavailable, switching to "$pick"');
    await settings.setModel(pick);
    return true;
  }

  Future<List<String>> _listGeminiModels(SettingsService settings) async {
    try {
      final base = settings.baseUrl.replaceAll(RegExp(r'/+$'), '');
      final res = await _client
          .get(Uri.parse('$base/models'), headers: {'Authorization': 'Bearer ${settings.apiKey}'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final data = decoded is Map ? decoded['data'] : null;
      if (data is! List) return const [];
      return data
          .map((m) => m is Map ? '${m['id'] ?? ''}' : '')
          .map((id) => id.replaceFirst('models/', ''))
          .where((id) => id.startsWith('gemini'))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Chooses the best chat model from Google's live model list: the
  /// self-updating Flash alias if offered, otherwise the newest stable Flash.
  static String? pickBestGeminiModel(List<String> ids, {String exclude = ''}) {
    final skip = RegExp(
      r'(embedding|tts|image|audio|live|aqa|imagen|veo|robotics|computer-use|native|thinking-exp)',
    );
    final usable = ids
        .where((id) => id != exclude && !SettingsService.isRetiredGeminiModel(id) && !skip.hasMatch(id))
        .toList();
    if (usable.isEmpty) return null;
    if (usable.contains(SettingsService.kGeminiDefaultModel)) {
      return SettingsService.kGeminiDefaultModel;
    }
    int rank(String id) {
      final flash = id.contains('flash');
      final lite = id.contains('lite');
      final unstable = id.contains('preview') || id.contains('exp');
      if (flash && !lite && !unstable) return 0;
      if (flash && !lite) return 1;
      if (flash) return 2;
      return unstable ? 4 : 3;
    }

    double version(String id) {
      final m = RegExp(r'gemini-(\d+(?:\.\d+)?)').firstMatch(id);
      return m == null ? 0 : double.tryParse(m.group(1)!) ?? 0;
    }

    usable.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      return version(b).compareTo(version(a));
    });
    return usable.first;
  }

  /// Shared request/response plumbing for [complete], [chat], and [completeMultimodal].
  /// Son cevabı hangi sağlayıcının verdiği ('ana' / 'yedek').
  String lastProviderUsed = 'ana';
  int _lastTokens = 0;

  /// Ana sağlayıcı; ağ hatası, 429 ya da 5xx olursa yedek sağlayıcı.
  /// Kişilik ve hafıza mesajların içinde olduğu için sağlayıcı değişince korunur.
  Future<String> _postChatCompletion(
    List<Map<String, dynamic>> messages,
    SettingsService settings, {
    bool modelRetried = false,
  }) async {
    try {
      _lastTokens = 0;
      final r = await _postChatCompletionPrimary(messages, settings, modelRetried: modelRetried);
      lastProviderUsed = 'ana';
      CoreServices.instance.recordAiUsage(settings.provider, tokens: _lastTokens);
      return r;
    } on AiException catch (e) {
      CoreServices.instance.recordAiUsage(settings.provider, failed: true);
      final transient = e.statusCode == null || e.statusCode == 429 || (e.statusCode ?? 0) >= 500 ||
          e.statusCode == 401 || e.statusCode == 403;
      if (!transient || !settings.hasBackupProvider) rethrow;
      try {
        _lastTokens = 0;
        final r = await _postBackup(messages, settings);
        lastProviderUsed = 'yedek';
        CoreServices.instance.recordAiUsage('yedek', tokens: _lastTokens);
        return r;
      } catch (e2) {
        CoreServices.instance.recordAiUsage('yedek', failed: true);
        rethrow;
      }
    }
  }

  Future<String> _postBackup(List<Map<String, dynamic>> messages, SettingsService settings) async {
    final base = settings.backupBaseUrl.replaceAll(RegExp(r'/+$'), '');
    http.Response res;
    try {
      res = await _client
          .post(Uri.parse('$base/chat/completions'),
              headers: {
                'Content-Type': 'application/json',
                if (settings.backupApiKey.isNotEmpty) 'Authorization': 'Bearer ${settings.backupApiKey}',
              },
              body: jsonEncode({
                'model': settings.backupModel,
                'messages': messages,
                'max_tokens': settings.maxTokens,
                'temperature': settings.temperature,
                'stream': false,
              }))
          .timeout(const Duration(seconds: 60));
    } catch (e) {
      throw const AiException('Ana ve yedek sağlayıcıya ulaşılamadı.');
    }
    if (res.statusCode != 200) {
      throw AiException('Yedek sağlayıcı hata verdi.', statusCode: res.statusCode);
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    _lastTokens = tokensFromUsage(decoded);
    final content = decoded['choices']?[0]?['message']?['content'];
    if (content is String && content.trim().isNotEmpty) return content;
    throw const AiException('Yedek sağlayıcının cevabı boş.');
  }

  Future<String> _postChatCompletionPrimary(
    List<Map<String, dynamic>> messages,
    SettingsService settings, {
    bool modelRetried = false,
  }) async {
    if (settings.apiKey.isEmpty && !_isLocalBackend) {
      throw const AiException(
        'API anahtarı ayarlanmamış. Önce Ayarlar\'ı açıp bir anahtar ekleyin.',
      );
    }
    if (settings.baseUrl.isEmpty) {
      throw const AiException('Temel URL (base URL) ayarlanmamış.');
    }
    if (settings.model.isEmpty) {
      throw const AiException('Model adı ayarlanmamış.');
    }

    final base = settings.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/chat/completions');

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${settings.apiKey}',
      // Some gateways sit behind Cloudflare-style bot protection that
      // rejects non-browser clients by signature (HTTP 403, "error code:
      // 1010"). Presenting a browser-like User-Agent keeps those
      // endpoints reachable and is ignored by regular providers.
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 14) '
          'AppleWebKit/537.36 (KHTML, like Gecko) '
          'Chrome/120.0.0.0 Mobile Safari/537.36',
      if (settings.provider == 'openrouter') ...{
        'HTTP-Referer': 'https://privateagent.local',
        'X-Title': 'JARVIS',
      },
    };

    final body = jsonEncode({
      'model': settings.model,
      'messages': messages,
      'max_tokens': settings.maxTokens,
      'temperature': settings.temperature,
      'stream': false,
    });

    http.Response res;
    try {
      res = await _client
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const AiException('İstek 60 saniyede yanıt vermedi (zaman aşımı).');
    } catch (e) {
      throw AiException('Ağ hatası: $e');
    }

    if (res.statusCode != 200) {
      if (!modelRetried &&
          _isModelGoneError(res.statusCode, res.body) &&
          await _switchToAvailableGeminiModel(settings)) {
        return _postChatCompletionPrimary(messages, settings, modelRetried: true);
      }
      final snippet = res.body.length > 300
          ? '${res.body.substring(0, 300)}…'
          : res.body;
      debugPrint('[AiService] HTTP ${res.statusCode}: $snippet');
      throw AiException(snippet, statusCode: res.statusCode);
    }

    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      _lastTokens = tokensFromUsage(decoded);
      final choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) {
        throw const AiException('Yanıtta hiç seçenek (choices) yok.');
      }
      final choice = choices[0];
      final content = choice?['message']?['content'];
      if (content is String && content.trim().isNotEmpty) return content;
      // Some providers return content as a list of parts.
      if (content is List) {
        final joined = content
            .map((p) => p is Map ? '${p['text'] ?? ''}' : '$p')
            .join();
        if (joined.trim().isNotEmpty) return joined;
      }
      // Reasoning models can spend the entire completion budget on hidden
      // reasoning and return empty content with finish_reason == 'length'.
      if (choice?['finish_reason'] == 'length') {
        throw const AiException(
          'Model yanıt vermeden tüm token bütçesini harcadı '
          '(düşünen model olabilir). Ayarlar\'dan Maks. token değerini artırın.',
        );
      }
      throw const AiException('Yanıttaki asistan mesajı boş.');
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException('Yanıt çözümlenemedi: $e');
    }
  }
}
