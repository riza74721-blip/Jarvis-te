import 'package:flutter/material.dart';

import '../../comm/comm_service.dart';
import '../../core/authority.dart';
import '../../core/core_services.dart';
import '../../core/deep_memory.dart';
import '../../core/mission_control.dart';
import '../../core/notification_policy.dart';
import '../../services/proactive_agent_service.dart';

const _bg = Color(0xFF05080D);
const _cyan = Color(0xFF00E5FF);
const _card = Color(0xFF0C141D);

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} '
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

AppBar _bar(String title) => AppBar(backgroundColor: Colors.transparent, foregroundColor: Colors.white, title: Text(title));

Widget _box({required Widget child}) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cyan.withValues(alpha: 0.18)),
      ),
      child: child,
    );

const _muted = TextStyle(color: Colors.white60, fontSize: 12);

/// Mixin: CoreServices değişince ekranı yeniler.
mixin _CoreListen<T extends StatefulWidget> on State<T> {
  final core = CoreServices.instance;
  @override
  void initState() {
    super.initState();
    core.addListener(_r);
    if (!core.ready) core.init();
  }

  @override
  void dispose() {
    core.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }
}

// =====================================================================
// HAFIZA
// =====================================================================

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});
  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> with _CoreListen {
  MemoryLayer? _layer;
  final _q = TextEditingController();
  List<MemorySearchHit>? _hits;
  bool _searching = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.isEmpty) {
      setState(() => _hits = null);
      return;
    }
    setState(() => _searching = true);
    final h = await core.memory.search(q, limit: 30, semantic: core.semanticSearch);
    if (mounted) setState(() {
      _hits = h;
      _searching = false;
    });
  }

  Future<void> _edit(MemoryItem m) async {
    final c = TextEditingController(text: m.text);
    var layer = m.layer;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Kaydı düzelt'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: c, maxLines: 4, minLines: 1),
            const SizedBox(height: 10),
            DropdownButton<MemoryLayer>(
              value: layer,
              isExpanded: true,
              items: [
                for (final l in MemoryLayer.values.where((l) => l != MemoryLayer.instant))
                  DropdownMenuItem(value: l, child: Text(memoryLayerLabels[l]!)),
              ],
              onChanged: (v) => set(() => layer = v ?? layer),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (ok == true && c.text.trim().isNotEmpty) {
      await core.memory.update(m.id, text: c.text.trim(), layer: layer);
      setState(() {});
    }
  }

  Future<void> _add() async {
    final c = TextEditingController();
    var layer = MemoryLayer.longTerm;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Hafızaya ekle'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: c, maxLines: 4, minLines: 1, decoration: const InputDecoration(hintText: 'Ör. Kahveyi şekersiz içerim')),
            const SizedBox(height: 10),
            DropdownButton<MemoryLayer>(
              value: layer,
              isExpanded: true,
              items: [
                for (final l in MemoryLayer.values.where((l) => l != MemoryLayer.instant))
                  DropdownMenuItem(value: l, child: Text(memoryLayerLabels[l]!)),
              ],
              onChanged: (v) => set(() => layer = v ?? layer),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle')),
          ],
        ),
      ),
    );
    if (ok == true && c.text.trim().length >= 3) {
      await core.memory.add(c.text.trim(), layer: layer, source: 'sen ekledin');
      setState(() {});
    }
  }

  Future<void> _confirmWipe() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bütün hafıza silinsin mi?'),
        content: const Text('Bu işlem geri alınamaz. Kişiler, tercihler, kararlar ve görev kayıtları dahil hepsi silinir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kalıcı olarak sil')),
        ],
      ),
    );
    if (ok == true) {
      await core.memory.wipe();
      setState(() => _hits = null);
    }
  }

  Widget _itemTile(MemoryItem m, {double? score, bool semantic = false}) {
    return _box(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.text, style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 4),
            Text(
              '${memoryLayerLabels[m.layer]} · ${memoryConfidenceLabels[m.confidence]} · ${m.source} · ${_date(m.updatedAt)}'
              '${m.hits > 1 ? ' · ${m.hits} kez' : ''}'
              '${score != null ? ' · ${semantic ? 'anlamca' : 'kelimece'} yakın' : ''}',
              style: _muted,
            ),
          ]),
        ),
        IconButton(icon: const Icon(Icons.edit, color: Colors.white54, size: 20), onPressed: () => _edit(m)),
        IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
            onPressed: () async {
              await core.memory.delete(m.id);
              setState(() => _hits?.removeWhere((h) => h.item.id == m.id));
            }),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!core.ready) {
      return Scaffold(backgroundColor: _bg, appBar: _bar('Hafıza'), body: const Center(child: CircularProgressIndicator()));
    }
    final mem = core.memory;
    final items = mem.items.where((m) => _layer == null || m.layer == _layer).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Hafıza'),
      floatingActionButton: FloatingActionButton(backgroundColor: _cyan, onPressed: _add, child: const Icon(Icons.add, color: Colors.black)),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        const Text(
          'Hafıza telefonunda şifreli saklanır, GitHub\'a ya da buluta gönderilmez. "Tahmin" yazanlar JARVIS\'in çıkarımıdır; '
          'yanlışsa düzelt ya da sil. Sesle de diyebilirsin: "şunu hatırla …", "… unut", "hafızanda ne var".',
          style: _muted,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _q,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Hafızada ara (ör. dolap ölçüsü)',
            hintStyle: const TextStyle(color: Colors.white38),
            prefixIcon: const Icon(Icons.search, color: Colors.white54),
            suffixIcon: _searching ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))) : null,
            filled: true,
            fillColor: _card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onSubmitted: (_) => _search(),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: core.semanticSearch,
          onChanged: core.semanticAvailable ? (v) => core.setSemanticSearch(v) : null,
          title: const Text('Anlamsal arama', style: TextStyle(color: Colors.white)),
          subtitle: Text(
            core.semanticAvailable
                ? 'Kapalıyken arama kelimeyle yapılır. Açıkken kayıtlar Gemini anahtarınla anlam vektörüne çevrilir; '
                    'her yeni kayıt ve arama bir istek harcar (ücretli plandaysan maliyet olabilir).'
                : 'Yalnızca yapay zekâ sağlayıcın Gemini olduğunda açılabilir. Şu an arama kelimeyle yapılıyor.',
            style: _muted,
          ),
        ),
        if (mem.conflicts.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text('Çelişen bilgiler', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          for (final c in List.of(mem.conflicts))
            _box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Eski: ${c.existing.text}', style: const TextStyle(color: Colors.white70)),
                Text('Yeni: ${c.incoming.text}', style: const TextStyle(color: Colors.white)),
                Row(children: [
                  TextButton(onPressed: () => mem.resolveConflict(c, keepIncoming: false).then((_) => setState(() {})), child: const Text('Eskisi doğru')),
                  TextButton(onPressed: () => mem.resolveConflict(c, keepIncoming: true).then((_) => setState(() {})), child: const Text('Yenisi doğru')),
                ]),
              ]),
            ),
        ],
        const SizedBox(height: 6),
        if (_hits != null) ...[
          Text('Arama sonucu: ${_hits!.length}', style: const TextStyle(color: _cyan)),
          const SizedBox(height: 6),
          for (final h in _hits!) _itemTile(h.item, score: h.score, semantic: h.semantic),
          TextButton(onPressed: () => setState(() => _hits = null), child: const Text('Aramayı kapat')),
        ] else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text('Hepsi (${mem.items.length})'), selected: _layer == null, onSelected: (_) => setState(() => _layer = null)),
              ),
              for (final l in MemoryLayer.values.where((l) => l != MemoryLayer.instant && mem.countIn(l) > 0))
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('${memoryLayerLabels[l]} (${mem.countIn(l)})'),
                    selected: _layer == l,
                    onSelected: (_) => setState(() => _layer = l),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty) const Text('Bu katmanda kayıt yok.', style: _muted),
          for (final m in items.take(200)) _itemTile(m),
          if (_layer != null && items.isNotEmpty)
            TextButton(
              onPressed: () async {
                await mem.deleteLayer(_layer!);
                setState(() {});
              },
              child: Text('${memoryLayerLabels[_layer]} katmanını sil', style: const TextStyle(color: Colors.redAccent)),
            ),
        ],
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _confirmWipe,
          icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
          label: const Text('Bütün hafızayı sil', style: TextStyle(color: Colors.redAccent)),
        ),
        const SizedBox(height: 60),
      ]),
    );
  }
}

// =====================================================================
// GÖREVLER (MISSION CONTROL)
// =====================================================================

class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});
  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> with _CoreListen {
  Color _statusColor(MissionStatus s) => switch (s) {
        MissionStatus.running => _cyan,
        MissionStatus.paused => Colors.amber,
        MissionStatus.queued => Colors.white70,
        MissionStatus.done => Colors.greenAccent,
        MissionStatus.failed => Colors.redAccent,
        MissionStatus.interrupted => Colors.orangeAccent,
        MissionStatus.cancelled => Colors.white38,
      };

  @override
  Widget build(BuildContext context) {
    if (!core.ready) {
      return Scaffold(backgroundColor: _bg, appBar: _bar('Görevler'), body: const Center(child: CircularProgressIndicator()));
    }
    final mc = core.missions;
    final all = List<Mission>.of(mc.missions)..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final usage = core.usage;
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Görevler'),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        _StopAllButton(core: core),
        const SizedBox(height: 12),
        _box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Yapay zekâ kullanımı (bu telefonda sayılan)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Bugün ${usage.callsToday()} istek'
                '${usage.tokensToday() > 0 ? ', ${usage.tokensToday()} token' : ''}. Son 7 gün: ${usage.callsLastDays(7)} istek.',
                style: const TextStyle(color: Colors.white70)),
            if (usage.days.isNotEmpty && usage.days.first.failures.isNotEmpty)
              Text('Bugün başarısız: ${usage.days.first.failures.entries.map((e) => '${e.key} ${e.value}').join(', ')}', style: _muted),
            const Text('Token sayısını sağlayıcı bildirmezse yalnızca istek sayılır. Ücret hesaplanmaz.', style: _muted),
          ]),
        ),
        Row(children: [
          const Expanded(child: Text('Görev geçmişi', style: TextStyle(color: _cyan, fontWeight: FontWeight.bold))),
          TextButton(onPressed: () => mc.clearFinished(), child: const Text('Bitenleri temizle')),
        ]),
        if (all.isEmpty) const Text('Henüz kayıtlı görev yok. Ekranda yaptırdığın işler burada görünür.', style: _muted),
        for (final m in all.take(60))
          _box(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(m.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                Text(missionStatusLabels[m.status]!, style: TextStyle(color: _statusColor(m.status), fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Text('${m.progressText} · başladı ${_date(m.createdAt)}'
                  '${m.elapsed != null ? ' · ${m.elapsed!.inMinutes} dk ${m.elapsed!.inSeconds % 60} sn' : ''}',
                  style: _muted),
              if (m.result != null) Text(m.result!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              if (m.errors.isNotEmpty) Text('Hata: ${m.errors.last}', style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              if (m.isActive)
                Row(children: [
                  if (m.status == MissionStatus.running && mc.canPause(m.id))
                    TextButton(onPressed: () => mc.pause(m.id), child: const Text('Duraklat')),
                  if (m.status == MissionStatus.paused && mc.canResume(m.id))
                    TextButton(onPressed: () => mc.resume(m.id), child: const Text('Devam')),
                  TextButton(onPressed: () => mc.cancel(m.id), child: const Text('İptal', style: TextStyle(color: Colors.redAccent))),
                ]),
            ]),
          ),
        const SizedBox(height: 10),
        const Text('Hata günlüğü (yalnızca hata türü; mesaj içeriği yazılmaz)', style: TextStyle(color: _cyan, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        if (core.errors.records.isEmpty) const Text('Kayıtlı hata yok.', style: _muted),
        for (final e in core.errors.records.take(30))
          Text('${_date(e.at)} · ${e.module} · ${e.type}${e.count > 1 ? ' ×${e.count}' : ''}', style: _muted),
        const SizedBox(height: 40),
      ]),
    );
  }
}

class _StopAllButton extends StatelessWidget {
  final CoreServices core;
  const _StopAllButton({required this.core});
  @override
  Widget build(BuildContext context) {
    final halted = core.authority.halted;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: halted ? Colors.green.shade700 : Colors.red.shade700,
        minimumSize: const Size.fromHeight(48),
      ),
      icon: Icon(halted ? Icons.play_arrow : Icons.stop_circle),
      label: Text(halted ? 'Durduruldu · yeniden aç' : 'Her şeyi durdur'),
      onPressed: () async {
        final msg = halted ? core.resumeEverything() : await core.stopEverything();
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      },
    );
  }
}

// =====================================================================
// YETKİ
// =====================================================================

class AuthorityScreen extends StatefulWidget {
  const AuthorityScreen({super.key});
  @override
  State<AuthorityScreen> createState() => _AuthorityScreenState();
}

class _AuthorityScreenState extends State<AuthorityScreen> with _CoreListen {
  final comm = CommService.instance;
  late final TextEditingController _name = TextEditingController(text: core.ownerName);

  @override
  void initState() {
    super.initState();
    comm.addListener(_r);
  }

  @override
  void dispose() {
    comm.removeListener(_r);
    _name.dispose();
    super.dispose();
  }

  Widget _kindLine(ActionKind k, String note) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('•  ', style: TextStyle(color: Colors.white54)),
          Expanded(child: Text.rich(TextSpan(children: [
            TextSpan(text: actionKindLabels[k], style: const TextStyle(color: Colors.white)),
            if (note.isNotEmpty) TextSpan(text: ' — $note', style: _muted),
          ]))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final halted = core.authority.halted;
    final proactiveOn = ProactiveAgentService.instance.isMonitoring;
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Yetki ve güvenlik'),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        _StopAllButton(core: core),
        const SizedBox(height: 6),
        const Text('Sesle de diyebilirsin: "her şeyi durdur", sonra "görevlere devam et".', style: _muted),
        const SizedBox(height: 14),
        _box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Seviye 1 · Bağımsız', style: TextStyle(color: _cyan, fontWeight: FontWeight.bold)),
            const Text('Dünyada bir şey değiştirmeyen işler; onay istemez.', style: _muted),
            const SizedBox(height: 8),
            for (final k in ActionKind.values.where((k) => levelOf(k) == AuthorityLevel.independent)) _kindLine(k, ''),
          ]),
        ),
        _box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Seviye 2 · Önceden belirlenmiş', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
            const Text('Yalnızca sen açarsan çalışır. JARVIS bu izinleri kendisi açamaz ya da genişletemez.', style: _muted),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: comm.ready && comm.center.engine.autoReplyMaster,
              onChanged: (!comm.ready || halted) ? null : (v) => comm.setAutoReplyMaster(v),
              title: const Text('Asistan olarak otomatik cevap', style: TextStyle(color: Colors.white)),
              subtitle: const Text('Ayrıca kişi bazında izin gerekir (İletişim ve Kişilik ekranı). Para, adres, randevu sözü gibi konularda yine sana sorar.', style: _muted),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: proactiveOn,
              onChanged: halted
                  ? null
                  : (v) {
                      v ? ProactiveAgentService.instance.startProactiveMonitor() : ProactiveAgentService.instance.stopProactiveMonitor();
                      setState(() {});
                    },
              title: const Text('Kendiliğinden uyarılar', style: TextStyle(color: Colors.white)),
              subtitle: const Text('Toplantı, pil, yol gibi konularda JARVIS kendisi konuşur. Bu ayar uygulama yeniden açılınca açık başlar.', style: _muted),
            ),
            const SizedBox(height: 4),
            _kindLine(ActionKind.smartHome, 'şu an yalnızca senin komutunla çalışır'),
            _kindLine(ActionKind.deviceControl, 'şu an yalnızca senin komutunla çalışır'),
            _kindLine(ActionKind.scheduledTask, 'kendiliğinden çalışan zamanlanmış görev henüz yok'),
          ]),
        ),
        _box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Seviye 3 · Her seferinde onay', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            const Text('Bu işlemler hiçbir ayarla otomatiğe alınamaz.', style: _muted),
            const SizedBox(height: 8),
            _kindLine(ActionKind.sendMessage, 'WhatsApp gönderimi önce metni gösterip "gönder" onayı bekler'),
            for (final k in ActionKind.values.where((k) => levelOf(k) == AuthorityLevel.perAction && k != ActionKind.sendMessage))
              _kindLine(k, 'uygulamada bunu yapan bir özellik yok'),
          ]),
        ),
        _box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Sahibin adı', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            const Text('JARVIS seni bu adla tanır ve adını seyrek kullanır.', style: _muted),
            TextField(
              controller: _name,
              style: const TextStyle(color: Colors.white),
              onSubmitted: (v) => core.setOwnerName(v),
              decoration: InputDecoration(
                suffixIcon: IconButton(icon: const Icon(Icons.check, color: _cyan), onPressed: () => core.setOwnerName(_name.text)),
              ),
            ),
          ]),
        ),
        if (core.authority.audit.isNotEmpty) ...[
          const Text('İzin değişiklikleri (bu oturum)', style: TextStyle(color: _cyan)),
          for (final a in core.authority.audit.reversed.take(20)) Text(a, style: _muted),
        ],
        const SizedBox(height: 40),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Konuşma ve bildirimler (Aşama 2)
// ---------------------------------------------------------------------------

class VoiceNoticeScreen extends StatefulWidget {
  const VoiceNoticeScreen({super.key});
  @override
  State<VoiceNoticeScreen> createState() => _VoiceNoticeScreenState();
}

class _VoiceNoticeScreenState extends State<VoiceNoticeScreen> with _CoreListen {
  static const _commands = <(String, String)>[
    ('Dur', 'Konuşmayı keser, seni dinler. Ekran görevi çalışıyorsa görevi iptal eder.'),
    ('Sus', 'Konuşmayı keser ve beklemeye geçer.'),
    ('Devam et', 'Kesildiği yerden sürdürür.'),
    ('Geç', 'Kesilen kısmı atlayıp sonrakinden sürdürür.'),
    ('Kısalt', 'Kalan kısmı iki cümleyle özetler.'),
    ('Baştan anlat', 'Son cevabı baştan okur.'),
    ('Orayı tekrar söyle', 'Son okunan kısmı tekrarlar.'),
    ('Konuyu değiştir', 'Konuyu kapatır, yeni soruyu bekler.'),
    ('Bir dakika', '30 saniye bekler.'),
    ('Beni dinle', 'Susar ve dinler.'),
    ('Sohbet modunu aç / kapat', 'Uyandırma kelimesi demeden 60 saniyelik pencerelerle konuşma.'),
    ('Ne kaçırdım?', 'Bildirim özeti; kulaklık yoksa yalnızca sayı ve gönderenler.'),
  ];

  @override
  Widget build(BuildContext context) {
    final q = core.quietHours;
    String h(int x) => '${x.toString().padLeft(2, '0')}:00';
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Konuşma ve bildirimler'),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _box(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Cevaptan sonra dinleme süresi', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text('JARVIS cevap verdikten sonra bu süre boyunca uyandırma kelimesi demeden konuşabilirsin.', style: _muted),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final s in CoreServices.followUpChoices)
                  ChoiceChip(
                    label: Text('$s sn'),
                    selected: core.followUpSeconds == s,
                    onSelected: (_) => core.setFollowUpSeconds(s),
                  ),
              ]),
            ]),
          ),
          _box(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sessiz saatler', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Bu aralıkta bildirimler, ekran yorumları ve kendiliğinden uyarılar sesli okunmaz.', style: _muted),
                value: q.enabled,
                onChanged: (v) => core.setQuietHours(QuietHours(enabled: v, startHour: q.startHour, endHour: q.endHour)),
              ),
              if (q.enabled)
                Row(children: [
                  const Text('Başlangıç ', style: _muted),
                  DropdownButton<int>(
                    value: q.startHour,
                    dropdownColor: _card,
                    style: const TextStyle(color: Colors.white),
                    items: [for (var i = 0; i < 24; i++) DropdownMenuItem(value: i, child: Text(h(i)))],
                    onChanged: (v) => core.setQuietHours(QuietHours(enabled: true, startHour: v ?? q.startHour, endHour: q.endHour)),
                  ),
                  const SizedBox(width: 16),
                  const Text('Bitiş ', style: _muted),
                  DropdownButton<int>(
                    value: q.endHour,
                    dropdownColor: _card,
                    style: const TextStyle(color: Colors.white),
                    items: [for (var i = 0; i < 24; i++) DropdownMenuItem(value: i, child: Text(h(i)))],
                    onChanged: (v) => core.setQuietHours(QuietHours(enabled: true, startHour: q.startHour, endHour: v ?? q.endHour)),
                  ),
                ]),
            ]),
          ),
          _box(
            child: const Text(
              'Bildirimler: doğrulama kodu, şifre ve banka bildirimleri hiçbir zaman sesli okunmaz; ekranda da rakamları gizlenir. '
              'Özel mesajlar yalnızca kulaklık bağlıyken sesli okunur.',
              style: _muted,
            ),
          ),
          _box(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Söz kesme komutları', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text(
                'JARVIS konuşurken ekrana dokun, sonra komutu söyle. Konuşurken mikrofon kapalıdır: telefonun ses tanıyıcısı '
                'açılınca JARVIS\'in sesini duraklattığı için konuşma sırasında dinleme yapılmıyor.',
                style: _muted,
              ),
              const SizedBox(height: 8),
              for (final c in _commands)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: RichText(
                    text: TextSpan(children: [
                      TextSpan(text: '${c.$1}: ', style: const TextStyle(color: _cyan, fontSize: 13)),
                      TextSpan(text: c.$2, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ]),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}
