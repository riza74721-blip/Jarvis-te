import 'dart:convert';

import '../comm/turkish_text.dart';

/// Madde 97 — fikir motoru. Yarım fikirler cihazda şifreli saklanır.
class Idea {
  final String id;
  final String text;
  final DateTime createdAt;
  String? analysis; // AI ile geliştirildiyse
  DateTime? analyzedAt;
  bool researched; // internet araştırması yapıldı mı (şimdilik hep false)
  Idea(this.id, this.text, this.createdAt, {this.analysis, this.analyzedAt, this.researched = false});

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': text,
        't': createdAt.millisecondsSinceEpoch,
        if (analysis != null) 'a': analysis,
        if (analyzedAt != null) 'at': analyzedAt!.millisecondsSinceEpoch,
        'r': researched,
      };
  static Idea? fromJson(Object? j) {
    if (j is! Map || j['x'] == null) return null;
    return Idea('${j['id']}', '${j['x']}', DateTime.fromMillisecondsSinceEpoch((j['t'] as num?)?.toInt() ?? 0),
        analysis: j['a'] as String?,
        analyzedAt: j['at'] == null ? null : DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
        researched: j['r'] == true);
  }
}

class IdeaBook {
  final List<Idea> _ideas = [];
  int _seq = 0;
  List<Idea> get ideas => List.unmodifiable(_ideas);

  Idea add(String text, {DateTime? at}) {
    final i = Idea('f${(at ?? DateTime.now()).microsecondsSinceEpoch}${_seq++}', text.trim(), at ?? DateTime.now());
    _ideas.insert(0, i);
    return i;
  }

  /// Fikri metindeki kelimelerle bulur (en çok ortak kelime).
  Idea? find(String query) {
    final q = trFold(query).split(RegExp(r'\s+')).where((w) => w.length > 2).toSet();
    if (q.isEmpty) return _ideas.isEmpty ? null : _ideas.first;
    Idea? best;
    var bestScore = 0;
    for (final i in _ideas) {
      final words = trFold(i.text).split(RegExp(r'\s+'));
      final s = q.where((w) => words.any((x) => x.startsWith(w) || w.startsWith(x) && x.length > 3)).length;
      if (s > bestScore) {
        best = i;
        bestScore = s;
      }
    }
    return best;
  }

  bool remove(String id) {
    final n = _ideas.length;
    _ideas.removeWhere((i) => i.id == id);
    return _ideas.length != n;
  }

  String toJsonString() => jsonEncode(_ideas.map((e) => e.toJson()).toList());
  void loadJsonString(String? s) {
    _ideas.clear();
    if (s == null) return;
    final l = jsonDecode(s);
    if (l is! List) return;
    for (final e in l) {
      final i = Idea.fromJson(e);
      if (i != null) _ideas.add(i);
    }
  }
}

/// AI'dan fikir analizi istemek için istem. Araştırma yapılmadığını söyler.
String ideaPrompt(Idea i, {String context = ''}) => '''
Kullanıcının fikri: "${i.text}"
${context.isEmpty ? '' : 'Kullanıcı hakkında bilinenler:\n$context\n'}
İnternette araştırma yapmadın; bilgin genel bilgidir. Türkçe, kısa maddelerle yaz:
1. Pazar (genel bilgiye göre, kesin rakam uydurma)
2. Benzer işler
3. Başlangıç maliyeti kalemleri (rakam verirsen "tahmini" yaz)
4. Gelir yolları
5. Riskler
6. İlk 3 adım
En fazla 120 kelime.''';
