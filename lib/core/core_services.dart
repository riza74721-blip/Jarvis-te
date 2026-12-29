import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../comm/secure_store.dart';
import '../services/conversational_memory_service.dart';
import '../services/settings_service.dart';
import 'authority.dart';
import 'camera_center.dart';
import 'core_commands.dart';
import 'deep_memory.dart';
import 'mission_control.dart';
import 'negotiation.dart';
import 'spatial_memory.dart';
import 'notification_policy.dart';
import 'soul.dart';
import 'stability.dart';
import 'voice_cue.dart';

/// Şifreli dosyaya yazan hafıza/görev deposu.
class SecurePersistence implements MemoryPersistence {
  final SecureStore store;
  final String name;
  SecurePersistence(this.store, this.name);
  @override
  Future<Object?> load() => store.readJson(name);
  @override
  Future<void> save(Object? data) => store.writeJson(name, data);
}

/// Gemini metin gömme servisi (kullanıcının kendi anahtarıyla). Yalnızca
/// Hafıza ekranından "Anlamsal arama" açıldığında kullanılır.
class GeminiEmbedder implements MemoryEmbedder {
  final String apiKey;
  final String model;
  final http.Client _client = http.Client();
  GeminiEmbedder(this.apiKey, {this.model = 'gemini-embedding-001'});

  @override
  Future<List<double>?> embed(String text) async {
    if (apiKey.isEmpty || text.trim().isEmpty) return null;
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:embedContent');
    final res = await _client
        .post(uri,
            headers: {'Content-Type': 'application/json', 'x-goog-api-key': apiKey},
            body: jsonEncode({
              'content': {
                'parts': [
                  {'text': text.length > 2000 ? text.substring(0, 2000) : text}
                ]
              },
              'outputDimensionality': 256,
            }))
        .timeout(const Duration(seconds: 15));
    CoreServices.instance.usage.record('gemini-embedding', failed: res.statusCode != 200);
    if (res.statusCode != 200) return null;
    final j = jsonDecode(utf8.decode(res.bodyBytes));
    final v = j['embedding']?['values'];
    if (v is! List) return null;
    return v.map((e) => (e as num).toDouble()).toList();
  }
}

/// JARVIS CORE'un merkezî servisleri: hafıza, yetki, görevler, kararlılık.
class CoreServices extends ChangeNotifier {
  CoreServices._();
  static final CoreServices instance = CoreServices._();

  late DeepMemory memory;
  late MissionControl missions;
  /// Eşyaların son bilinen yerleri (Madde 45, 101); cihazda şifreli.
  late SpatialMemory places;
  /// Kullanıcının eklediği kameralar (Madde 44); şifreler dahil cihazda şifreli.
  late CameraCenter cameras;
  /// Aşama 4 durumu (etkinlik günlüğü, fikirler, inisiyatif, gece bakımı);
  /// cihazda şifreli, buluta gitmez.
  late MemoryPersistence stage4Store;
  late MemoryPersistence stage5Store;
  late MemoryPersistence stage6Store;
  late MemoryPersistence stage7Store;

  /// Pil koruması devredeyken true: isteğe bağlı arka plan döngüleri bekler.
  bool lowPower = false;

  /// Her konuşma turundan sonra çağrılır (ör. bilgisayara devamlılık özeti).
  final List<void Function(String user, String assistant)> turnListeners = [];
  /// Pazarlık hesabı (Madde 82, 99); yalnızca bu oturumda, kaydedilmez.
  final NegotiationState negotiation = NegotiationState();
  final AuthorityCenter authority = AuthorityCenter();
  final ErrorJournal errors = ErrorJournal();
  final UsageMeter usage = UsageMeter();
  bool ready = false;
  bool semanticSearch = false;
  String ownerName = 'Rıza';

  /// Cevaptan sonra komut beklenen süre (saniye). Varsayılan eski davranış: 8.
  int followUpSeconds = 8;

  /// Sessiz saatler: bu aralıkta hiçbir şey kendiliğinden sesli okunmaz.
  QuietHours quietHours = const QuietHours();

  /// Son sesli komuttan çıkan ses ipucu (yalnızca bellekte).
  VoiceCue lastVoiceCue = const VoiceCue();

  static const followUpChoices = [8, 15, 30, 60];
  static const _kFollowUp = 'core_followup_seconds';
  static const _kQuiet = 'core_quiet_hours';

  static const _kAuthority = 'core_authority_v1';
  static const _kErrors = 'core_errors_v1';
  static const _kUsage = 'core_usage_v1';
  static const _kSemantic = 'core_semantic_search';
  static const _kOwner = 'core_owner_name';
  static const _kMigrated = 'core_migrated_fact_ids';

  Timer? _flushTimer;
  /// "görevlere devam et" denince yeniden açılacak arka plan işleri.
  final List<void Function()> resumeHandlers = [];

  Future<void> init() async {
    if (ready) return;
    final prefs = await SharedPreferences.getInstance();
    try {
      final base = await getApplicationSupportDirectory();
      final store = SecureStore(Directory('${base.path}/core'), KeystoreCipher());
      memory = DeepMemory(persistence: SecurePersistence(store, 'deep_memory'), shortTermLife: const Duration(days: 30));
      missions = MissionControl(persistence: SecurePersistence(store, 'missions'));
      places = SpatialMemory(persistence: SecurePersistence(store, 'places'));
      cameras = CameraCenter(persistence: SecurePersistence(store, 'cameras'));
      stage4Store = SecurePersistence(store, 'stage4');
      stage5Store = SecurePersistence(store, 'stage5');
      stage6Store = SecurePersistence(store, 'stage6');
      stage7Store = SecurePersistence(store, 'stage7');
    } catch (e) {
      // Şifreli depo açılamazsa yalnızca bu oturum için bellekte çalış.
      errors.record('core.store', e);
      memory = DeepMemory(persistence: InMemoryPersistence());
      missions = MissionControl(persistence: InMemoryPersistence());
      places = SpatialMemory(persistence: InMemoryPersistence());
      cameras = CameraCenter(persistence: InMemoryPersistence());
      stage4Store = InMemoryPersistence();
      stage5Store = InMemoryPersistence();
      stage6Store = InMemoryPersistence();
      stage7Store = InMemoryPersistence();
    }
    try {
      authority.loadJson(_decodeMap(prefs.getString(_kAuthority)));
      errors.loadJson(_decodeList(prefs.getString(_kErrors)));
      usage.loadJson(_decodeList(prefs.getString(_kUsage)));
    } catch (_) {}
    semanticSearch = prefs.getBool(_kSemantic) ?? false;
    ownerName = prefs.getString(_kOwner) ?? 'Rıza';
    followUpSeconds = prefs.getInt(_kFollowUp) ?? 8;
    try {
      quietHours = QuietHours.fromJson(_decodeMap(prefs.getString(_kQuiet)));
    } catch (_) {}
    _applyEmbedder();
    await _guard('memory', () => memory.load());
    await _guard('missions', () => missions.load());
    await _guard('places', () => places.load());
    await _guard('cameras', () => cameras.load());
    await _guard('memory.migrate', _migrateOldFacts);
    missions.addListener(notifyListeners);
    ready = true;
    notifyListeners();
  }

  static Map<String, dynamic>? _decodeMap(String? s) => s == null ? null : Map<String, dynamic>.from(jsonDecode(s) as Map);
  static List? _decodeList(String? s) => s == null ? null : jsonDecode(s) as List;

  Future<void> _guard(String module, Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      recordError(module, e);
    }
  }

  void _applyEmbedder() {
    final s = SettingsService.instance;
    memory.embedder = (semanticSearch && s.isGeminiBackend && s.apiKey.isNotEmpty) ? GeminiEmbedder(s.apiKey) : null;
  }

  bool get semanticAvailable {
    final s = SettingsService.instance;
    return s.isGeminiBackend && s.apiKey.isNotEmpty;
  }

  Future<void> setSemanticSearch(bool v) async {
    semanticSearch = v;
    (await SharedPreferences.getInstance()).setBool(_kSemantic, v);
    _applyEmbedder();
    notifyListeners();
  }

  Future<void> setOwnerName(String v) async {
    ownerName = v.trim();
    (await SharedPreferences.getInstance()).setString(_kOwner, ownerName);
    notifyListeners();
  }

  Future<void> setFollowUpSeconds(int v) async {
    followUpSeconds = v.clamp(5, 120);
    (await SharedPreferences.getInstance()).setInt(_kFollowUp, followUpSeconds);
    notifyListeners();
  }

  Future<void> setQuietHours(QuietHours q) async {
    quietHours = q;
    (await SharedPreferences.getInstance()).setString(_kQuiet, jsonEncode(q.toJson()));
    notifyListeners();
  }

  /// Şu an sessiz saatlerde miyiz?
  bool get inQuietHours => quietHours.contains(DateTime.now());

  /// Eski uzun süreli notları (1.2 ve öncesi) bir kez yeni hafızaya taşır.
  Future<void> _migrateOldFacts() async {
    final prefs = await SharedPreferences.getInstance();
    final done = (prefs.getStringList(_kMigrated) ?? const []).toSet();
    final old = ConversationalMemoryService.instance;
    await old.init();
    var changed = false;
    for (final f in old.facts) {
      if (done.contains(f.id)) continue;
      final layer = switch (f.category) {
        'preference' => MemoryLayer.preference,
        'work' => MemoryLayer.work,
        'habit' => MemoryLayer.preference,
        _ => MemoryLayer.longTerm,
      };
      await memory.add(f.fact, layer: layer, source: 'eski hafıza', embed: false);
      done.add(f.id);
      changed = true;
    }
    if (changed) await prefs.setStringList(_kMigrated, done.toList());
  }

  // ---------------------------------------------------------------- hata/kullanım

  void recordError(String module, Object e) {
    errors.record(module, e);
    _scheduleFlush();
  }

  void recordAiUsage(String provider, {int tokens = 0, bool failed = false}) {
    usage.record(provider, tokens: tokens, failed: failed);
    _scheduleFlush();
  }

  void _scheduleFlush() {
    _flushTimer?.cancel();
    _flushTimer = Timer(const Duration(seconds: 3), () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kErrors, jsonEncode(errors.toJson()));
      await prefs.setString(_kUsage, jsonEncode(usage.toJson()));
      notifyListeners();
    });
  }

  // ---------------------------------------------------------------- yetki

  Future<bool> setGrant(ActionKind k, bool on) async {
    final ok = authority.setGrant(k, on, origin: GrantOrigin.user);
    if (ok) {
      (await SharedPreferences.getInstance()).setString(_kAuthority, jsonEncode(authority.toJson()));
      notifyListeners();
    }
    return ok;
  }

  /// Tek komutla her şeyi durdurur. Durdurucular uygulama açılışında bağlanır.
  Future<String> stopEverything() async {
    final n = authority.stopAll();
    await _saveAuthority();
    final cancelled = ready ? await missions.cancelAll() : 0;
    notifyListeners();
    return 'Durdurdum. ${cancelled > 0 ? '$cancelled görev iptal edildi. ' : ''}'
        'Otomatik cevaplar, canlı takip ve kendiliğinden uyarılar kapalı. '
        'Yeniden açmak için "görevlere devam et" de.${n == 0 ? '' : ''}';
  }

  Future<void> _saveAuthority() async {
    try {
      (await SharedPreferences.getInstance()).setString(_kAuthority, jsonEncode(authority.toJson()));
    } catch (_) {}
  }

  String resumeEverything() {
    authority.resume();
    unawaited(_saveAuthority());
    for (final h in resumeHandlers) {
      try {
        h();
      } catch (_) {}
    }
    notifyListeners();
    return 'Tamam, yeniden açıldı. Otomatik cevapları ve canlı takibi istersen ayrıca açman gerekiyor.';
  }

  // ---------------------------------------------------------------- konuşma

  /// Her konuşma turundan sonra: anlık hafıza + kısa süreli kayıt + açık ipuçları.
  Future<void> onTurn(String userText, String assistantText) async {
    for (final l in List.of(turnListeners)) {
      try {
        l(userText, assistantText);
      } catch (_) {}
    }
    if (!ready) return;
    await _guard('memory.turn', () async {
      memory.recordInstant('user', userText);
      memory.recordInstant('assistant', assistantText);
      final u = userText.trim();
      if (u.split(RegExp(r'\s+')).length >= 4) {
        final a = assistantText.trim();
        final shortA = a.length > 160 ? '${a.substring(0, 160)}…' : a;
        await memory.add('Sen: $u — JARVIS: $shortA', layer: MemoryLayer.shortTerm, source: 'sohbet', embed: false);
      }
      final ex = DeepMemory.extract(u);
      if (ex != null) {
        await memory.add(ex.text, layer: ex.layer, subject: ex.subject, source: 'sohbet');
      }
    });
  }

  /// Senkron istem bağlamı (yapay zekâ çağrılarında kullanılır).
  String memoryContext(String query) {
    if (!ready) return ConversationalMemoryService.instance.buildMemoryContext();
    try {
      return memory.buildContextSync(query);
    } catch (e) {
      recordError('memory.context', e);
      return '';
    }
  }

  String soulPrompt(String userText, {String? assessments}) {
    final base = JarvisSoul(ownerName: ownerName).prompt(userText: userText, assessmentsSection: assessments);
    final hint = lastVoiceCue.promptHint();
    return hint.isEmpty ? base : '$base\n$hint';
  }

  /// Çekirdek sesli komutlar. Eşleşmezse null.
  Future<String?> handleCommand(String text) async {
    final cmd = parseCoreCommand(text);
    if (cmd == null) return null;
    if (!ready && cmd.kind != CoreCommandKind.stopAll) return null;
    switch (cmd.kind) {
      case CoreCommandKind.stopAll:
        return stopEverything();
      case CoreCommandKind.resume:
        return resumeEverything();
      case CoreCommandKind.missionStatus:
        return missions.spokenSummary();
      case CoreCommandKind.memoryOverview:
        final parts = <String>[];
        for (final l in MemoryLayer.values) {
          final n = memory.countIn(l);
          if (n > 0) parts.add('${memoryLayerLabels[l]!.toLowerCase()}: $n');
        }
        if (parts.isEmpty) return 'Hafızamda henüz kayıtlı bir şey yok.';
        return 'Hafızamda ${parts.join(', ')} kayıt var. Ayrıntılar Ayarlar > Hafıza ekranında; oradan düzeltip silebilirsin.';
      case CoreCommandKind.memorySearch:
        final hits = await memory.search(cmd.arg, limit: 3);
        if (hits.isEmpty) return '"${cmd.arg}" ile ilgili bir kayıt bulamadım.';
        final b = StringBuffer();
        for (final h in hits) {
          final d = h.item.updatedAt;
          b.write('${d.day}.${d.month}.${d.year} tarihli kayıt: ${h.item.text}. ');
        }
        return b.toString().trim();
      case CoreCommandKind.memoryForget:
        final gone = await memory.forgetMatching(cmd.arg);
        if (gone.isEmpty) return 'Bununla eşleşen bir kayıt bulamadım. Hafıza ekranından da silebilirsin.';
        return gone.length == 1 ? 'Sildim.' : '${gone.length} kaydı sildim.';
      case CoreCommandKind.memoryRemember:
        if (cmd.arg.trim().length < 3) return null;
        await memory.add(cmd.arg, layer: MemoryLayer.longTerm, source: 'sen söyledin');
        return 'Tamam, aklımda.';
    }
  }
}
