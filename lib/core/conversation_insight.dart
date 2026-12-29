import '../comm/chat_export_parser.dart';

/// Madde 76 — İNSAN ANALİZİ, yalnızca kullanıcının kendi içe aktardığı
/// sohbetlerden. Ölçülebilir gözlemler üretir (kim ne sıklıkla yazıyor,
/// cevap süreleri, kim başlatıyor). Yalan tespiti, kişilik teşhisi ya da
/// "ne düşünüyor" iddiası YOKTUR. Hepsi cihazda hesaplanır, buluta gitmez.
class ConversationStats {
  final int ownCount;
  final int otherCount;
  final Duration? ownMedianReply;
  final Duration? otherMedianReply;
  final int ownStarts;
  final int otherStarts;
  final double ownQuestionRatio;
  final double otherQuestionRatio;
  final double ownAvgLen;
  final double otherAvgLen;
  final DateTime? first;
  final DateTime? last;
  final int? otherBusiestHour;
  const ConversationStats({
    required this.ownCount,
    required this.otherCount,
    required this.ownMedianReply,
    required this.otherMedianReply,
    required this.ownStarts,
    required this.otherStarts,
    required this.ownQuestionRatio,
    required this.otherQuestionRatio,
    required this.ownAvgLen,
    required this.otherAvgLen,
    required this.first,
    required this.last,
    required this.otherBusiestHour,
  });

  bool get enough => ownCount >= 5 && otherCount >= 5;
}

/// Bir konuşma yeni "başlamış" sayılır, öncesinde bu kadar sessizlik varsa.
const conversationGap = Duration(hours: 6);

Duration? _median(List<Duration> xs) {
  if (xs.isEmpty) return null;
  xs.sort();
  return xs[xs.length ~/ 2];
}

ConversationStats analyzeConversation(List<ChatMessage> all, bool Function(String sender) isOwner) {
  final msgs = all.where((m) => m.time != null && (m.text.isNotEmpty || m.isMedia || m.isSticker)).toList()
    ..sort((a, b) => a.time!.compareTo(b.time!));
  var own = 0, other = 0, ownQ = 0, otherQ = 0, ownLen = 0, otherLen = 0, ownTxt = 0, otherTxt = 0;
  var ownStarts = 0, otherStarts = 0;
  final ownReplies = <Duration>[], otherReplies = <Duration>[];
  final hours = List<int>.filled(24, 0);
  ChatMessage? prev;
  for (final m in msgs) {
    final mine = isOwner(m.sender);
    if (mine) {
      own++;
    } else {
      other++;
      hours[m.time!.hour]++;
    }
    if (m.text.isNotEmpty) {
      final q = m.text.contains('?');
      if (mine) {
        ownTxt++;
        ownLen += m.text.length;
        if (q) ownQ++;
      } else {
        otherTxt++;
        otherLen += m.text.length;
        if (q) otherQ++;
      }
    }
    if (prev == null || m.time!.difference(prev.time!) >= conversationGap) {
      if (mine) {
        ownStarts++;
      } else {
        otherStarts++;
      }
    } else if (isOwner(prev.sender) != mine) {
      final d = m.time!.difference(prev.time!);
      (mine ? ownReplies : otherReplies).add(d);
    }
    prev = m;
  }
  int? busiest;
  var best = 0;
  for (var h = 0; h < 24; h++) {
    if (hours[h] > best) {
      best = hours[h];
      busiest = h;
    }
  }
  return ConversationStats(
    ownCount: own,
    otherCount: other,
    ownMedianReply: _median(ownReplies),
    otherMedianReply: _median(otherReplies),
    ownStarts: ownStarts,
    otherStarts: otherStarts,
    ownQuestionRatio: ownTxt == 0 ? 0 : ownQ / ownTxt,
    otherQuestionRatio: otherTxt == 0 ? 0 : otherQ / otherTxt,
    ownAvgLen: ownTxt == 0 ? 0 : ownLen / ownTxt,
    otherAvgLen: otherTxt == 0 ? 0 : otherLen / otherTxt,
    first: msgs.isEmpty ? null : msgs.first.time,
    last: msgs.isEmpty ? null : msgs.last.time,
    otherBusiestHour: busiest,
  );
}

String formatDuration(Duration d) {
  if (d.inMinutes < 1) return '1 dakikadan kısa';
  if (d.inMinutes < 60) return '${d.inMinutes} dakika';
  if (d.inHours < 24) return '${d.inHours} saat';
  return '${d.inDays} gün';
}

/// Sesli özet: yalnızca sayılar, yorum yok.
String statsSummary(String name, ConversationStats s) {
  if (!s.enough) {
    return '$name ile içe aktarılmış sohbette gözlem yapacak kadar mesaj yok. '
        'En az beşer mesaj gerekiyor.';
  }
  final b = StringBuffer('$name ile sohbetinden gözlemler, yorum değil: ');
  b.write('Sen ${s.ownCount}, o ${s.otherCount} mesaj yazmış. ');
  if (s.ownMedianReply != null && s.otherMedianReply != null) {
    b.write('Genelde sen ${formatDuration(s.ownMedianReply!)}, o ${formatDuration(s.otherMedianReply!)} içinde cevap veriyor. ');
  }
  b.write('Konuşmaları ${s.ownStarts} kez sen, ${s.otherStarts} kez o başlatmış. ');
  if (s.otherBusiestHour != null) {
    b.write('En çok saat ${s.otherBusiestHour} civarında yazıyor.');
  }
  return b.toString().trim();
}

/// "Elif ile sohbetimizi analiz et", "Kerem'le konuşmalarımızı incele".
String? parseInsightTarget(String folded) {
  final m = RegExp(r'^(.+?)(?: ile|[ ]?(?:la|le|yla|yle)) (?:olan )?(?:sohbet(?:imizi|lerimizi|i)?|konusma(?:mizi|larimizi|yi)?|yazisma(?:mizi|larimizi)?) (?:analiz et|incele|degerlendir|ozetle)$')
      .firstMatch(folded);
  final name = m?.group(1)?.trim();
  if (name == null || name.isEmpty) return null;
  return name;
}
