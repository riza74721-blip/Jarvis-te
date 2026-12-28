import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'chat_export_parser.dart';
import 'contact_profile.dart';
import 'secure_store.dart';
import 'style_profile.dart';
import 'turkish_text.dart';

/// Çıkartma anlam kategorileri (kullanıcı etiketler; sahte sınıflandırma yok).
const stickerCategories = [
  'Dalga geçme', 'Gülme', 'Şaşırma', 'Sinirlenme', 'Umursamama', 'Flört', 'Utanma', 'Alay etme',
  'Saçmalama', 'Tepki', 'Cevap vermek istememe', 'Ortak şaka', 'Etiketsiz',
];

class StickerItem {
  final String file; // STK-...webp
  String category;
  /// kişi anahtarı → kullanıcının bu çıkartmayı o kişiye gönderme sayısı
  Map<String, int> uses;
  StickerItem(this.file, {this.category = 'Etiketsiz', Map<String, int>? uses}) : uses = uses ?? {};
  Map<String, dynamic> toJson() => {'file': file, 'category': category, 'uses': uses};
  static StickerItem fromJson(Map<String, dynamic> j) => StickerItem(j['file'] as String,
      category: j['category'] as String? ?? 'Etiketsiz',
      uses: (j['uses'] as Map? ?? {}).map((k, v) => MapEntry('$k', (v as num).toInt())));
}

/// İçe aktarma sonucu (arayüzde gerçek sayılar gösterilir).
class ImportReport {
  final String contactKey;
  final int totalMessages;
  final int ownMessages;
  final int otherMessages;
  final int ownStickers;
  final int stickerFiles;
  const ImportReport(this.contactKey, this.totalMessages, this.ownMessages, this.otherMessages, this.ownStickers, this.stickerFiles);
}

/// Kişi profilleri, şifreli arşivler ve çıkartmalar.
class CommRepository {
  final SecureStore store;
  CommRepository(this.store);

  final Map<String, ContactProfile> profiles = {};
  final Map<String, StickerItem> stickers = {};
  StyleProfile global = StyleProfile();
  /// Kullanıcının dışa aktarımlarda görünen adları ("Rıza", "Ben").
  Set<String> ownerNames = {};
  bool loaded = false;

  /// Dosya adları kişi adını açık etmesin ve her açılışta aynı kalsın diye özetlenir.
  static String _h(String s) => sha1.convert(utf8.encode(s)).toString().substring(0, 16);
  static String archiveName(String key) => 'arch_${_h(key)}';
  static String stickerName(String file) => 'stk_${_h(file)}';

  Future<void> load() async {
    final j = await store.readJson('profiles');
    profiles.clear();
    stickers.clear();
    if (j is Map) {
      for (final p in (j['profiles'] as List? ?? [])) {
        final cp = ContactProfile.fromJson((p as Map).cast<String, dynamic>());
        profiles[cp.key] = cp;
      }
      for (final s in (j['stickers'] as List? ?? [])) {
        final st = StickerItem.fromJson((s as Map).cast<String, dynamic>());
        stickers[st.file] = st;
      }
      ownerNames = ((j['owners'] as List?) ?? []).map((e) => '$e').toSet();
      if (j['global'] is Map) global = StyleProfile.fromJson((j['global'] as Map).cast<String, dynamic>());
    }
    loaded = true;
  }

  Future<void> save() => store.writeJson('profiles', {
        'profiles': profiles.values.map((p) => p.toJson()).toList(),
        'stickers': stickers.values.map((s) => s.toJson()).toList(),
        'owners': ownerNames.toList(),
        'global': global.toJson(),
      });

  ContactProfile profileFor(String key, String displayName) =>
      profiles.putIfAbsent(key, () => ContactProfile(key: key, displayName: displayName));

  /// Bir dışa aktarımı [ownerSender] (kullanıcının adı) ile içe aktarır.
  /// Kullanıcının mesajları tarz için, karşı tarafınkiler yalnızca bağlam
  /// (örnek çiftleri) için kullanılır ve aynı kişinin profilinde kalır.
  Future<ImportReport> importExport(ChatExport ex, {
    required String ownerSender,
    required String contactKey,
    required String displayName,
  }) async {
    ownerNames.add(ownerSender);
    final own = ex.messages.where((m) => m.sender == ownerSender).toList();
    final other = ex.messages.where((m) => m.sender != ownerSender).toList();
    final old = await loadArchive(contactKey);
    final seen = old.map((m) => '${m.time?.millisecondsSinceEpoch}|${m.sender}|${m.text}').toSet();
    final merged = [...old, ...ex.messages.where((m) => seen.add('${m.time?.millisecondsSinceEpoch}|${m.sender}|${m.text}'))];
    merged.sort((a, b) => (a.time ?? DateTime(1970)).compareTo(b.time ?? DateTime(1970)));
    await store.writeJson(archiveName(contactKey), merged.map((m) => m.toJson()).toList());

    final cp = profileFor(contactKey, displayName);
    final ownAll = merged.where((m) => ownerNames.contains(m.sender)).toList();
    final ownText = ownAll.where((m) => m.text.isNotEmpty).toList();
    final ownStk = ownAll.where((m) => m.isSticker).length;
    cp.style = StyleAnalyzer.analyze(
      ownText.map((m) => m.text).toList(),
      times: ownText.map((m) => m.time).toList(),
      stickerCount: ownStk,
    );
    for (final m in ownAll.where((m) => m.isSticker && m.stickerFile != null)) {
      final st = stickers.putIfAbsent(m.stickerFile!, () => StickerItem(m.stickerFile!));
      st.uses[contactKey] = (st.uses[contactKey] ?? 0) + 1;
    }
    for (final e in ex.stickers.entries) {
      stickers.putIfAbsent(e.key, () => StickerItem(e.key));
      await store.writeJson(stickerName(e.key), e.value.toList());
    }
    await _rebuildGlobal();
    await save();
    return ImportReport(contactKey, ex.messages.length, own.length, other.length,
        own.where((m) => m.isSticker).length, ex.stickers.length);
  }

  Future<void> _rebuildGlobal() async {
    final all = <String>[];
    var stk = 0;
    for (final key in profiles.keys) {
      final arch = await loadArchive(key);
      for (final m in arch.where((m) => ownerNames.contains(m.sender))) {
        if (m.text.isNotEmpty) all.add(m.text);
        if (m.isSticker) stk++;
      }
    }
    global = StyleAnalyzer.analyze(all, stickerCount: stk);
  }

  Future<List<ChatMessage>> loadArchive(String key) async {
    final j = await store.readJson(archiveName(key));
    if (j is! List) return [];
    return j.map((e) => ChatMessage.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<Uint8List?> stickerBytes(String file) async {
    final j = await store.readJson(stickerName(file));
    if (j is! List) return null;
    return Uint8List.fromList(j.cast<int>());
  }

  /// Gelen mesaja en çok benzeyen geçmiş durumlardaki KENDİ cevaplarını verir.
  /// Yalnızca aynı kişinin arşivi kullanılır (başka kişinin geçmişi karışmaz).
  Future<List<(String, String)>> examplesFor(String key, String incoming, {int n = 6}) async {
    final arch = await loadArchive(key);
    final pairs = <(String, String, int)>[];
    final q = _tokens(incoming);
    for (var i = 1; i < arch.length; i++) {
      final mine = arch[i];
      final prev = arch[i - 1];
      if (!ownerNames.contains(mine.sender) || mine.text.isEmpty) continue;
      if (ownerNames.contains(prev.sender) || prev.text.isEmpty) continue;
      final overlap = _tokens(prev.text).intersection(q).length;
      pairs.add((prev.text, mine.text, overlap * 10 + i ~/ 50));
    }
    pairs.sort((a, b) => b.$3.compareTo(a.$3));
    return pairs.take(n).map((p) => (p.$1, p.$2)).toList();
  }

  static Set<String> _tokens(String s) =>
      trFold(s).split(RegExp(r'[^a-z0-9]+')).where((w) => w.length > 2).toSet();

  /// Bir kişinin tüm öğrenilmiş verisini siler.
  Future<void> deleteContact(String key) async {
    profiles.remove(key);
    for (final s in stickers.values) {
      s.uses.remove(key);
    }
    await store.delete(archiveName(key));
    await _rebuildGlobal();
    await save();
  }

  /// Bütün iletişim verisini (arşivler, profiller, çıkartmalar) siler.
  Future<void> deleteAll() async {
    profiles.clear();
    stickers.clear();
    ownerNames.clear();
    global = StyleProfile();
    await store.deleteAll();
  }

  /// Kişiye özel çıkartma önerisi: kullanıcının o kişiye gerçekten gönderdiği,
  /// istenen kategorideki çıkartmalar (kullanım sayısına göre).
  List<StickerItem> stickerSuggestions(String key, {String? category, int n = 3}) {
    final list = stickers.values
        .where((s) => category == null || s.category == category)
        .where((s) => (s.uses[key] ?? 0) > 0 || category != null)
        .toList()
      ..sort((a, b) => (b.uses[key] ?? 0).compareTo(a.uses[key] ?? 0));
    return list.take(n).toList();
  }
}
