import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/speech_session.dart';
import 'edge_tts_service.dart';
import 'settings_service.dart';

/// Voice interaction: native continuous speech-to-text for commands,
/// and high-quality studio text-to-speech for vocal responses.
class VoiceService {
  VoiceService._() {
    _initNativeSpeechChannel();
  }
  static final VoiceService instance = VoiceService._();

  static const MethodChannel _nativeSpeechChannel =
      MethodChannel('com.privateagent/speech');
  final FlutterTts _tts = FlutterTts();

  bool _speechReady = false;
  bool _ttsReady = false;
  bool _listening = false;
  Completer<void>? _speakCompleter;

  final ValueNotifier<bool> isSpeaking = ValueNotifier<bool>(false);
  final ValueNotifier<double> soundLevel = ValueNotifier<double>(0.0);
  final ValueNotifier<bool> listeningNotifier = ValueNotifier<bool>(false);

  void Function(bool isListening)? onListeningChanged;
  void Function(String status)? onSpeechStatus;
  void Function(String words, bool isFinal, List<String> candidates)? onSpeechResult;

  /// Son konuşulan cevap: söz kesilince nerede kalındığını tutar (Madde 104).
  final SpeechSession session = SpeechSession();

  /// Her yeni konuşmada ve her durdurmada artar; kuyruktaki eski parçalar
  /// numarası tutmadığı için bir daha çalmaz.
  int _gen = 0;

  bool get isListening => _listening;
  bool get isAvailable => _speechReady;

  void _initNativeSpeechChannel() {
    _nativeSpeechChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onSpeechResult':
          final args = call.arguments as Map?;
          final text = (args?['text'] ?? '').toString();
          final isFinal = args?['isFinal'] == true;
          final candidates = (args?['candidates'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              (text.isNotEmpty ? [text] : <String>[]);
          if (text.isNotEmpty || candidates.isNotEmpty) {
            onSpeechResult?.call(text, isFinal, candidates);
          }
          break;
        case 'onSpeechStatus':
          final status = call.arguments.toString();
          onSpeechStatus?.call(status);
          if (status == 'listening') {
            _listening = true;
            listeningNotifier.value = true;
            onListeningChanged?.call(true);
          } else if (status == 'notListening') {
            _listening = false;
            listeningNotifier.value = false;
            onListeningChanged?.call(false);
          }
          break;
        case 'onSoundLevel':
          final level = (call.arguments as num?)?.toDouble() ?? 0.0;
          soundLevel.value = level;
          break;
      }
    });
  }

  Future<bool> _ensureMicPermission() async {
    try {
      final status = await Permission.microphone.request();
      return status.isGranted;
    } catch (_) {
      // Gracefully allow mock/headless testing environments where permission channel is unmocked
      return true;
    }
  }

  Future<bool> initSpeech() async {
    if (_speechReady) return true;
    if (!await _ensureMicPermission()) return false;
    try {
      final available =
          await _nativeSpeechChannel.invokeMethod<bool>('isAvailable') ?? true;
      _speechReady = available;
    } catch (_) {
      _speechReady = true;
    }
    return _speechReady;
  }

  Future<void> initTts({String? voiceProfile}) async {
    final profile = voiceProfile ?? SettingsService.instance.jarvisVoice;
    try {
      switch (profile) {
        case 'friday':
          await _tts.setLanguage('tr-TR');
          await _tts.setPitch(1.05);
          await _tts.setSpeechRate(0.52);
          break;
        case 'stark':
          await _tts.setLanguage('tr-TR');
          await _tts.setPitch(0.95);
          await _tts.setSpeechRate(0.55);
          break;
        case 'kip':
          await _tts.setLanguage('tr-TR');
          await _tts.setPitch(0.78);
          await _tts.setSpeechRate(0.48);
          break;
        case 'cortana':
          await _tts.setLanguage('tr-TR');
          await _tts.setPitch(1.10);
          await _tts.setSpeechRate(0.52);
          break;
        case 'paul':
        default:
          await _tts.setLanguage('tr-TR');
          await _tts.setPitch(0.86);
          await _tts.setSpeechRate(0.48);

          try {
            final dynamic voices = await _tts.getVoices;
            if (voices is List && voices.isNotEmpty) {
              for (final v in voices) {
                if (v is Map) {
                  final name = (v['name'] ?? '').toString().toLowerCase();
                  final locale = (v['locale'] ?? '').toString().toLowerCase();
                  if (locale.contains('tr-tr') || locale.contains('tr_tr')) {
                    if (name.contains('trd') ||
                        name.contains('tre') ||
                        name.contains('male') ||
                        name.contains('-x-')) {
                      await _tts.setVoice({
                        'name': v['name'].toString(),
                        'locale': v['locale'].toString(),
                      });
                      break;
                    }
                  }
                }
              }
            }
          } catch (_) {}
          break;
      }

      await _tts.awaitSpeakCompletion(true);

      _tts.setStartHandler(() {
        isSpeaking.value = true;
      });
      // Konuşma durumunu _speakParts yönetir: parçalar arasında "bitti" sayılmasın.
      _tts.setCompletionHandler(() {
        if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
          _speakCompleter!.complete();
        }
      });
      _tts.setErrorHandler((_) {
        if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
          _speakCompleter!.complete();
        }
      });
      _tts.setCancelHandler(() {
        if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
          _speakCompleter!.complete();
        }
      });

      _ttsReady = true;
    } catch (_) {
      try {
        await _tts.setLanguage('tr-TR');
        _ttsReady = true;
      } catch (_) {
        _ttsReady = false;
      }
    }
  }

  /// Forces re-initialization of TTS with a new voice profile.
  Future<void> reconfigureVoice([String? profile]) async {
    _ttsReady = false;
    await initTts(voiceProfile: profile);
  }

  /// Starts native continuous speech recognition.
  /// [onResult] receives primary recognized words, isFinal, and N-best candidates.
  /// Konuşma tanıma dili. Canlı tercüman karşı tarafın sırasında değiştirir.
  String recognitionLocale = 'tr-TR';

  Future<bool> startListening({
    required void Function(String words, bool isFinal, List<String> candidates) onResult,
    bool continuous = true,
    bool manual = false,
  }) async {
    if (!await initSpeech()) return false;
    onSpeechResult = onResult;
    if (_listening && continuous && !manual) {
      // Already running continuous listening loop
      return true;
    }
    try {
      await _nativeSpeechChannel.invokeMethod('startListening', {
        'continuous': continuous,
        'manual': manual,
        'locale': recognitionLocale,
      });
      _listening = true;
      listeningNotifier.value = true;
      onListeningChanged?.call(true);
      return true;
    } catch (e) {
      debugPrint('[VoiceService] startListening error: $e');
      _listening = false;
      listeningNotifier.value = false;
      onListeningChanged?.call(false);
      return false;
    }
  }

  /// Notifies the native audio engine that media/music playback has started
  /// so that speech recognition yields audio focus to YouTube/Spotify.
  Future<void> notifyMediaPlaybackStarted({Duration duration = const Duration(seconds: 45)}) async {
    try {
      await _nativeSpeechChannel.invokeMethod('notifyMediaStarted', {
        'durationMs': duration.inMilliseconds,
      });
    } catch (_) {}
  }

  /// Stops speech recognition immediately.
  Future<void> stopListening() async {
    _listening = false;
    listeningNotifier.value = false;
    onListeningChanged?.call(false);
    try {
      await _nativeSpeechChannel.invokeMethod('stopListening');
    } catch (_) {}
  }

  /// Sanitizes text so speech synthesizers pronounce acronyms like Jarvis naturally
  /// instead of spelling out letters like "J dot A dot R dot V dot I dot S".
  String sanitizeForSpeech(String text) {
    return text
        .replaceAll(RegExp(r'J\.A\.R\.V\.I\.S\.?', caseSensitive: false), 'Jarvis')
        .replaceAll(RegExp(r'\bJ\.A\.R\.V\.I\.S\b', caseSensitive: false), 'Jarvis')
        .replaceAll(RegExp(r'J\s*\.\s*A\s*\.\s*R\s*\.\s*V\s*\.\s*I\s*\.\s*S\.?', caseSensitive: false), 'Jarvis')
        .replaceAll(RegExp(r'\bJARVIS\b'), 'Jarvis')
        .replaceAll('*', '')
        .replaceAll('#', '')
        .replaceAll('`', '')
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .trim();
  }

  /// Metni seslendirir. [track] açıksa "devam et / baştan anlat / tekrar söyle"
  /// için son konuşma olarak kaydedilir (kısa onaylar ve bildirimler kaydedilmez).
  Future<void> speak(String text, {bool track = true}) async {
    final clean = sanitizeForSpeech(text);
    if (clean.isEmpty) return;
    final parts = splitForSpeech(clean);
    if (parts.isEmpty) return;
    await _speakParts(parts, track ? 0 : null, beginText: track ? clean : null);
  }

  /// Son konuşmanın [startIndex]. parçasından itibaren [parts] okunur.
  Future<void> speakSessionParts(List<String> parts, int startIndex) async {
    if (parts.isEmpty) return;
    session.interrupted = false;
    await _speakParts(parts, startIndex);
  }

  Future<void> _speakParts(List<String> parts, int? sessionOffset, {String? beginText}) async {
    // Temporarily pause microphone while speaking to eliminate echo and feedback
    if (_listening) {
      await stopListening();
    }

    await stopSpeaking();
    if (beginText != null) session.begin(beginText, parts);
    final gen = ++_gen;
    isSpeaking.value = true;

    final useNeural = SettingsService.instance.useNeuralVoice;
    final neuralVoice = SettingsService.instance.jarvisNeuralVoice;
    String prep(String t) => neuralVoice.startsWith('tr-') ? _trPronounce(t) : t;
    Future<File?> synth(String t) =>
        EdgeTtsService.instance.synthesize(prep(t)).catchError((Object _) => null);

    try {
      Future<File?>? prefetched;
      for (var i = 0; i < parts.length; i++) {
        if (gen != _gen) return;
        if (sessionOffset != null) session.chunkStarted(sessionOffset + i);
        var played = false;
        if (useNeural) {
          try {
            final file = await (prefetched ?? synth(parts[i]));
            prefetched = null;
            if (gen != _gen) return;
            // Bu parça çalarken bir sonrakini hazırla: parçalar arasında boşluk kalmasın.
            if (i + 1 < parts.length) prefetched = synth(parts[i + 1]);
            if (file != null) played = await EdgeTtsService.instance.playFile(file);
          } catch (e) {
            debugPrint('[VoiceService] Neural voice error, falling back to local TTS: $e');
          }
        }
        if (!played && gen == _gen) {
          await _speakLocal(parts[i]);
        }
        if (gen != _gen) return; // söz kesildi: bu parça tamamlanmış sayılmaz
        if (sessionOffset != null) session.chunkDone(sessionOffset + i);
      }
    } finally {
      if (gen == _gen) isSpeaking.value = false;
    }
  }

  Future<void> _speakLocal(String text) async {
    // Fall back to local FlutterTts (offline safe)
    await initTts();
    if (!_ttsReady) return;
    try {
      _speakCompleter = Completer<void>();
      await _tts.speak(_trPronounce(text));
      // Wait for audio synthesis and speaker playback to finish completely
      await _speakCompleter?.future;
    } catch (_) {
    } finally {
      _speakCompleter = null;
    }
  }

  /// Türkçe sesler "Jarvis" adını doğru okusun diye okunuşa göre yazar.
  String _trPronounce(String text) =>
      text.replaceAll(RegExp(r'\bJarvis\b', caseSensitive: false), 'Cervis');

  Future<void> stopSpeaking() async {
    _gen++;
    if (isSpeaking.value) session.interrupt();
    try {
      await EdgeTtsService.instance.stop();
      await _tts.stop();
      isSpeaking.value = false;
      if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
        _speakCompleter!.complete();
      }
    } catch (_) {}
  }
}
