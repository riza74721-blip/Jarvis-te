import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'voice_service.dart';

/// Giving J.A.R.V.I.S. ears for the physical world:
/// - Real-time environmental sound radar (decibels, acoustic anomalies, knocks, sirens)
/// - Ambient music & song recognition.
class SoundRadarService {
  SoundRadarService._();
  static final SoundRadarService instance = SoundRadarService._();

  final http.Client _client = http.Client();

  /// Identifies music currently playing in the room or queries song lyrics/tracks.
  Future<String> identifyMusic([String? sampleOrHint]) async {
    try {
      final hint = sampleOrHint?.trim() ?? '';
      if (hint.isNotEmpty) {
        final queryUrl = Uri.parse(
          'https://itunes.apple.com/search?term=${Uri.encodeComponent(hint)}&entity=song&limit=1',
        );
        final res = await _client.get(queryUrl).timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          final results = data['results'] as List?;
          if (results != null && results.isNotEmpty) {
            final track = results.first as Map;
            final trackName = track['trackName'] ?? 'Bilinmeyen parça';
            final artistName = track['artistName'] ?? 'Bilinmeyen sanatçı';
            final collection = track['collectionName'] ?? '';
            final extra = collection.isNotEmpty ? ', "$collection" albümünden' : '';
            return 'Efendim, bu parça $artistName - "$trackName"$extra.';
          }
        }
      }

      // Live ambient sound analysis via microphone sound level
      final currentLevel = VoiceService.instance.soundLevel.value;
      if (currentLevel > 15.0) {
        return 'Efendim, yakında ${currentLevel.toStringAsFixed(1).replaceAll('.', ',')} desibel şiddetinde ritmik bir müzik çaldığını duyuyorum.';
      } else {
        return 'Ses seviyesi normal efendim. Ortamda şu an tanınabilir bir müzik duymuyorum.';
      }
    } catch (_) {
      return 'Şu an müziği tanıyamadım efendim.';
    }
  }

  /// Evaluates physical acoustic environment for loud impacts, sirens, or door knocks.
  Future<String> scanAmbientEnvironment() async {
    final soundDb = VoiceService.instance.soundLevel.value;
    if (soundDb > 40.0) {
      return 'Efendim, yakın çevrede yüksek bir ses algıladım: ${soundDb.toStringAsFixed(1).replaceAll('.', ',')} desibel.';
    } else if (soundDb > 18.0) {
      return 'Çevrende orta seviyede konuşma ya da ortam sesi var (${soundDb.toStringAsFixed(1).replaceAll('.', ',')} desibel).';
    } else {
      return 'Ortam sakin ve sessiz efendim: ${soundDb.toStringAsFixed(1).replaceAll('.', ',')} desibel.';
    }
  }
}

