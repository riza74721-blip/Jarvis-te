import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:private_agent/services/ai_service.dart';
import 'package:private_agent/services/settings_service.dart';

void main() {
  group('Gemini model handling', () {
    test('retired Gemini models are detected', () {
      expect(SettingsService.isRetiredGeminiModel('gemini-2.0-flash'), isTrue);
      expect(SettingsService.isRetiredGeminiModel('models/gemini-1.5-pro'), isTrue);
      expect(SettingsService.isRetiredGeminiModel('gemini-2.0-flash-lite'), isTrue);
      expect(SettingsService.isRetiredGeminiModel('gemini-flash-latest'), isFalse);
      expect(SettingsService.isRetiredGeminiModel('gemini-2.5-flash'), isFalse);
      expect(SettingsService.isRetiredGeminiModel('gemini-3.8-flash'), isFalse);
    });

    test('picks the Flash alias when Google lists it', () {
      final pick = AiService.pickBestGeminiModel([
        'gemini-2.5-flash',
        'gemini-flash-latest',
        'gemini-3.8-flash',
      ]);
      expect(pick, 'gemini-flash-latest');
    });

    test('otherwise picks the newest stable Flash, skipping retired and non-chat models', () {
      final pick = AiService.pickBestGeminiModel([
        'gemini-2.0-flash',
        'gemini-2.5-flash',
        'gemini-3.8-flash',
        'gemini-3.9-flash-preview',
        'gemini-3.8-flash-lite',
        'gemini-embedding-001',
        'gemini-3.8-flash-tts',
      ], exclude: 'gemini-2.0-flash');
      expect(pick, 'gemini-3.8-flash');
    });

    test('saved retired model is migrated on startup', () async {
      SharedPreferences.setMockInitialValues({
        'ai_provider': 'gemini',
        'ai_base_url': 'https://generativelanguage.googleapis.com/v1beta/openai',
        'ai_model': 'gemini-2.0-flash',
      });
      final settings = SettingsService.instance;
      await settings.init();
      expect(settings.model, SettingsService.kGeminiDefaultModel);
    });

    test('errors are shown as short Turkish text, not raw JSON', () {
      const e = AiException('{"error": {"code": 404}}', statusCode: 404);
      expect(e.toString(), contains('model'));
      expect(e.toString(), isNot(contains('{')));
      const k = AiException('quota', statusCode: 429);
      expect(k.toString(), contains('sınır'));
    });
  });
}
