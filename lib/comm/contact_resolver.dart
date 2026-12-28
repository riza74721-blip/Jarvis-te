import 'turkish_text.dart';

/// Rehberdeki bir kişi (yerel model; flutter_contacts'tan doldurulur).
class PhoneContact {
  final String id;
  final String displayName;
  final List<String> phones;
  const PhoneContact({required this.id, required this.displayName, required this.phones});

  @override
  String toString() => '$displayName (${phones.join(', ')})';
}

enum ResolveStatus { found, ambiguous, notFound, noPhone }

class ResolveResult {
  final ResolveStatus status;
  final List<PhoneContact> candidates;
  final String query;
  const ResolveResult(this.status, this.candidates, this.query);
  PhoneContact? get single => status == ResolveStatus.found ? candidates.first : null;
}

/// Türkiye numaralarını WhatsApp'ın beklediği uluslararası biçime çevirir.
/// "0532 123 45 67" → "905321234567", "+90 532..." → "90532...",
/// "532 123 45 67" → "905321234567". Diğer ülke kodları korunur.
String normalizePhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (d.startsWith('+')) return d.substring(1);
  if (d.startsWith('00')) return d.substring(2);
  if (d.startsWith('0') && d.length == 11) return '9$d';
  if (d.length == 10 && d.startsWith('5')) return '90$d';
  return d;
}

/// Sesli komuttaki isimden rehber kişisini bulur. Aynı isimde birden fazla
/// kişi varsa [ResolveStatus.ambiguous] döner: seçim kullanıcıya bırakılır.
class ContactResolver {
  /// Kişi takma adları: kullanıcının elle girdiği "Elif" → kişi kimliği.
  final Map<String, String> aliases;
  ContactResolver({Map<String, String>? aliases}) : aliases = aliases ?? {};

  ResolveResult resolve(String spokenName, List<PhoneContact> contacts) {
    final q = stripNameSuffix(spokenName.trim());
    final fq = trFold(q);
    if (fq.isEmpty) return ResolveResult(ResolveStatus.notFound, const [], q);

    // 1. Kullanıcı tanımlı takma ad
    final aliasId = aliases[fq];
    if (aliasId != null) {
      final hit = contacts.where((c) => c.id == aliasId).toList();
      if (hit.isNotEmpty) return _withPhone(hit, q);
    }

    // 2. Akrabalık sözcüğü (babama → "Babam", "Baba", "Babacım")
    final kin = kinshipRoot(q);
    if (kin != null) {
      final labels = kinshipWords[kin]!;
      final hit = contacts.where((c) {
        final n = trFold(c.displayName);
        return labels.any((l) => n == l || n.split(' ').contains(l));
      }).toList();
      if (hit.isNotEmpty) return _withPhone(hit, q);
    }

    // 3-4. Tam ad, sonra ad sözcükleri ("Elif" → "Elif Yılmaz"); kesme
    // işareti düşmüşse ek adaylarıyla ("Elife" → "Elif").
    final tokens = q.split(RegExp(r'\s+'));
    final lastStems = nameStems(tokens.last);
    for (final stem in lastStems) {
      final cand = trFold([...tokens.take(tokens.length - 1), stem].join(' '));
      final exact = contacts.where((c) => trFold(c.displayName) == cand).toList();
      if (exact.isNotEmpty) return _withPhone(exact, q);
      final words = cand.split(RegExp(r'\s+'));
      final byWord = contacts.where((c) {
        final parts = trFold(c.displayName).split(RegExp(r'[\s\-_.]+'));
        return words.every(parts.contains);
      }).toList();
      if (byWord.isNotEmpty) return _withPhone(byWord, q);
    }

    // 5. Önek (konuşma tanıma eki yuttuysa): "azr" → yalnızca tek aday varsa
    if (fq.length >= 3) {
      final prefix = contacts
          .where((c) => trFold(c.displayName).split(' ').any((p) => p.startsWith(fq)))
          .toList();
      if (prefix.length == 1) return _withPhone(prefix, q);
      if (prefix.length > 1) return ResolveResult(ResolveStatus.ambiguous, prefix, q);
    }
    return ResolveResult(ResolveStatus.notFound, const [], q);
  }

  ResolveResult _withPhone(List<PhoneContact> hits, String q) {
    final withPhone = hits.where((c) => c.phones.isNotEmpty).toList();
    if (withPhone.isEmpty) return ResolveResult(ResolveStatus.noPhone, hits, q);
    // Aynı kişinin birden fazla numarası tek kişi sayılır; farklı kişiler belirsiz.
    final ids = withPhone.map((c) => c.id).toSet();
    if (ids.length > 1) return ResolveResult(ResolveStatus.ambiguous, withPhone, q);
    return ResolveResult(ResolveStatus.found, [withPhone.first], q);
  }

  /// "1", "birinci", "ikincisi", "Yılmaz olan" gibi seçim cevabını çözer.
  static PhoneContact? pickFromAnswer(String answer, List<PhoneContact> options) {
    final a = trFold(answer);
    const ordinals = {
      'bir': 0, 'birinci': 0, 'ilk': 0, 'ilki': 0, 'iki': 1, 'ikinci': 1, 'ikincisi': 1,
      'uc': 2, 'ucuncu': 2, 'ucuncusu': 2, 'dort': 3, 'dorduncu': 3, 'son': -1, 'sonuncu': -1,
    };
    final n = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n != null && n >= 1 && n <= options.length) return options[n - 1];
    for (final e in ordinals.entries) {
      if (RegExp('\\b${e.key}\\b').hasMatch(a)) {
        final i = e.value < 0 ? options.length - 1 : e.value;
        if (i < options.length) return options[i];
      }
    }
    final matches = options.where((o) {
      final parts = trFold(o.displayName).split(' ');
      return parts.any((p) => p.length > 2 && a.contains(p));
    }).toList();
    if (matches.length == 1) return matches.first;
    final digits = a.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 3) {
      final byPhone = options.where((o) => o.phones.any((p) => normalizePhone(p).endsWith(digits))).toList();
      if (byPhone.length == 1) return byPhone.first;
    }
    return null;
  }
}
