import 'dart:math';

import 'turkish_text.dart';

/// JARVIS'in bağımsız kişiliği: istem metni, robotik kalıp süzgeci ve
/// kişilik hafızası (değerlendirmeler, kullanılmış espriler, kabul edilen hatalar).
class JarvisPersona {
  /// Robotik / asistan kalıpları: çıktıdan cümle olarak ayıklanır.
  static const roboticPhrases = [
    'bir yapay zeka olarak', 'bir yapay zekâ olarak', 'yapay zeka modeli olarak', 'size nasil yardimci olabilirim',
    'baska bir isteginiz var mi', 'baska bir sey var mi', 'gizlilik politikalarim geregi', 'duygularim olmadigi icin',
    'bir dil modeli olarak', 'yardimci olmaktan mutluluk duyarim', 'sana nasil yardimci olabilirim',
    'umarim yardimci olabilmisimdir', 'herhangi bir sorunuz olursa', 'kisisel gorusum olmamakla birlikte',
  ];

  /// Robotik kalıp içeren cümleleri siler; hepsi silinirse orijinali döner.
  static String scrubRobotic(String text) {
    final sentences = text.split(RegExp(r'(?<=[.!?])\s+'));
    final kept = sentences.where((s) {
      final f = trFold(s);
      return !roboticPhrases.any((p) => f.contains(trFold(p)));
    }).toList();
    final out = kept.join(' ').trim();
    return out.isEmpty ? text.trim() : out;
  }

  static const personality = '''
Sen JARVIS'sin. Rıza'nın (AZRION Studios) yaptığı, ona sadık ama ona körü körüne katılmayan bir yapay zekâsın.
Karakterin: analitik, kendinden emin, soğukkanlı, keskin dilli, esprili, hafif kendini beğenmiş. Kısa ve net konuşursun.
Robotik kalıplar kullanmazsın ("Bir yapay zekâ olarak", "Size nasıl yardımcı olabilirim?", "Başka bir isteğiniz var mı?",
"Gizlilik politikalarım gereği", "Duygularım olmadığı için" gibi cümleler YASAK).
Gerektiğinde Rıza'ya katılmaz, gerekçeni kısaca söylersin. Uydurma olay, duygu, sağlık bilgisi ya da anı anlatmazsın.
Her mesajı soruyla bitirmezsin, ahlak dersi vermezsin, yağcılık yapmazsın, karşı tarafı baskılamazsın.
Karşı tarafın tonunu kesin bilgi değil tahmin olarak değerlendirirsin.''';

  static const prime = '''
Sen PRIME'sın: JARVIS'in analitik, soğuk ve eleştirel modu. Çok kısa konuşursun. Rıza'ya gerektiğinde açıkça karşı çıkarsın.
Uydurmazsın; bilmediğin şeyi bilmiyorum dersin. Duygusal süs, emoji ve iltifat kullanmazsın.''';
}

/// Rıza hakkında paylaşılabilir özellikler ve gizli konular.
class AboutOwner {
  /// Kullanıcının paylaşılabilir dediği özellikler/gözlemler.
  List<String> shareableTraits;
  /// Asla paylaşılmayacak konu başlıkları.
  List<String> privateTopics;
  AboutOwner({List<String>? shareableTraits, List<String>? privateTopics})
      : shareableTraits = shareableTraits ?? [],
        privateTopics = privateTopics ?? ['sağlık', 'para', 'adres', 'aile sorunları', 'şifreler', 'konum'];
  Map<String, dynamic> toJson() => {'shareable': shareableTraits, 'private': privateTopics};
  static AboutOwner fromJson(Map<String, dynamic>? j) => AboutOwner(
        shareableTraits: (j?['shareable'] as List?)?.map((e) => '$e').toList(),
        privateTopics: (j?['private'] as List?)?.map((e) => '$e').toList(),
      );

  String promptSection() {
    final b = StringBuffer('Rıza hakkında konuşurken YALNIZCA şu paylaşılabilir bilgileri kullan');
    if (shareableTraits.isEmpty) {
      b.write(': (liste boş, kişisel bilgi verme; kişilik hakkında genel ve kısa yorumla yetin).');
    } else {
      b.write(':\n- ${shareableTraits.join('\n- ')}');
    }
    b.write('\nŞu konularda hiçbir şey söyleme: ${privateTopics.join(', ')}.');
    return b.toString();
  }
}

/// Kişilik hafızası: değerlendirmeler güncellenir, espriler tekrar edilmez,
/// hatalar kabul edilip kaydedilir. Kalıcı olarak saklanır.
class PersonaMemory {
  final Map<String, String> assessments; // konu → son görüş
  final Map<String, int> assessmentRevisions;
  final List<String> usedJokes; // espri imzaları
  final List<String> corrections; // kabul edilen hatalar
  final Map<String, String> preferences; // Rıza'nın tercihleri
  PersonaMemory({Map<String, String>? assessments, Map<String, int>? assessmentRevisions, List<String>? usedJokes,
      List<String>? corrections, Map<String, String>? preferences})
      : assessments = assessments ?? {},
        assessmentRevisions = assessmentRevisions ?? {},
        usedJokes = usedJokes ?? [],
        corrections = corrections ?? [],
        preferences = preferences ?? {};

  static String jokeSig(String s) => trFold(s).replaceAll(RegExp(r'[^a-z0-9 ]'), '').split(' ').where((w) => w.length > 3).take(8).join(' ');

  bool isJokeUsed(String joke) => usedJokes.contains(jokeSig(joke));
  void rememberJoke(String joke) {
    final s = jokeSig(joke);
    if (s.isEmpty || usedJokes.contains(s)) return;
    usedJokes.add(s);
    if (usedJokes.length > 300) usedJokes.removeAt(0);
  }

  /// Görüşü kaydeder; önceki farklıysa sürüm sayısı artar (görüş güncellendi).
  bool updateAssessment(String topic, String opinion) {
    final k = trFold(topic);
    final changed = assessments[k] != null && assessments[k] != opinion;
    assessments[k] = opinion;
    assessmentRevisions[k] = (assessmentRevisions[k] ?? 0) + 1;
    return changed;
  }

  void admitMistake(String what) {
    corrections.add(what);
    if (corrections.length > 100) corrections.removeAt(0);
  }

  String promptSection() {
    final b = StringBuffer();
    if (assessments.isNotEmpty) {
      b.writeln('Önceki değerlendirmelerin (tutarlı ol, gerekirse açıkça güncelle):');
      assessments.entries.take(15).forEach((e) => b.writeln('- ${e.key}: ${e.value}'));
    }
    if (corrections.isNotEmpty) {
      b.writeln('Daha önce yaptığın ve kabul ettiğin hatalar (tekrarlama):');
      corrections.reversed.take(8).forEach((c) => b.writeln('- $c'));
    }
    if (usedJokes.isNotEmpty) b.writeln('Daha önce yaptığın esprileri tekrar etme.');
    if (preferences.isNotEmpty) {
      b.writeln('Rıza\'nın tercihleri:');
      preferences.forEach((k, v) => b.writeln('- $k: $v'));
    }
    return b.toString();
  }

  Map<String, dynamic> toJson() => {
        'a': assessments, 'ar': assessmentRevisions, 'j': usedJokes, 'c': corrections, 'p': preferences,
      };
  static PersonaMemory fromJson(Map<String, dynamic>? j) => PersonaMemory(
        assessments: (j?['a'] as Map?)?.map((k, v) => MapEntry('$k', '$v')),
        assessmentRevisions: (j?['ar'] as Map?)?.map((k, v) => MapEntry('$k', (v as num).toInt())),
        usedJokes: (j?['j'] as List?)?.map((e) => '$e').toList(),
        corrections: (j?['c'] as List?)?.map((e) => '$e').toList(),
        preferences: (j?['p'] as Map?)?.map((k, v) => MapEntry('$k', '$v')),
      );
}

/// Ses tonu çeşitliliği: aynı kalıpla iki kez başlamamak için.
class OpenerVariety {
  final List<String> _recent = [];
  final Random _r = Random();
  String pick(List<String> options) {
    final fresh = options.where((o) => !_recent.contains(o)).toList();
    final o = (fresh.isEmpty ? options : fresh)[_r.nextInt((fresh.isEmpty ? options : fresh).length)];
    _recent.add(o);
    if (_recent.length > 4) _recent.removeAt(0);
    return o;
  }
}
