import 'dart:async';
import 'package:flutter/foundation.dart';
import 'ai_service.dart';
import 'calendar_reminder_service.dart';
import 'jarvis_tools_service.dart';
import 'message_drafting_service.dart';
import 'notes_knowledge_service.dart';
import 'system_control_service.dart';
import 'todo_service.dart';

/// Single atomic task extracted from a chaotic user brain dump.
class DecoupledTask {
  final String type; // reminder, draft, todo, note, calculate, system
  final String description;
  final Map<String, dynamic> params;
  String executionStatus;
  String? resultSummary;

  DecoupledTask({
    required this.type,
    required this.description,
    required this.params,
    this.executionStatus = 'pending',
    this.resultSummary,
  });
}

/// 🧠 "Chaotic Brain Dump" Multi-Task Decoupler Service (The 30-Second Life Sorter)
///
/// Disassembles rambling, unstructured streams of multiple simultaneous requests
/// into discrete parallel tasks, dispatches them across system services,
/// and returns a unified executive resolution summary.
class MultiTaskDecouplerService extends ChangeNotifier {
  MultiTaskDecouplerService._();
  static final MultiTaskDecouplerService instance = MultiTaskDecouplerService._();

  bool _isProcessing = false;
  List<DecoupledTask> _lastExecutedTasks = [];

  bool get isProcessing => _isProcessing;
  List<DecoupledTask> get lastExecutedTasks => List.unmodifiable(_lastExecutedTasks);

  /// Checks if query is likely a chaotic multi-task brain dump.
  bool isMultiTaskDump(String text) {
    final lower = _trFold(text);
    if (lower.startsWith('brain dump') ||
        lower.startsWith('beyin dokumu') ||
        lower.startsWith('coklu gorev') ||
        lower.startsWith('hepsini yap:') ||
        lower.startsWith('process this dump') ||
        lower.startsWith('decouple:') ||
        lower.startsWith('multitask:') ||
        lower.startsWith('multi-task:') ||
        lower.startsWith('multi task ')) {
      return true;
    }

    // Check for multiple distinct imperative verbs
    int verbCount = 0;
    // English keywords use whole-word matches; Turkish keywords (ASCII-folded,
    // see _trFold) are prefix matches because Turkish adds suffixes.
    if (RegExp(r'\b(remind|schedule|calendar)\b').hasMatch(lower) ||
        RegExp(r'\b(hatirlat|takvim|randevu)').hasMatch(lower)) {
      verbCount++;
    }
    if (RegExp(r'\b(draft|text|whatsapp|email|message)\b').hasMatch(lower) ||
        RegExp(r'\b(mesaj|sms|e-posta|eposta|mail)').hasMatch(lower)) {
      verbCount++;
    }
    if (RegExp(r'\b(todo|to-do|task|buy|list)\b').hasMatch(lower) ||
        RegExp(r'\b(yapilacak|gorev|liste|satin al|alisveris)').hasMatch(lower)) {
      verbCount++;
    }
    if (RegExp(r'\b(note|write down|remember that)\b').hasMatch(lower) ||
        RegExp(r'\b(not al|not et|not tut|not yaz|notlara|unutma|aklinda tut)').hasMatch(lower)) {
      verbCount++;
    }
    if (RegExp(r'\b(calculate|math|percent|tip)\b').hasMatch(lower) ||
        RegExp(r'\b(hesapla|yuzde|bahsis|kac eder)').hasMatch(lower)) {
      verbCount++;
    }
    if (RegExp(r'\b(flashlight|torch|volume|brightness|mute|screenshot)\b').hasMatch(lower) ||
        RegExp(r'\b(fener|sesi|sesini|ses seviyesi|parlaklik|sessize|ekran goruntusu)').hasMatch(lower)) {
      verbCount++;
    }

    return verbCount >= 2 &&
        (lower.contains(' and ') ||
            lower.contains(', ') ||
            lower.contains(' ve ') ||
            lower.contains(' sonra ') ||
            lower.contains(' ardindan ') ||
            lower.contains(' bir de '));
  }

  /// Deconstructs and executes chaotic voice dump in parallel.
  Future<String> processBrainDump(String rawInput) async {
    _isProcessing = true;
    notifyListeners();

    try {
      final prompt = '''
You are the Chaotic Brain Dump Multi-Task Decoupler module of J.A.R.V.I.S.
Deconstruct the following rambling user statement into discrete atomic tasks.

Allowed task types:
1. "reminder": { "title": "Call Jack", "time": "4:00 PM" }
2. "draft": { "recipient": "Sarah", "platform": "whatsapp", "message": "I'll be 15 minutes late" }
3. "todo": { "title": "Buy milk and eggs", "priority": "medium" }
4. "note": { "title": "Meeting points", "body": "Discuss Q3 goals" }
5. "calculate": { "expression": "25% of 140", "answer": "35 (total 175)" }
6. "system": { "action": "turn on flashlight" }

LANGUAGE RULE: The user speaks Turkish. Write every "description", "title", "body",
"message" and "answer" value in natural Turkish. Keep JSON keys and "type" values
exactly as listed above (English). For "system" tasks write "action" in short English
(e.g. "turn on flashlight", "turn off flashlight", "volume up", "volume down", "mute", "screenshot").

Input:
"""$rawInput"""

Respond ONLY with valid JSON array:
[
  {
    "type": "reminder",
    "description": "Set reminder for Jack at 4:00 PM",
    "params": { "title": "Call Jack", "time": "16:00" }
  },
  ...
]
''';

      final response = await AiService.instance.generateResponse(prompt);
      final parsed = AiService.instance.parseLenientJsonArray(response);

      final tasks = parsed.map((item) {
        final map = item is Map ? item : <String, dynamic>{};
        return DecoupledTask(
          type: (map['type'] ?? 'general').toString().toLowerCase(),
          description: (map['description'] ?? 'Görev').toString(),
          params: map['params'] is Map ? Map<String, dynamic>.from(map['params'] as Map) : {},
        );
      }).toList();

      _lastExecutedTasks = tasks;

      // Execute all decoupled tasks in parallel
      final executionFutures = tasks.map((task) async {
        try {
          switch (task.type) {
            case 'reminder':
              final title = (task.params['title'] ?? task.description).toString();
              await CalendarReminderService.instance.addReminder(title);
              task.executionStatus = 'success';
              task.resultSummary = 'Hatırlatıcı kuruldu: $title';
              break;

            case 'draft':
              final recipient = (task.params['recipient'] ?? 'Kişi').toString();
              final msg = (task.params['message'] ?? '').toString();
              await MessageDraftingService.instance.prepareDraft(
                recipient: recipient,
                platform: (task.params['platform'] ?? 'whatsapp').toString(),
                draftText: msg,
              );
              task.executionStatus = 'success';
              task.resultSummary = '$recipient için taslak hazır: "$msg"';
              break;

            case 'todo':
              final title = (task.params['title'] ?? task.description).toString();
              await TodoService.instance.addTodo(title, priority: 'medium');
              task.executionStatus = 'success';
              task.resultSummary = 'Yapılacaklar listesine eklendi: $title';
              break;

            case 'note':
              final title = (task.params['title'] ?? 'Hızlı Not').toString();
              final body = (task.params['body'] ?? task.description).toString();
              await NotesKnowledgeService.instance.addNote(title: title, content: body);
              task.executionStatus = 'success';
              task.resultSummary = 'Not kaydedildi: $title';
              break;

            case 'calculate':
              final ans = (task.params['answer'] ?? task.params['expression'] ?? 'Çözüldü').toString();
              task.executionStatus = 'success';
              task.resultSummary = 'Hesaplama sonucu: $ans';
              break;

            case 'system':
            case 'device':
              final act = _trFold((task.params['action'] ?? task.params['command'] ?? task.description).toString());
              if (act.contains('torch') || act.contains('flashlight') || act.contains('fener')) {
                final turnOn = !act.contains('off') &&
                    !act.contains('disable') &&
                    !act.contains('kapat') &&
                    !act.contains('sondur');
                await JarvisToolsService.instance.setTorch(turnOn);
                task.executionStatus = 'success';
                task.resultSummary = turnOn ? 'El feneri açıldı' : 'El feneri kapatıldı';
              } else if (act.contains('volume up') ||
                  act.contains('louder') ||
                  act.contains('increase volume') ||
                  act.contains('sesi ac') ||
                  act.contains('sesi artir') ||
                  act.contains('sesi yukselt')) {
                await SystemControlService.instance.volumeUp();
                task.executionStatus = 'success';
                task.resultSummary = 'Ses yükseltildi';
              } else if (act.contains('volume down') ||
                  act.contains('quieter') ||
                  act.contains('lower volume') ||
                  act.contains('sesi kis') ||
                  act.contains('sesi azalt') ||
                  act.contains('sesi dusur')) {
                await SystemControlService.instance.volumeDown();
                task.executionStatus = 'success';
                task.resultSummary = 'Ses kısıldı';
              } else if (act.contains('mute') ||
                  act.contains('silence') ||
                  act.contains('sessize') ||
                  act.contains('sesi kapat')) {
                await SystemControlService.instance.setMuted(true);
                task.executionStatus = 'success';
                task.resultSummary = 'Ses kapatıldı';
              } else if (act.contains('screenshot') || act.contains('ekran goruntusu')) {
                await SystemControlService.instance.takeScreenshot();
                task.executionStatus = 'success';
                task.resultSummary = 'Ekran görüntüsü alındı';
              } else {
                task.executionStatus = 'completed';
                task.resultSummary = 'Komut alındı: $act';
              }
              break;

            default:
              task.executionStatus = 'completed';
              task.resultSummary = task.description;
          }
        } catch (e) {
          task.executionStatus = 'failed';
          task.resultSummary = 'Şu görevde hata oluştu: ${task.description}';
        }
      });

      await Future.wait(executionFutures);

      final sb = StringBuffer();
      sb.write('Tüm istekleriniz ayrıştırıldı ve yerine getirildi efendim: ');
      for (int i = 0; i < tasks.length; i++) {
        sb.write('${i + 1}) ${tasks[i].resultSummary}. ');
      }

      return sb.toString().trim();
    } catch (e) {
      return 'İsteğinizi parçalara ayırdım efendim ama uygulama sırasında bir aksilik oldu: $e';
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }
}

/// Lowercases Turkish-aware and folds Turkish letters to ASCII for matching
/// (İ/I/ı → i, ç → c, ğ → g, ö → o, ş → s, ü → u; strips U+0307).
String _trFold(String input) {
  return input
      .replaceAll('İ', 'i')
      .replaceAll('I', 'ı')
      .toLowerCase()
      .replaceAll('\u0307', '')
      .replaceAll('ı', 'i')
      .replaceAll('ç', 'c')
      .replaceAll('ğ', 'g')
      .replaceAll('ö', 'o')
      .replaceAll('ş', 's')
      .replaceAll('ü', 'u')
      .replaceAll('â', 'a')
      .replaceAll('î', 'i')
      .replaceAll('û', 'u');
}
