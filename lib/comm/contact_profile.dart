import 'style_profile.dart';
import 'turkish_text.dart';

/// Kullanıcının kişiyle ilişkisi. Rehberdeki kayıt adından ÇIKARILMAZ;
/// kullanıcı seçer.
enum Relation { unknown, partner, friend, family, customer, work, other }

const relationLabels = {
  Relation.unknown: 'Belirtilmedi',
  Relation.partner: 'Sevgili / eş',
  Relation.friend: 'Arkadaş',
  Relation.family: 'Aile',
  Relation.customer: 'Müşteri',
  Relation.work: 'İş',
  Relation.other: 'Diğer',
};

/// Kaydırıcılar: 1.0 = öğrenilen oran olduğu gibi; 0 = hiç; 2.0 = iki katı.
class StyleSliders {
  double typo, slang, emoji, punctuation, length, humor, intimacy;
  StyleSliders({
    this.typo = 1, this.slang = 1, this.emoji = 1, this.punctuation = 1,
    this.length = 1, this.humor = 1, this.intimacy = 1,
  });
  Map<String, dynamic> toJson() => {
        'typo': typo, 'slang': slang, 'emoji': emoji, 'punctuation': punctuation,
        'length': length, 'humor': humor, 'intimacy': intimacy,
      };
  static StyleSliders fromJson(Map<String, dynamic>? j) {
    double d(String k) => (j?[k] as num?)?.toDouble() ?? 1;
    return StyleSliders(typo: d('typo'), slang: d('slang'), emoji: d('emoji'), punctuation: d('punctuation'),
        length: d('length'), humor: d('humor'), intimacy: d('intimacy'));
  }
  StyleSliders copy() => StyleSliders.fromJson(toJson());
  static double clamp(double v) => v.clamp(0.0, 2.0);
}

/// Taslak altındaki olumsuz/olumlu geri bildirim düğmeleri.
enum DraftFeedback {
  notMe, tooFormal, tooIntimate, tooMuchEmoji, tooLong, wrongAddress, needlessProfanity, stickerBetter, perfect,
}

const feedbackLabels = {
  DraftFeedback.notMe: 'Ben böyle konuşmam',
  DraftFeedback.tooFormal: 'Fazla resmi',
  DraftFeedback.tooIntimate: 'Fazla samimi',
  DraftFeedback.tooMuchEmoji: 'Fazla emoji',
  DraftFeedback.tooLong: 'Fazla uzun',
  DraftFeedback.wrongAddress: 'Yanlış hitap',
  DraftFeedback.needlessProfanity: 'Gereksiz küfür',
  DraftFeedback.stickerBetter: 'Çıkartma daha uygun',
  DraftFeedback.perfect: 'Tam benim tarzım',
};

/// Bir kişiye özel profil: tarz, hitaplar, çıkartmalar, izinler, notlar.
/// Kullanıcı tüm alanları görebilir ve elle düzenleyebilir.
class ContactProfile {
  final String key; // rehber kimliği ya da normalize numara
  String displayName; // rehberdeki ad: MESAJ İÇİNDE KULLANILMAZ
  Relation relation;
  StyleProfile style;
  StyleSliders sliders;
  /// Kullanıcının bu kişiye gerçekten kullandığı hitaplar (öğrenilen + elle).
  Map<String, int> addressTerms;
  /// Kullanıcının "yanlış hitap" dediği ya da kendisinin yasakladığı hitaplar.
  Set<String> bannedTerms;
  /// Ortak şakalar / iç espriler (kullanıcı ekler).
  List<String> insideJokes;
  /// Konuşulan konular, verilen sözler, bekleyen sorular (kısa notlar).
  List<String> notes;
  /// Bu kişiye otomatik cevap izni (MOD 3). Varsayılan kapalı.
  bool autoReplyAllowed;
  /// Otomatik cevaplarda "[Jarvis]" etiketi (MOD 3'te zorunlu).
  bool professional;
  /// Taslak → kullanıcının son hali değişiklikleri: "taslak kelime" → {"kullanıcı kelimesi": sayı}
  Map<String, Map<String, int>> learnedReplacements;
  /// Çıkartma kullanımı: kategori → sayı.
  Map<String, int> stickerUse;
  /// Kullanıcının taslağı onayladığı ("tam benim tarzım") örnekler.
  List<String> approvedExamples;
  bool learnFromEdits;

  ContactProfile({
    required this.key,
    required this.displayName,
    this.relation = Relation.unknown,
    StyleProfile? style,
    StyleSliders? sliders,
    Map<String, int>? addressTerms,
    Set<String>? bannedTerms,
    List<String>? insideJokes,
    List<String>? notes,
    this.autoReplyAllowed = false,
    this.professional = false,
    Map<String, Map<String, int>>? learnedReplacements,
    Map<String, int>? stickerUse,
    List<String>? approvedExamples,
    this.learnFromEdits = false,
  })  : style = style ?? StyleProfile(),
        sliders = sliders ?? StyleSliders(),
        addressTerms = addressTerms ?? {},
        bannedTerms = bannedTerms ?? {},
        insideJokes = insideJokes ?? [],
        notes = notes ?? [],
        learnedReplacements = learnedReplacements ?? {},
        stickerUse = stickerUse ?? {},
        approvedExamples = approvedExamples ?? [];

  bool get isCustomer => relation == Relation.customer || professional;

  Map<String, dynamic> toJson() => {
        'key': key, 'displayName': displayName, 'relation': relation.name, 'style': style.toJson(),
        'sliders': sliders.toJson(), 'addressTerms': addressTerms, 'bannedTerms': bannedTerms.toList(),
        'insideJokes': insideJokes, 'notes': notes, 'autoReplyAllowed': autoReplyAllowed,
        'professional': professional, 'learnedReplacements': learnedReplacements, 'stickerUse': stickerUse,
        'approvedExamples': approvedExamples, 'learnFromEdits': learnFromEdits,
      };

  static ContactProfile fromJson(Map<String, dynamic> j) {
    Map<String, int> mi(Object? o) => (o as Map? ?? {}).map((k, v) => MapEntry('$k', (v as num).toInt()));
    List<String> ls(Object? o) => (o as List? ?? []).map((e) => '$e').toList();
    return ContactProfile(
      key: j['key'] as String,
      displayName: j['displayName'] as String? ?? '',
      relation: Relation.values.firstWhere((r) => r.name == j['relation'], orElse: () => Relation.unknown),
      style: StyleProfile.fromJson((j['style'] as Map?)?.cast<String, dynamic>() ?? {}),
      sliders: StyleSliders.fromJson((j['sliders'] as Map?)?.cast<String, dynamic>()),
      addressTerms: mi(j['addressTerms']),
      bannedTerms: ls(j['bannedTerms']).toSet(),
      insideJokes: ls(j['insideJokes']),
      notes: ls(j['notes']),
      autoReplyAllowed: j['autoReplyAllowed'] == true,
      professional: j['professional'] == true,
      learnedReplacements: (j['learnedReplacements'] as Map? ?? {}).map((k, v) => MapEntry('$k', mi(v))),
      stickerUse: mi(j['stickerUse']),
      approvedExamples: ls(j['approvedExamples']),
      learnFromEdits: j['learnFromEdits'] == true,
    );
  }

  /// Hitap listesi: öğrenilenler + elle eklenenler, yasaklılar hariç, sıklık sırasıyla.
  List<String> usableAddressTerms() {
    final m = {...style.addressTerms};
    addressTerms.forEach((k, v) => m[k] = (m[k] ?? 0) + v);
    final e = m.entries.where((x) => !bannedTerms.contains(x.key)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return e.map((x) => x.key).toList();
  }

  /// Geri bildirim düğmesine göre kaydırıcıları ve listeleri günceller.
  /// [draft]: geri bildirim verilen taslak; [usedAddress]: taslakta kullanılan hitap.
  void applyFeedback(DraftFeedback f, {String? draft, String? usedAddress}) {
    double s(double v, double d) => StyleSliders.clamp(v + d);
    switch (f) {
      case DraftFeedback.notMe:
        sliders.slang = s(sliders.slang, 0.1);
        sliders.length = s(sliders.length, -0.1);
        sliders.punctuation = s(sliders.punctuation, -0.1);
      case DraftFeedback.tooFormal:
        sliders.slang = s(sliders.slang, 0.2);
        sliders.punctuation = s(sliders.punctuation, -0.2);
        sliders.typo = s(sliders.typo, 0.1);
      case DraftFeedback.tooIntimate:
        sliders.intimacy = s(sliders.intimacy, -0.25);
      case DraftFeedback.tooMuchEmoji:
        sliders.emoji = s(sliders.emoji, -0.4);
      case DraftFeedback.tooLong:
        sliders.length = s(sliders.length, -0.25);
      case DraftFeedback.wrongAddress:
        if (usedAddress != null && usedAddress.isNotEmpty) bannedTerms.add(trLower(usedAddress));
      case DraftFeedback.needlessProfanity:
        sliders.slang = s(sliders.slang, -0.3);
      case DraftFeedback.stickerBetter:
        stickerUse['_tercih'] = (stickerUse['_tercih'] ?? 0) + 1;
      case DraftFeedback.perfect:
        if (draft != null && draft.trim().isNotEmpty) {
          approvedExamples.add(draft.trim());
          if (approvedExamples.length > 40) approvedExamples.removeAt(0);
        }
    }
  }

  /// Kullanıcının taslağı gönderirken yaptığı düzeltmelerden öğrenir
  /// (yalnızca [learnFromEdits] açıksa). Kelime düzeyinde eşleme.
  bool learnFromEdit(String draft, String finalText) {
    if (!learnFromEdits) return false;
    final a = draft.trim().split(RegExp(r'\s+'));
    final b = finalText.trim().split(RegExp(r'\s+'));
    if (a.isEmpty || b.isEmpty) return false;
    // Uzunluk eğilimi
    if (b.length < a.length * 0.7) sliders.length = StyleSliders.clamp(sliders.length - 0.05);
    if (b.length > a.length * 1.3) sliders.length = StyleSliders.clamp(sliders.length + 0.05);
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      final x = trLower(a[i]).replaceAll(RegExp(r'[.,!?]+$'), '');
      final y = trLower(b[i]).replaceAll(RegExp(r'[.,!?]+$'), '');
      if (x != y && x.isNotEmpty && y.isNotEmpty) {
        learnedReplacements.putIfAbsent(x, () => {});
        learnedReplacements[x]![y] = (learnedReplacements[x]![y] ?? 0) + 1;
      }
    }
    return true;
  }
}

/// Zaman damgalı yerel ses, iç bilgiler. Kişinin geçmişi yalnızca kendi
/// profilinde durur; başka kişiye cevapta kullanılmaz.
