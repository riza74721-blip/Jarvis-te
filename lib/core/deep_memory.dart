import 'dart:convert';
import 'dart:math';

import '../comm/turkish_text.dart';

/// DEEP MEMORY (Madde 74): katmanlı hafıza. Her kayıtta kaynak, tarih ve
/// güven düzeyi tutulur. Saf Dart: saklama ve gömme (embedding) dışarıdan
/// verilir, böylece testlerde bellek içi çalışır.
enum MemoryLayer {
  instant, // anlık konuşma (yalnızca bellekte)
  shortTerm, // kısa süreli (son günlerin konuşma özetleri)
  longTerm, // uzun süreli bilgiler
  preference, // kişisel tercihler
  people, // insanlar ve ilişkiler
  project, // proje hafızası
  work, // iş geçmişi
  decision, // karar geçmişi
  skill, // öğrenilen yetenekler
  pending, // yarım kalan görevler
}

const memoryLayerLabels = {
  MemoryLayer.instant: 'Anlık konuşma',
  MemoryLayer.shortTerm: 'Kısa süreli',
  MemoryLayer.longTerm: 'Uzun süreli',
  MemoryLayer.preference: 'Tercihler',
  MemoryLayer.people: 'İnsanlar ve ilişkiler',
  MemoryLayer.project: 'Projeler',
  MemoryLayer.work: 'İş geçmişi',
  MemoryLayer.decision: 'Kararlar',
  MemoryLayer.skill: 'Öğrenilen yetenekler',
  MemoryLayer.pending: 'Yarım kalan işler',
};

/// Güven düzeyi: kullanıcı açıkça söyledi mi, JARVIS mi çıkardı?
enum MemoryConfidence { stated, observed, inferred }

const memoryConfidenceLabels = {
  MemoryConfidence.stated: 'Sen söyledin',
  MemoryConfidence.observed: 'Gözlem',
  MemoryConfidence.inferred: 'Tahmin',
};

class MemoryItem {
  final String id;
  MemoryLayer layer;
  String text;

  /// Aynı konudaki çelişkileri bulmak için anahtar ("en sevdiği renk").
  String? subject;
  String source; // 'sohbet', 'eski hafıza', 'kullanıcı düzenledi', ...
  MemoryConfidence confidence;
  final DateTime createdAt;
  DateTime updatedAt;
  int hits; // kaç kez tekrarlandı / kullanıldı
  List<double>? embedding;

  MemoryItem({
    required this.id,
    required this.layer,
    required this.text,
    this.subject,
    this.source = 'sohbet',
    this.confidence = MemoryConfidence.stated,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.hits = 1,
    this.embedding,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'layer': layer.name,
        'text': text,
        if (subject != null) 'subject': subject,
        'source': source,
        'confidence': confidence.name,
        'created': createdAt.toIso8601String(),
        'updated': updatedAt.toIso8601String(),
        'hits': hits,
        if (embedding != null) 'emb': embedding,
      };

  static MemoryItem fromJson(Map<String, dynamic> j) => MemoryItem(
        id: '${j['id']}',
        layer: MemoryLayer.values.firstWhere((l) => l.name == j['layer'], orElse: () => MemoryLayer.longTerm),
        text: '${j['text'] ?? ''}',
        subject: j['subject'] as String?,
        source: '${j['source'] ?? 'sohbet'}',
        confidence: MemoryConfidence.values
            .firstWhere((c) => c.name == j['confidence'], orElse: () => MemoryConfidence.stated),
        createdAt: DateTime.tryParse('${j['created']}'),
        updatedAt: DateTime.tryParse('${j['updated']}'),
        hits: (j['hits'] as num?)?.toInt() ?? 1,
        embedding: (j['emb'] as List?)?.map((e) => (e as num).toDouble()).toList(),
      );
}

/// İki kaydın aynı konuda farklı şey söylemesi.
class MemoryConflict {
  final MemoryItem existing;
  final MemoryItem incoming;
  MemoryConflict(this.existing, this.incoming);
}

class MemorySearchHit {
  final MemoryItem item;
  final double score;
  final bool semantic; // anlamsal (gömme) eşleşme mi
  MemorySearchHit(this.item, this.score, this.semantic);
}

/// Metni sayısal vektöre çeviren servis (örn. Gemini embedding). Yoksa
/// arama Türkçe kök eşleştirmesiyle yapılır.
abstract class MemoryEmbedder {
  Future<List<double>?> embed(String text);
}

/// Saklama arayüzü (cihazda şifreli dosya, testte bellek).
abstract class MemoryPersistence {
  Future<Object?> load();
  Future<void> save(Object? data);
}

class InMemoryPersistence implements MemoryPersistence {
  Object? data;
  @override
  Future<Object?> load() async => data == null ? null : jsonDecode(jsonEncode(data));
  @override
  Future<void> save(Object? d) async => data = jsonDecode(jsonEncode(d));
}

/// Türkçe arama sözcükleri: katlanmış, kısa ekler atılmış, 5 harfe kırpılmış
/// kökler ("mutfağın" → "mutfa", "ölçüleri" → "olcul").
List<String> memoryTokens(String text) {
  const stop = {
    've', 'ile', 'bir', 'bu', 'su', 'o', 'da', 'de', 'mi', 'mu', 'ne', 'icin', 'gibi', 'ama', 'ben', 'sen',
    'biz', 'siz', 'onu', 'bunu', 'sunu', 'cok', 'daha', 'en', 'ki', 'ya', 'hem', 'nasil', 'neden', 'hangi',
    'bul', 'bana', 'sana', 'yaptigimiz', 'konustugumuz', 'gecen', 'once', 'hatirla', 'hatirliyor', 'musun',
  };
  final words = trFold(text).split(RegExp(r'[^a-z0-9]+')).where((w) => w.length >= 2 && !stop.contains(w));
  return words.map((w) => w.length > 5 ? w.substring(0, 5) : w).toList();
}

double cosine(List<double> a, List<double> b) {
  if (a.length != b.length || a.isEmpty) return 0;
  var dot = 0.0, na = 0.0, nb = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  if (na == 0 || nb == 0) return 0;
  return dot / (sqrt(na) * sqrt(nb));
}

class DeepMemory {
  final MemoryPersistence persistence;
  MemoryEmbedder? embedder;
  final DateTime Function() now;

  /// Kısa süreli kayıtlar bu süreden eskiyse silinir; 2+ kez tekrarlananlar
  /// uzun süreliye taşınır.
  final Duration shortTermLife;
  final int maxItems;

  final List<MemoryItem> _items = [];
  final List<MapEntry<String, String>> _instant = []; // (rol, metin), yalnızca bellek
  final List<MemoryConflict> conflicts = [];
  bool _loaded = false;
  int _seq = 0;

  DeepMemory({
    required this.persistence,
    this.embedder,
    DateTime Function()? now,
    this.shortTermLife = const Duration(days: 14),
    this.maxItems = 3000,
  }) : now = now ?? DateTime.now;

  List<MemoryItem> get items => List.unmodifiable(_items);
  List<MapEntry<String, String>> get instant => List.unmodifiable(_instant);

  Future<void> load() async {
    if (_loaded) return;
    final raw = await persistence.load();
    if (raw is Map) {
      for (final j in (raw['items'] as List? ?? const [])) {
        if (j is Map) _items.add(MemoryItem.fromJson(Map<String, dynamic>.from(j)));
      }
    }
    _loaded = true;
    await maintain();
  }

  Future<void> _save() => persistence.save({'v': 1, 'items': _items.map((e) => e.toJson()).toList()});

  String _newId() => '${now().microsecondsSinceEpoch}-${_seq++}';

  int countIn(MemoryLayer l) => _items.where((e) => e.layer == l).length;

  /// Kayıt ekler. Aynı metin varsa tekrar sayısını artırır. Aynı [subject]
  /// için farklı bir bilgi varsa çelişki olarak işaretler (ikisi de saklanır,
  /// yenisi geçerli kabul edilir, kullanıcı Hafıza ekranından seçer).
  Future<MemoryItem> add(
    String text, {
    MemoryLayer layer = MemoryLayer.longTerm,
    String? subject,
    String source = 'sohbet',
    MemoryConfidence confidence = MemoryConfidence.stated,
    bool embed = true,
  }) async {
    await load();
    final clean = text.trim();
    final fold = trFold(clean);
    final same = _items.where((e) => trFold(e.text) == fold && e.layer == layer);
    if (same.isNotEmpty) {
      final e = same.first;
      e.hits++;
      e.updatedAt = now();
      if (confidence.index < e.confidence.index) e.confidence = confidence;
      await _save();
      return e;
    }
    final item = MemoryItem(
      id: _newId(),
      layer: layer,
      text: clean,
      subject: subject == null ? null : trFold(subject).trim(),
      source: source,
      confidence: confidence,
      createdAt: now(),
    );
    if (item.subject != null && item.subject!.isNotEmpty) {
      for (final e in _items) {
        if (e.subject == item.subject && trFold(e.text) != fold) {
          conflicts.add(MemoryConflict(e, item));
        }
      }
    }
    if (embed && embedder != null && layer != MemoryLayer.shortTerm) {
      try {
        item.embedding = await embedder!.embed(clean);
      } catch (_) {}
    }
    _items.insert(0, item);
    if (_items.length > maxItems) {
      // En eski kısa süreli kayıtlardan başlayarak budar.
      _items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      _items.removeRange(maxItems, _items.length);
    }
    await _save();
    return item;
  }

  Future<bool> update(String id, {String? text, MemoryLayer? layer}) async {
    await load();
    final i = _items.indexWhere((e) => e.id == id);
    if (i < 0) return false;
    final e = _items[i];
    if (text != null && text.trim().isNotEmpty && text.trim() != e.text) {
      e.text = text.trim();
      e.source = 'sen düzelttin';
      e.confidence = MemoryConfidence.stated;
      e.embedding = null;
      if (embedder != null) {
        try {
          e.embedding = await embedder!.embed(e.text);
        } catch (_) {}
      }
    }
    if (layer != null) e.layer = layer;
    e.updatedAt = now();
    conflicts.removeWhere((c) => c.existing.id == id || c.incoming.id == id);
    await _save();
    return true;
  }

  Future<bool> delete(String id) async {
    await load();
    final n = _items.length;
    _items.removeWhere((e) => e.id == id);
    conflicts.removeWhere((c) => c.existing.id == id || c.incoming.id == id);
    if (_items.length == n) return false;
    await _save();
    return true;
  }

  /// "Şunu unut: ..." için: metne en çok benzeyen kayıtları siler.
  Future<List<MemoryItem>> forgetMatching(String query) async {
    final hits = await search(query, limit: 5, semantic: false);
    final strong = hits.where((h) => h.score >= 0.6).map((h) => h.item).toList();
    for (final s in strong) {
      await delete(s.id);
    }
    return strong;
  }

  Future<void> deleteLayer(MemoryLayer layer) async {
    await load();
    _items.removeWhere((e) => e.layer == layer);
    await _save();
  }

  /// Konu değişince anlık konuşmayı unutur (kalıcı katmanlara dokunmaz).
  void clearInstant() => _instant.clear();

  Future<void> wipe() async {
    await load();
    _items.clear();
    _instant.clear();
    conflicts.clear();
    await _save();
  }

  /// Çelişkide kullanıcının seçtiği kaydı tutar, diğerini siler.
  Future<void> resolveConflict(MemoryConflict c, {required bool keepIncoming}) async {
    await delete(keepIncoming ? c.existing.id : c.incoming.id);
    conflicts.remove(c);
  }

  /// Anlık konuşma: yalnızca bellekte, son 12 tur.
  void recordInstant(String role, String text) {
    _instant.add(MapEntry(role, text));
    if (_instant.length > 24) _instant.removeRange(0, _instant.length - 24);
  }

  /// Bakım: süresi dolan kısa süreli kayıtları siler, tekrarlananları yükseltir.
  Future<void> maintain() async {
    final cutoff = now().subtract(shortTermLife);
    var changed = false;
    for (final e in _items) {
      if (e.layer == MemoryLayer.shortTerm && e.hits >= 2) {
        e.layer = MemoryLayer.longTerm;
        changed = true;
      }
    }
    final before = _items.length;
    _items.removeWhere((e) => e.layer == MemoryLayer.shortTerm && e.updatedAt.isBefore(cutoff));
    if (changed || _items.length != before) await _save();
  }

  /// Kelime/kök eşleştirmesi (senkron, ağ yok). Skor 0–1.
  List<MemorySearchHit> keywordSearch(String query, {int limit = 8, Set<MemoryLayer>? layers, List<double>? queryEmbedding}) {
    final qTokens = memoryTokens(query).toSet();
    final hits = <MemorySearchHit>[];
    for (final e in _items) {
      if (layers != null && !layers.contains(e.layer)) continue;
      final t = memoryTokens('${e.text} ${e.subject ?? ''}').toSet();
      var kw = 0.0;
      if (qTokens.isNotEmpty && t.isNotEmpty) {
        kw = t.intersection(qTokens).length / qTokens.length;
      }
      var sem = 0.0;
      if (queryEmbedding != null && e.embedding != null) sem = cosine(queryEmbedding, e.embedding!);
      final usedSem = sem > 0.55 && sem >= kw;
      final score = usedSem ? sem : kw;
      if (score >= 0.34) hits.add(MemorySearchHit(e, score, usedSem));
    }
    hits.sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : b.item.updatedAt.compareTo(a.item.updatedAt);
    });
    return hits.take(limit).toList();
  }

  /// Arama: Türkçe kök eşleştirmesi + varsa anlamsal benzerlik (gömme).
  Future<List<MemorySearchHit>> search(
    String query, {
    int limit = 8,
    bool semantic = true,
    Set<MemoryLayer>? layers,
  }) async {
    await load();
    List<double>? qEmb;
    if (semantic && embedder != null) {
      try {
        qEmb = await embedder!.embed(query);
      } catch (_) {}
    }
    return keywordSearch(query, limit: limit, layers: layers, queryEmbedding: qEmb);
  }

  bool get isLoaded => _loaded;

  static String _fmt(MemoryItem e) {
    final d = e.updatedAt;
    final date = '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    final conf = e.confidence == MemoryConfidence.stated ? '' : ', ${memoryConfidenceLabels[e.confidence]!.toLowerCase()}';
    return '- [${memoryLayerLabels[e.layer]}, $date$conf] ${e.text}';
  }

  /// Yapay zekâ istemi için bağlam (senkron): tercihler + soruyla ilgili
  /// kayıtlar + yarım kalan işler. Her satırda tarih ve güven düzeyi.
  String buildContextSync(String query, {int maxLines = 14}) {
    if (!_loaded) return '';
    final lines = <String>[];
    for (final e in _items.where((e) => e.layer == MemoryLayer.preference).take(6)) {
      lines.add(_fmt(e));
    }
    for (final h in keywordSearch(query, limit: maxLines)) {
      final l = _fmt(h.item);
      if (!lines.contains(l)) lines.add(l);
      if (lines.length >= maxLines) break;
    }
    for (final e in _items.where((e) => e.layer == MemoryLayer.pending).take(3)) {
      final l = _fmt(e);
      if (!lines.contains(l) && lines.length < maxLines + 3) lines.add(l);
    }
    if (lines.isEmpty) return '';
    return 'HAFIZA (kaynak ve tarihli; "tahmin" olanları kesin bilgi gibi söyleme):\n${lines.join('\n')}';
  }

  Future<String> buildContext(String query, {int maxLines = 14}) async {
    await load();
    return buildContextSync(query, maxLines: maxLines);
  }

  /// Konuşmadan açık ipuçlarıyla kayıt çıkarır ("şunu hatırla", "karar verdim",
  /// "yarın şunu yapacağım"...). Tahmin yapmaz; yalnızca açık ifadeleri alır.
  static ({MemoryLayer layer, String text, String? subject})? extract(String userText) {
    final src = userText.trim();
    if (src.length < 6) return null;
    final f = trFold(src);
    String after(RegExp r) {
      final m = r.firstMatch(f)!;
      return src.length >= m.end ? src.substring(m.end).trim() : src;
    }

    final remember = RegExp(r'^(sunu |bunu )?(hatirla|unutma|aklinda tut)( ki)?\s*[:,]?\s*');
    if (remember.hasMatch(f)) {
      final t = after(remember);
      if (t.length >= 3) return (layer: MemoryLayer.longTerm, text: t, subject: null);
    }
    final endRemember = RegExp(r'[\s,;.]*(bunu\s+)?(hatirla|unutma|aklinda tut)\s*[.!]*$');
    if (endRemember.hasMatch(f) && !f.contains('hatirlat')) {
      final m = endRemember.firstMatch(f)!;
      final t = src.substring(0, m.start.clamp(0, src.length)).trim();
      if (t.length >= 3) return (layer: MemoryLayer.longTerm, text: t, subject: null);
    }
    final fav = RegExp(r'en sevdigim ([a-z ]{2,20}?) (\S+)');
    if (fav.hasMatch(f)) {
      final m = fav.firstMatch(f)!;
      return (layer: MemoryLayer.preference, text: src, subject: 'en sevdigi ${m.group(1)!.trim()}');
    }
    if (RegExp(r'(sevmem|sevmiyorum|hoslanmam|hoslanmiyorum|tercih ederim|tercihim)').hasMatch(f)) {
      return (layer: MemoryLayer.preference, text: src, subject: null);
    }
    if (RegExp(r'(karar verdim|karar verdik|karar aldim|kararim su|sonunda .* sectim)').hasMatch(f)) {
      return (layer: MemoryLayer.decision, text: src, subject: null);
    }
    if (RegExp(r'^(yarin|haftaya|sonra|daha sonra|aksam) .*(yapacagim|bakacagim|halledecegim|arayacagim|gonderecegim)').hasMatch(f) ||
        RegExp(r'(yarim kaldi|bitiremedim|sonra devam edecegim)').hasMatch(f)) {
      return (layer: MemoryLayer.pending, text: src, subject: null);
    }
    return null;
  }
}
