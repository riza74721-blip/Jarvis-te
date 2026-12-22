import 'ai_service.dart';
import 'jarvis_tools_service.dart';

/// Sports scores & match schedules service.
class SportsService {
  SportsService._();
  static final SportsService instance = SportsService._();

  /// Retrieves live sports scores, match updates, or schedules.
  Future<String> getSportsUpdate(String query) async {
    final clean = query.trim();
    final searchQuery = clean.isNotEmpty
        ? '$clean maç sonuçları skor fikstür'
        : 'son dakika spor sonuçları futbol süper lig basketbol';

    // 1. Fetch live web news & records
    final rawData = await JarvisToolsService.instance.searchWeb(searchQuery);

    // 2. Synthesize with AI for articulate, lively sports commentary
    final synthesized = await AiService.instance.answerWithToolResult(
      userQuestion: '$query\n(Yanıtı doğal Türkçeyle ver.)',
      toolResult: rawData,
    );

    return synthesized;
  }
}

