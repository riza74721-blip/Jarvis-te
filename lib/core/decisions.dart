/// Madde 77 — DIGITAL TWIN ve Madde 106 — karar denetimi için yapay zekâ
/// istemleri. JARVIS Rıza'nın yerine karar vermez; yalnızca karşılaştırır.
String digitalTwinPrompt(String question, String context) => '''
Kullanıcı bir karar soruyor: "$question"
Kullanıcı hakkında hafızada bilinenler (yalnızca bunlara dayan):
${context.isEmpty ? '(hafızada ilgili kayıt yok)' : context}

Türkçe, sesli okunacak kısa bir cevap ver (en fazla 110 kelime), şu beş başlıkla:
Muhtemel seçimin: (hafızaya dayanarak; kayıt yoksa "verim yok" de)
Benim önerim:
En ekonomik seçenek:
En düşük riskli seçenek:
Uzun vadede:
Sonunda kararın kendisine ait olduğunu tek cümleyle hatırlat. Hafızada olmayan bilgiyi uydurma.''';

String decisionAuditPrompt(String decision, String goals) => '''
Kullanıcı yeni bir karar veriyor: "$decision"
Hafızadaki hedefleri ve geçmiş kararları:
${goals.isEmpty ? '(kayıt yok)' : goals}

Kararı bu hedeflerle karşılaştır. Çelişki varsa doğrudan söyle ve gerekçesini ver; itiraz etmekten çekinme.
Çelişki yoksa "hedeflerinle çelişmiyor" de. Hafızada kayıt yoksa bunu söyle, uydurma.
Türkçe, en fazla 80 kelime.''';
