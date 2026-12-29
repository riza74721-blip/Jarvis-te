import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/live_translator.dart';
import 'ai_service.dart';
import 'voice_service.dart';

/// Canlı iki yönlü tercüman servisi (Madde 83, 96). Çeviri yapay zekâ
/// sağlayıcısıyla yapılır (internet gerekir); konuşmalar kaydedilmez,
/// altyazı yalnızca bu oturumda ekranda durur.
class LiveTranslatorService extends ChangeNotifier {
  LiveTranslatorService._();
  static final LiveTranslatorService instance = LiveTranslatorService._();

  final LiveTranslatorState state = LiveTranslatorState();
  final FlutterTts _tts = FlutterTts();
  bool _ttsReady = false;
  bool _busy = false;
  bool get busy => _busy;

  bool get active => state.active;

  String start(TranslatorLang? other) {
    state.start(other);
    VoiceService.instance.recognitionLocale = state.listenLocale;
    notifyListeners();
    return 'Canlı tercüman açık: sen ${state.mine.tr}, karşı taraf ${state.other.tr}. '
        'Sen konuş, ben çevirip söyleyeyim; sonra karşı tarafı dinlerim. Bitince "tercümanı kapat" de.';
  }

  String stop() {
    final was = state.active;
    state.stop();
    VoiceService.instance.recognitionLocale = 'tr-TR';
    notifyListeners();
    return was ? 'Tercümanı kapattım.' : 'Tercüman zaten kapalı.';
  }

  void setTurn(Speaker s) {
    state.turn = s;
    VoiceService.instance.recognitionLocale = state.listenLocale;
    notifyListeners();
  }

  void setOther(TranslatorLang l) {
    state.other = l;
    VoiceService.instance.recognitionLocale = state.listenLocale;
    notifyListeners();
  }

  /// Bir cümleyi çevirir, altyazıya ekler ve sırayı değiştirir.
  Future<SubtitleLine?> translate(String text) async {
    if (!state.active || text.trim().isEmpty) return null;
    _busy = true;
    notifyListeners();
    try {
      final expected = state.turn;
      final reply = await AiService.instance.chatMessages([
        {'role': 'user', 'content': buildTranslatePrompt(text, state.mine, state.other, expected)},
      ]);
      final r = parseTranslateReply(reply, state.mine, state.other, expected);
      final line = state.record(text, r, DateTime.now());
      VoiceService.instance.recognitionLocale = state.listenLocale;
      return line;
    } catch (e) {
      debugPrint('[LiveTranslator] çeviri hatası: $e');
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Yabancı dildeki çeviriyi telefonun kendi sesiyle söyler; bitene kadar bekler.
  Future<void> speakForeign(String text, TranslatorLang lang) async {
    try {
      if (!_ttsReady) {
        await _tts.awaitSpeakCompletion(true);
        _ttsReady = true;
      }
      await _tts.setLanguage(lang.locale);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[LiveTranslator] seslendirme: $e');
    }
  }
}
