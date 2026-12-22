import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'ai_service.dart';
import 'conversational_memory_service.dart';
import 'hermes_evolution_service.dart';
import 'personality_service.dart';
import 'screen_automation_service.dart';
import 'voice_service.dart';

/// Autonomous Form Filling Service for J.A.R.V.I.S.
/// Automatically detects form inputs on screen (in any browser, native app, or webview)
/// and populates them using J.A.R.V.I.S.'s accumulated memory (USER.md and ConversationalMemoryService).
class FormFillingService {
  FormFillingService._();
  static final FormFillingService instance = FormFillingService._();

  final ScreenAutomationService _automation = ScreenAutomationService.instance;
  final ConversationalMemoryService _memory = ConversationalMemoryService.instance;
  final HermesEvolutionService _hermes = HermesEvolutionService.instance;

  /// Executes autonomous form filling on the active foreground window.
  Future<String> fillActiveForm() async {
    final ack = PersonalityService.instance.getFormFillAck();
    await VoiceService.instance.speak(ack);

    try {
      // 1. Dump current accessibility tree
      final nodes = await _automation.dumpScreen();
      if (nodes.isEmpty) {
        return 'Şu anki ekranda hiçbir arayüz öğesi algılayamadım efendim.';
      }

      // 2. Identify editable fields
      final formFields = nodes.where((n) {
        final isEdit = n.isEditable ||
            n.className.toLowerCase().contains('edittext') ||
            n.className.toLowerCase().contains('textinput') ||
            n.className.toLowerCase().contains('autocompletetextview');
        return isEdit;
      }).toList();

      if (formFields.isEmpty) {
        // Fallback: search for input containers or search/text bars
        final fallbackFields = nodes.where((n) {
          final text = '${n.text} ${n.contentDescription}'.toLowerCase();
          final trText = _normTr('${n.text} ${n.contentDescription}');
          return n.isClickable &&
              (text.contains('name') ||
                  text.contains('email') ||
                  text.contains('phone') ||
                  text.contains('address') ||
                  text.contains('enter') ||
                  text.contains('type here') ||
                  _hasTrWord(trText, 'ad|adı|adınız|isim|soyad|e-posta|eposta|telefon|adres|giriniz|girin|buraya yazın|yazınız'));
        }).toList();

        if (fallbackFields.isEmpty) {
          return 'Şu anki ekranda doldurulabilir bir form alanı bulamadım.';
        }
        formFields.addAll(fallbackFields);
      }

      // 3. Extract user knowledge base
      final userKnowledge = buildUserKnowledgeMap();

      // 4. Map each field to appropriate user knowledge
      int filledCount = 0;
      for (final field in formFields) {
        final rawLabel = '${field.text} ${field.contentDescription} ${field.viewId}'.trim();
        final label = rawLabel.toLowerCase();
        final matchedValue = _resolveValueForField(label, userKnowledge, trLabel: _normTr(rawLabel));

        if (matchedValue != null && matchedValue.isNotEmpty) {
          try {
            await _automation.clickNode(field);
            await Future.delayed(const Duration(milliseconds: 300));
            await _automation.typeText(matchedValue);
            await Future.delayed(const Duration(milliseconds: 250));
            filledCount++;
          } catch (e) {
            debugPrint('[FormFillingService] Error populating field "$label": $e');
          }
        }
      }

      if (filledCount == 0) {
        // If heuristic matching didn't catch specific fields, query LLM for mapping
        filledCount = await _aiAssistedFill(formFields, userKnowledge);
      }

      if (filledCount > 0) {
        return PersonalityService.instance.getFormFillCompletion(filledCount);
      } else {
        return 'Ekranda form alanları buldum ama bunlara uyan profil bilgilerini belirleyemedim.';
      }
    } catch (e) {
      debugPrint('[FormFillingService] Fatal error filling form: $e');
      return 'Formu doldururken bir hata oluştu.';
    }
  }

  /// Builds a profile dictionary from USER.md and long-term memory facts.
  Map<String, String> buildUserKnowledgeMap() {
    final map = <String, String>{
      'name': 'Alex Stark',
      'first_name': 'Alex',
      'last_name': 'Stark',
      'email': 'alex.stark@gmail.com',
      'phone': '+1 555-0199',
      'address': '10880 Malibu Point',
      'city': 'Malibu',
      'state': 'California',
      'country': 'United States',
      'zip': '90265',
      'postal_code': '90265',
      'company': 'Stark Industries',
      'job_title': 'Chief Engineer',
    };

    // Extract facts from ConversationalMemoryService
    for (final fact in _memory.facts) {
      final f = fact.fact.toLowerCase();
      if (f.contains('name is')) {
        map['name'] = fact.fact.split('name is').last.trim();
      } else if (f.contains('email is')) {
        map['email'] = fact.fact.split('email is').last.trim();
      } else if (f.contains('phone is') || f.contains('number is')) {
        map['phone'] = fact.fact.split(RegExp(r'(phone|number)\s+is')).last.trim();
      } else if (f.contains('lives in') || f.contains('city is')) {
        map['city'] = fact.fact.split(RegExp(r'(lives in|city is)')).last.trim();
      } else if (f.contains('address is')) {
        map['address'] = fact.fact.split('address is').last.trim();
      } else {
        // Turkish memory facts ("benim adım Rıza", "e-postam ...", "telefonum ...", "adresim ...", "şehrim ...")
        final tf = _normTr(fact.fact);
        final trRules = <String, RegExp>{
          'name': RegExp(r'(?:benim adım|adım|kullanıcının adı|ad soyadım)\s*[:\-]?\s*(.+)', unicode: true),
          'email': RegExp(r'(?:e-posta adresim|e-postam|eposta adresim|epostam|mail adresim)\s*[:\-]?\s*(.+)', unicode: true),
          'phone': RegExp(r'(?:telefon numaram|telefonum|cep numaram|numaram)\s*[:\-]?\s*(.+)', unicode: true),
          'address': RegExp(r'(?:adresim|ev adresim)\s*[:\-]?\s*(.+)', unicode: true),
          'city': RegExp(r'(?:yaşadığım şehir|şehrim|yaşadığım yer)\s*[:\-]?\s*(.+)', unicode: true),
        };
        for (final entry in trRules.entries) {
          final m = entry.value.firstMatch(tf);
          if (m != null) {
            // Take the value from the original text (keeps the user's casing).
            final g = m.group(1)!;
            final start = m.end - g.length;
            final value = (start >= 0 && m.end <= fact.fact.length)
                ? fact.fact.substring(start, m.end).trim()
                : g.trim();
            if (value.isNotEmpty) map[entry.key] = value;
            break;
          }
        }
      }
    }

    // Extract from USER.md
    final userMd = _hermes.userMd;
    final lines = userMd.split('\n');
    for (final line in lines) {
      final clean = line.replaceAll(RegExp(r'^[*\-#\s]+'), '').trim();
      final trClean = _normTr(clean);
      if (trClean.startsWith('ad soyad:') || trClean.startsWith('isim:') || trClean.startsWith('ad:') || trClean.startsWith('adı:')) {
        map['name'] = clean.substring(clean.indexOf(':') + 1).trim();
        continue;
      } else if (trClean.startsWith('e-posta:') || trClean.startsWith('eposta:')) {
        map['email'] = clean.substring(clean.indexOf(':') + 1).trim();
        continue;
      } else if (trClean.startsWith('telefon:')) {
        map['phone'] = clean.substring(clean.indexOf(':') + 1).trim();
        continue;
      } else if (trClean.startsWith('şehir:') || trClean.startsWith('konum:')) {
        map['city'] = clean.split(':').last.trim();
        continue;
      }
      if (clean.toLowerCase().startsWith('name:')) {
        map['name'] = clean.substring(5).trim();
      } else if (clean.toLowerCase().startsWith('email:')) {
        map['email'] = clean.substring(6).trim();
      } else if (clean.toLowerCase().startsWith('phone:')) {
        map['phone'] = clean.substring(6).trim();
      } else if (clean.toLowerCase().startsWith('location:') || clean.toLowerCase().startsWith('city:')) {
        map['city'] = clean.split(':').last.trim();
      }
    }

    return map;
  }

  /// Resolves the corresponding profile value based on the field's label or hint.
  String? _resolveValueForField(String label, Map<String, String> userKnowledge, {String trLabel = ''}) {
    // Turkish form labels (checked first, with word boundaries so English words like
    // "email"/"accept"/"confirmation" are not caught by short Turkish tokens).
    if (trLabel.isNotEmpty) {
      final trValue = _resolveTurkishField(trLabel, userKnowledge);
      if (trValue != null) return trValue;
    }
    if (label.contains('first name') || label.contains('given name') || label.contains('fname')) {
      return userKnowledge['first_name'] ?? userKnowledge['name']?.split(' ').first;
    }
    if (label.contains('last name') || label.contains('surname') || label.contains('family name') || label.contains('lname')) {
      return userKnowledge['last_name'] ?? userKnowledge['name']?.split(' ').last;
    }
    if (label.contains('full name') || (label.contains('name') && !label.contains('user') && !label.contains('file'))) {
      return userKnowledge['name'];
    }
    if (label.contains('email') || label.contains('mail')) {
      return userKnowledge['email'];
    }
    if (label.contains('phone') || label.contains('mobile') || label.contains('tel') || label.contains('cell')) {
      return userKnowledge['phone'];
    }
    if (label.contains('address') || label.contains('street')) {
      return userKnowledge['address'];
    }
    if (label.contains('city') || label.contains('town')) {
      return userKnowledge['city'];
    }
    if (label.contains('state') || label.contains('province')) {
      return userKnowledge['state'];
    }
    if (label.contains('zip') || label.contains('postal') || label.contains('pincode') || label.contains('pin code')) {
      return userKnowledge['zip'] ?? userKnowledge['postal_code'];
    }
    if (label.contains('country')) {
      return userKnowledge['country'];
    }
    if (label.contains('company') || label.contains('organization')) {
      return userKnowledge['company'];
    }
    if (label.contains('title') || label.contains('role') || label.contains('occupation')) {
      return userKnowledge['job_title'];
    }
    return null;
  }

  /// Turkish label → profile value.
  String? _resolveTurkishField(String tr, Map<String, String> userKnowledge) {
    if (_hasTrWord(tr, 'ad soyad|ad-soyad|adı soyadı|adınız soyadınız|isim soyisim|tam ad|tam adınız')) {
      return userKnowledge['name'];
    }
    if (_hasTrWord(tr, 'soyad|soyadı|soyadınız|soyisim|soyisminiz')) {
      return userKnowledge['last_name'] ?? userKnowledge['name']?.split(' ').last;
    }
    if (_hasTrWord(tr, 'e-posta|eposta|e-mail|mail adresi')) {
      return userKnowledge['email'];
    }
    if (_hasTrWord(tr, 'telefon|cep|gsm|cep telefonu')) {
      return userKnowledge['phone'];
    }
    if (_hasTrWord(tr, 'posta kodu|posta kodunuz')) {
      return userKnowledge['zip'] ?? userKnowledge['postal_code'];
    }
    if (_hasTrWord(tr, 'adres|adresiniz|sokak|cadde|mahalle')) {
      return userKnowledge['address'];
    }
    if (_hasTrWord(tr, 'şehir|il|ilçe')) {
      return userKnowledge['city'];
    }
    if (_hasTrWord(tr, 'eyalet')) {
      return userKnowledge['state'];
    }
    if (_hasTrWord(tr, 'ülke|ülkeniz')) {
      return userKnowledge['country'];
    }
    if (_hasTrWord(tr, 'şirket|firma|kurum')) {
      return userKnowledge['company'];
    }
    if (_hasTrWord(tr, 'unvan|ünvan|meslek|görev|pozisyon')) {
      return userKnowledge['job_title'];
    }
    if (_hasTrWord(tr, 'ad|adı|adınız|adiniz')) {
      return userKnowledge['first_name'] ?? userKnowledge['name']?.split(' ').first;
    }
    if (_hasTrWord(tr, 'isim|isminiz|kullanıcı adı')) {
      return userKnowledge['name'];
    }
    return null;
  }

  /// Whole-word Turkish match (one of the `|`-separated words, not inside another word).
  static bool _hasTrWord(String text, String alternatives) {
    return RegExp('(^|[^a-z0-9çğıöşü])(?:$alternatives)(?![a-z0-9çğıöşü])', unicode: true).hasMatch(text);
  }

  /// Turkish-safe lowercase (İ→i, I→ı, strips combining dot U+0307).
  static String _normTr(String s) => s
      .replaceAll('İ', 'i')
      .replaceAll('I', 'ı')
      .toLowerCase()
      .replaceAll('\u0307', '');

  /// AI-assisted fallback when standard label heuristics do not match.
  Future<int> _aiAssistedFill(List<dynamic> fields, Map<String, String> userKnowledge) async {
    try {
      final fieldSummaries = fields.map((f) => {
            'index': f.index,
            'text': f.text,
            'hint': f.contentDescription,
            'id': f.viewId,
          }).toList();

      final prompt = '''
Here are form fields detected on an Android screen:
${jsonEncode(fieldSummaries)}

Here is user profile data:
${jsonEncode(userKnowledge)}

Match each field index to the user profile value that should be typed into it.
Return ONLY valid JSON array in this format:
[{"index": 0, "value": "John"}, {"index": 1, "value": "john@gmail.com"}]
''';

      final response = await AiService.instance.chat(message: prompt);
      final jsonMatch = RegExp(r'\[[\s\S]*\]').firstMatch(response);
      if (jsonMatch == null) return 0;

      final decoded = jsonDecode(jsonMatch.group(0)!);
      if (decoded is! List) return 0;

      int count = 0;
      for (final item in decoded) {
        if (item is Map) {
          final idx = item['index'] as int?;
          final val = item['value']?.toString() ?? '';
          if (idx != null && val.isNotEmpty) {
            final node = fields.cast<dynamic>().firstWhere((f) => f.index == idx, orElse: () => null);
            if (node != null) {
              await _automation.clickNode(node);
              await Future.delayed(const Duration(milliseconds: 300));
              await _automation.typeText(val);
              await Future.delayed(const Duration(milliseconds: 250));
              count++;
            }
          }
        }
      }
      return count;
    } catch (_) {
      return 0;
    }
  }
}
