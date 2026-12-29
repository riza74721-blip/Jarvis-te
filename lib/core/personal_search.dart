import '../comm/turkish_text.dart';

/// Madde 98 — kişisel arama. İzin verilen cihaz içi kaynaklarda arar ve her
/// sonucun kaynağını ve tarihini gösterir. Fotoğraf, belge, e-posta ve ekran
/// görüntüsü araması henüz yok; kullanıcıya böyle söylenir.
class SearchDoc {
  final String source; // hafıza, not, yapılacak, sohbet arşivi, mekân, fikir
  final DateTime? at;
  final String text;
  const SearchDoc(this.source, this.at, this.text);
}

class PersonalHit {
  final SearchDoc doc;
  final double score;
  const PersonalHit(this.doc, this.score);
}

const _stop = {'ve', 'ile', 'bir', 'bu', 'su', 'o', 'ne', 'icin', 'gibi', 'mi', 'mu', 'de', 'da', 'ki', 'hakkinda'};

List<String> _terms(String s) =>
    trFold(s).replaceAll(RegExp(r"[^a-z0-9 ]"), ' ').split(RegExp(r'\s+')).where((w) => w.length > 1 && !_stop.contains(w)).toList();

/// Türkçe ekleri hesaba katmak için önek eşleşmesi (en az 4 harf).
bool _match(String term, String word) {
  if (word == term) return true;
  final n = term.length < word.length ? term.length : word.length;
  if (n < 4) return false;
  return word.startsWith(term.substring(0, n)) || term.startsWith(word.substring(0, n));
}

List<PersonalHit> personalSearch(String query, Iterable<SearchDoc> docs, {int limit = 5}) {
  final q = _terms(query);
  if (q.isEmpty) return const [];
  final hits = <PersonalHit>[];
  for (final d in docs) {
    final words = _terms(d.text);
    if (words.isEmpty) continue;
    var found = 0;
    for (final t in q) {
      if (words.any((w) => _match(t, w))) found++;
    }
    if (found == 0) continue;
    hits.add(PersonalHit(d, found / q.length));
  }
  hits.sort((a, b) {
    final c = b.score.compareTo(a.score);
    if (c != 0) return c;
    return (b.doc.at ?? DateTime(0)).compareTo(a.doc.at ?? DateTime(0));
  });
  return hits.where((h) => h.score >= 0.5).take(limit).toList();
}

String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String personalSearchSummary(String query, List<PersonalHit> hits) {
  const missing = 'Fotoğraf, belge ve e-postalarda henüz arama yapamıyorum.';
  if (hits.isEmpty) return '"$query" için hafızada, notlarda, yapılacaklarda, eşya yerlerinde ve fikirlerde bir şey bulamadım. $missing';
  final b = StringBuffer('${hits.length} sonuç buldum. ');
  for (final h in hits.take(3)) {
    final t = h.doc.text.length > 90 ? '${h.doc.text.substring(0, 90)}…' : h.doc.text;
    b.write('${h.doc.source}${h.doc.at == null ? '' : ', ${_date(h.doc.at!)}'}: $t. ');
  }
  return b.toString().trim();
}
