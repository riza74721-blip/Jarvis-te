import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../comm/chat_export_parser.dart';
import '../../comm/comm_repository.dart';
import '../../comm/comm_service.dart';
import '../../comm/contact_profile.dart';
import '../../comm/contact_resolver.dart';
import '../../comm/native_comm.dart';
import '../../comm/reply_engine.dart';
import '../../comm/whatsapp_controller.dart';
import '../../core/jarvis_core.dart';
import '../../services/settings_service.dart';
import 'live_comm_screen.dart';

const _cyan = Color(0xFF00E5FF);

/// Ayarlar > İletişim ve Kişilik. Her düğme gerçek bir işlem yapar; sayılar
/// içe aktarılan dosyadan sayılır, uydurma yüzde yoktur.
class CommSettingsScreen extends StatefulWidget {
  const CommSettingsScreen({super.key});
  @override
  State<CommSettingsScreen> createState() => _CommSettingsScreenState();
}

class _CommSettingsScreenState extends State<CommSettingsScreen> {
  final svc = CommService.instance;
  SharedPreferences? _prefs;
  bool _busy = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    svc.addListener(_refresh);
    SharedPreferences.getInstance().then((p) => setState(() => _prefs = p));
    if (!svc.ready) svc.init();
  }

  @override
  void dispose() {
    svc.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05080D),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('İletişim ve Kişilik'),
        actions: [
          IconButton(
            tooltip: 'Canlı iletişim',
            icon: const Icon(Icons.forum_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LiveCommScreen())),
          ),
        ],
      ),
      body: !svc.ready
          ? Center(
              child: Text(svc.initError ?? 'Hazırlanıyor…', style: const TextStyle(color: Colors.white70)),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _importCard(),
                const SizedBox(height: 12),
                _profilesCard(),
                const SizedBox(height: 12),
                _autoReplyCard(),
                const SizedBox(height: 12),
                _aliasCard(),
                const SizedBox(height: 12),
                _callCard(),
                const SizedBox(height: 12),
                _ownerCard(),
                const SizedBox(height: 12),
                _backupCard(),
                const SizedBox(height: 12),
                _coreCard(),
                const SizedBox(height: 12),
                _dangerCard(),
                const SizedBox(height: 40),
              ],
            ),
    );
  }

  Widget _card(String title, List<Widget> children, {String? subtitle}) => Card(
        color: const Color(0xFF0B1420),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: BorderSide(color: _cyan.withValues(alpha: 0.25))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: _cyan, fontWeight: FontWeight.w700, fontSize: 15)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ],
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );

  // ------------------------------------------------------------------ içe aktarma
  Widget _importCard() => _card(
        'Sohbet içe aktar',
        subtitle: 'WhatsApp > sohbet > Diğer > Sohbeti dışa aktar. TXT, ZIP (Android/iOS) ya da JSON. '
            'Yalnızca senin mesajlarınla tarz öğrenilir. Arşiv telefonda şifreli kalır, buluta gönderilmez.',
        [
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              onPressed: _busy ? null : _pickAndImport,
              icon: const Icon(Icons.upload_file),
              label: const Text('Dosya seç'),
            ),
            if (svc.sharedFile != null)
              FilledButton.tonalIcon(
                onPressed: _busy
                    ? null
                    : () {
                        final f = svc.sharedFile!;
                        svc.sharedFile = null;
                        _import(f.$1, f.$2);
                      },
                icon: const Icon(Icons.share),
                label: Text('Paylaşılan: ${svc.sharedFile!.$1}'),
              ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pasteImport,
              icon: const Icon(Icons.content_paste),
              label: const Text('Metin yapıştır'),
            ),
          ]),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
          if (_msg != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_msg!, style: const TextStyle(color: Colors.white)),
            ),
        ],
      );

  Future<void> _pickAndImport() async {
    final f = await NativeComm.instance.pickFile();
    if (f == null) return;
    await _import(f.$1, f.$2);
  }

  Future<void> _pasteImport() async {
    final ctl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sohbet metnini yapıştır'),
        content: TextField(controller: ctl, maxLines: 10, decoration: const InputDecoration(hintText: '28.12.2026 14:05 - Ad: mesaj')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Çözümle')),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    await _import('yapistirilan.txt', Uint8List.fromList(utf8.encode(text)));
  }

  Future<void> _import(String name, Uint8List bytes) async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final ex = svc.parse(name, bytes);
      if (ex.messages.isEmpty) {
        setState(() => _msg = 'Bu dosyada okunabilir mesaj bulamadım.');
        return;
      }
      if (!mounted) return;
      final owner = await _chooseOwner(ex);
      if (owner == null) return;
      if (!mounted) return;
      final contact = await _chooseContact(ex);
      if (contact == null) return;
      final r = await svc.repo.importExport(ex, ownerSender: owner, contactKey: contact.$1, displayName: contact.$2);
      setState(() => _msg = 'İçe aktarıldı: ${r.totalMessages} mesaj. Senin: ${r.ownMessages}, karşı taraf: '
          '${r.otherMessages}. Senin çıkartmaların: ${r.ownStickers}, dosyadaki çıkartma: ${r.stickerFiles}.');
    } catch (e) {
      setState(() => _msg = 'Dosya çözümlenemedi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _chooseOwner(ChatExport ex) {
    final parts = ex.participants;
    final known = parts.keys.where((p) => svc.repo.ownerNames.contains(p)).toList();
    return showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Bu sohbette sen hangisisin?'),
        children: [
          for (final e in parts.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.key),
              child: Text('${e.key}  (${e.value} mesaj)${known.contains(e.key) ? '  ✓' : ''}'),
            ),
        ],
      ),
    );
  }

  /// Rehberden kişi seçimi; rehberde yoksa sohbet adıyla ayrı profil.
  Future<(String, String)?> _chooseContact(ChatExport ex) async {
    final contacts = await PhonebookSource.load();
    if (!mounted) return null;
    final ctl = TextEditingController();
    return showDialog<(String, String)>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final q = ctl.text.toLowerCase();
        final list = contacts.where((p) => q.isEmpty || p.displayName.toLowerCase().contains(q)).take(60).toList();
        return AlertDialog(
          title: const Text('Bu sohbet kiminle?'),
          content: SizedBox(
            width: double.maxFinite,
            height: 420,
            child: Column(children: [
              TextField(controller: ctl, onChanged: (_) => set(() {}), decoration: const InputDecoration(hintText: 'Rehberde ara')),
              if (contacts.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('Rehber okunamadı (izin verilmemiş olabilir).'),
                ),
              Expanded(
                child: ListView(children: [
                  for (final p in list)
                    ListTile(
                      dense: true,
                      title: Text(p.displayName),
                      subtitle: Text(p.phones.isEmpty ? '' : _mask(p.phones.first)),
                      onTap: () => Navigator.pop(c, (p.id, p.displayName)),
                    ),
                ]),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
            if (ex.chatName != null)
              TextButton(
                onPressed: () => Navigator.pop(c, ('wa:${ex.chatName}', ex.chatName!)),
                child: Text('Rehberde yok: ${ex.chatName}'),
              ),
          ],
        );
      }),
    );
  }

  static String _mask(String n) {
    final d = normalizePhone(n);
    return d.length <= 4 ? d : '…${d.substring(d.length - 4)}';
  }

  // ------------------------------------------------------------------ profiller
  Widget _profilesCard() {
    final ps = svc.repo.profiles.values.toList()..sort((a, b) => b.style.messageCount.compareTo(a.style.messageCount));
    return _card(
      'Kişi profilleri',
      subtitle: 'Her kişinin tarzı ayrı tutulur; bir kişinin geçmişi başka kişiye kullanılmaz.',
      [
        if (ps.isEmpty) const Text('Henüz içe aktarılmış sohbet yok.', style: TextStyle(color: Colors.white60)),
        for (final p in ps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(p.displayName, style: const TextStyle(color: Colors.white)),
            subtitle: Text(
              '${relationLabels[p.relation]} · senin ${p.style.messageCount} mesajın'
              '${p.autoReplyAllowed ? ' · otomatik yanıt izni var' : ''}',
              style: const TextStyle(color: Colors.white60),
            ),
            trailing: const Icon(Icons.chevron_right, color: Colors.white54),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => ContactProfileScreen(profileKey: p.key)))
                .then((_) => setState(() {})),
          ),
        if (svc.repo.stickers.isNotEmpty)
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StickerScreen())),
            icon: const Icon(Icons.emoji_emotions_outlined),
            label: Text('Çıkartmalar (${svc.repo.stickers.length})'),
          ),
      ],
    );
  }

  // ------------------------------------------------------------------ otomatik yanıt
  Widget _autoReplyCard() => FutureBuilder<bool>(
        future: svc.otherJarvisInstalled(),
        builder: (c, snap) => _card(
          'Otomatik yanıt',
          subtitle: 'Varsayılan kapalı. Açık olsa bile yalnızca izin verdiğin kişilere, kendini JARVIS olarak '
              'tanıtarak cevap verir ve sen yazmaya başladığında hemen durur.',
          [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ana anahtar', style: TextStyle(color: Colors.white)),
              value: svc.autoReplyMaster,
              onChanged: (v) => svc.setAutoReplyMaster(v),
            ),
            if (snap.data == true)
              const Text(
                'Telefonunda diğer JARVIS uygulaması da yüklü. İkisi aynı anda otomatik cevap verirse aynı mesaja '
                'iki cevap gidebilir. Birinde otomatik yanıtı kapalı tut.',
                style: TextStyle(color: Colors.orangeAccent),
              ),
          ],
        ),
      );

  // ------------------------------------------------------------------ takma adlar
  Widget _aliasCard() {
    final list = _prefs?.getStringList('comm_aliases') ?? const <String>[];
    return _card(
      'Takma adlar',
      subtitle: 'Sesle "Aşkıma yaz" dediğinde rehberde kimin kastedildiği. Rehber adı mesajlarda kullanılmaz.',
      [
        for (final s in list)
          Text('• ${s.split('=').first}', style: const TextStyle(color: Colors.white70)),
        TextButton.icon(onPressed: _addAlias, icon: const Icon(Icons.add), label: const Text('Takma ad ekle')),
      ],
    );
  }

  Future<void> _addAlias() async {
    final ctl = TextEditingController();
    final nick = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Takma ad'),
        content: TextField(controller: ctl, decoration: const InputDecoration(hintText: 'örn. aşkım, babam')),
        actions: [FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Kişiyi seç'))],
      ),
    );
    if (nick == null || nick.isEmpty || !mounted) return;
    final ex = ChatExport(const []);
    final contact = await _chooseContact(ex);
    if (contact == null) return;
    await svc.setAlias(nick, contact.$1);
    _prefs = await SharedPreferences.getInstance();
    setState(() {});
  }

  // ------------------------------------------------------------------ arama sekreteri
  Widget _callCard() {
    final p = _prefs;
    if (p == null) return const SizedBox.shrink();
    final enabled = p.getBool('call_sec_enabled') ?? false;
    final mode = p.getString('call_sec_mode') ?? 'unknown';
    return _card(
      'Telefon sekreteri',
      subtitle: 'Gelen aramayı sesle duyurur; "aç" ya da "reddet" diyebilirsin. Android, uygulamaların arama '
          'içinde konuşmasına ve arayanı dinlemesine izin vermez.',
      [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Açık', style: TextStyle(color: Colors.white)),
          value: enabled,
          onChanged: (v) async {
            if (v && !await NativeComm.instance.callScreeningRoleHeld()) {
              await NativeComm.instance.requestCallScreeningRole();
            }
            await p.setBool('call_sec_enabled', v);
            setState(() {});
          },
        ),
        DropdownButton<String>(
          value: mode,
          dropdownColor: const Color(0xFF0B1420),
          style: const TextStyle(color: Colors.white),
          items: const [
            DropdownMenuItem(value: 'all', child: Text('Tüm aramalar')),
            DropdownMenuItem(value: 'unknown', child: Text('Yalnızca bilinmeyen numaralar')),
            DropdownMenuItem(value: 'selected', child: Text('Seçtiğim kişiler')),
            DropdownMenuItem(value: 'busy', child: Text('Rahatsız etmeyin açıkken')),
          ],
          onChanged: (v) async {
            await p.setString('call_sec_mode', v ?? 'unknown');
            setState(() {});
          },
        ),
        Row(children: [
          const Text('Duyurmadan önce bekle: ', style: TextStyle(color: Colors.white70)),
          DropdownButton<int>(
            value: p.getInt('call_sec_delay') ?? 0,
            dropdownColor: const Color(0xFF0B1420),
            style: const TextStyle(color: Colors.white),
            items: const [0, 5, 10, 20].map((s) => DropdownMenuItem(value: s, child: Text('$s sn'))).toList(),
            onChanged: (v) async {
              await p.setInt('call_sec_delay', v ?? 0);
              setState(() {});
            },
          ),
        ]),
        if (mode == 'selected')
          TextButton.icon(
            onPressed: _pickCallContact,
            icon: const Icon(Icons.person_add_alt),
            label: Text('Seçili kişiler (${(p.getString('call_sec_selected') ?? '').split(',').where((e) => e.isNotEmpty).length})'),
          ),
      ],
    );
  }

  Future<void> _pickCallContact() async {
    final contact = await _chooseContact(ChatExport(const []));
    if (contact == null) return;
    final contacts = await PhonebookSource.load();
    final pc = contacts.where((c) => c.id == contact.$1).firstOrNull;
    if (pc == null || pc.phones.isEmpty) return;
    final p = _prefs!;
    final cur = (p.getString('call_sec_selected') ?? '').split(',').where((e) => e.isNotEmpty).toSet();
    cur.addAll(pc.phones.map(normalizePhone));
    await p.setString('call_sec_selected', cur.join(','));
    setState(() {});
  }

  // ------------------------------------------------------------------ JARVIS kişiliği
  Widget _ownerCard() => _card(
        'JARVIS seni nasıl anlatır',
        subtitle: 'Biri "Rıza nasıl biri?" diye sorarsa yalnızca burada paylaşılabilir dediklerini kullanır.',
        [
          for (final t in svc.owner.shareableTraits)
            Row(children: [
              Expanded(child: Text('• $t', style: const TextStyle(color: Colors.white70))),
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: Colors.white38),
                onPressed: () async {
                  svc.owner.shareableTraits.remove(t);
                  await svc.saveState();
                  setState(() {});
                },
              ),
            ]),
          TextButton.icon(
            onPressed: () async {
              final t = await _ask('Paylaşılabilir bir özellik', 'örn. işine çok düşkündür');
              if (t == null || t.isEmpty) return;
              svc.owner.shareableTraits.add(t);
              await svc.saveState();
              setState(() {});
            },
            icon: const Icon(Icons.add),
            label: const Text('Ekle'),
          ),
          Text('Asla paylaşılmayacak konular: ${svc.owner.privateTopics.join(', ')}',
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      );

  // ------------------------------------------------------------------ yedek sağlayıcı
  Widget _backupCard() {
    final s = SettingsService.instance;
    return _card(
      'Yedek yapay zekâ sağlayıcısı',
      subtitle: 'Ana sağlayıcı ağ hatası, kota ya da sunucu hatası verirse bu kullanılır. Kişilik ve hafıza aynı kalır. '
          'Boş bırakırsan yedek yoktur. Kendi anahtarın; ücretli bir hizmeti biz açmayız.',
      [
        Text(s.hasBackupProvider ? 'Tanımlı: ${s.backupModel}' : 'Tanımlı değil',
            style: const TextStyle(color: Colors.white70)),
        TextButton.icon(onPressed: _editBackup, icon: const Icon(Icons.edit), label: const Text('Düzenle')),
      ],
    );
  }

  Future<void> _editBackup() async {
    final s = SettingsService.instance;
    final u = TextEditingController(text: s.backupBaseUrl);
    final k = TextEditingController(text: s.backupApiKey);
    final m = TextEditingController(text: s.backupModel);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Yedek sağlayıcı (OpenAI uyumlu)'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: u, decoration: const InputDecoration(labelText: 'Adres (…/v1)')),
          TextField(controller: k, obscureText: true, decoration: const InputDecoration(labelText: 'API anahtarı')),
          TextField(controller: m, decoration: const InputDecoration(labelText: 'Model')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (ok == true) {
      await s.setBackupProvider(baseUrl: u.text, apiKey: k.text, model: m.text);
      setState(() {});
    }
  }

  // ------------------------------------------------------------------ çekirdek haritası
  Widget _coreCard() => _card(
        'JARVIS CORE modülleri',
        subtitle: 'Tek JARVIS; bunlar arka plandaki yetenekler. Durumlar dürüsttür.',
        [
          for (final b in CoreBranch.values) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Text(coreBranchLabels[b]!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
            for (final m in coreModules.where((m) => m.branch == b))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${m.name}: ${moduleStateLabels[m.state]}'
                  '${m.plannedVersion != null && m.state != ModuleState.working ? ' (${m.plannedVersion == 'sonraki' ? 'sonraki sürümlere kaldı' : 'hedef ${m.plannedVersion}'})' : ''}'
                  '${m.note.isEmpty ? '' : ' · ${m.note}'}',
                  style: TextStyle(
                    color: switch (m.state) {
                      ModuleState.working => Colors.greenAccent,
                      ModuleState.partial => Colors.amberAccent,
                      _ => Colors.white54,
                    },
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ],
      );

  // ------------------------------------------------------------------ silme
  Widget _dangerCard() => _card('Veriler', [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
          onPressed: () async {
            final ok = await _confirm('Tüm iletişim verileri silinsin mi?',
                'İçe aktarılan sohbetler, profiller, çıkartmalar ve öğrenilen tarz telefondan silinir. Geri alınamaz.');
            if (!ok) return;
            await svc.repo.deleteAll();
            _snack('Silindi.');
            setState(() {});
          },
          icon: const Icon(Icons.delete_forever),
          label: const Text('Tüm iletişim verilerini sil'),
        ),
      ]);

  Future<String?> _ask(String title, String hint) {
    final ctl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctl, decoration: InputDecoration(hintText: hint)),
        actions: [FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Tamam'))],
      ),
    );
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Evet')),
          ],
        ),
      ) ??
      false;
}

// ==================================================================== kişi profili

class ContactProfileScreen extends StatefulWidget {
  final String profileKey;
  const ContactProfileScreen({super.key, required this.profileKey});
  @override
  State<ContactProfileScreen> createState() => _ContactProfileScreenState();
}

class _ContactProfileScreenState extends State<ContactProfileScreen> {
  final svc = CommService.instance;
  ContactProfile get cp => svc.repo.profiles[widget.profileKey]!;

  Future<void> _save() async {
    await svc.repo.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!svc.repo.profiles.containsKey(widget.profileKey)) {
      return const Scaffold(body: Center(child: Text('Profil silindi.')));
    }
    final s = cp.style;
    String pc(double v) => '${(v * 100).round()}';
    return Scaffold(
      backgroundColor: const Color(0xFF05080D),
      appBar: AppBar(backgroundColor: Colors.transparent, title: Text(cp.displayName)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('İlişki', style: TextStyle(color: _cyan)),
        DropdownButton<Relation>(
          value: cp.relation,
          dropdownColor: const Color(0xFF0B1420),
          style: const TextStyle(color: Colors.white),
          items: Relation.values.map((r) => DropdownMenuItem(value: r, child: Text(relationLabels[r]!))).toList(),
          onChanged: (v) {
            cp.relation = v ?? Relation.unknown;
            _save();
          },
        ),
        const SizedBox(height: 8),
        const Text('Öğrenilen tarz (senin mesajlarından sayıldı)', style: TextStyle(color: _cyan)),
        Text(
          s.messageCount == 0
              ? 'Bu kişiyle içe aktarılmış mesajın yok.'
              : '${s.messageCount} mesaj, ortalama ${s.avgWords.toStringAsFixed(1)} kelime. '
                  '100 mesajda: ${pc(s.emojiPerMessage)} emoji, ${pc(s.laughRate)} gülme, ${pc(s.slangRate)} argo, '
                  '${pc(s.typoRate)} yazım hatası, ${pc(s.endPeriodRate)} noktayla biten, ${pc(s.lowerStartRate)} küçük harfle başlayan. '
                  'Art arda ortalama ${s.burstSize.toStringAsFixed(1)} mesaj.',
          style: const TextStyle(color: Colors.white70),
        ),
        if (cp.addressTerms.isNotEmpty || s.addressTerms.isNotEmpty)
          Text('Hitaplar: ${{...s.addressTerms.keys, ...cp.addressTerms.keys}.where((t) => !cp.bannedTerms.contains(t)).join(', ')}',
              style: const TextStyle(color: Colors.white70)),
        if (cp.bannedTerms.isNotEmpty)
          Text('Kullanılmayacak hitaplar: ${cp.bannedTerms.join(', ')}', style: const TextStyle(color: Colors.white54)),
        const SizedBox(height: 12),
        const Text('Ayarlar', style: TextStyle(color: _cyan)),
        ..._sliders(),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Otomatik yanıt izni', style: TextStyle(color: Colors.white)),
          subtitle: const Text('Bu kişiye JARVIS kendini tanıtarak cevap verebilir.', style: TextStyle(color: Colors.white54)),
          value: cp.autoReplyAllowed,
          onChanged: (v) {
            cp.autoReplyAllowed = v;
            _save();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Düzeltmelerimden öğren', style: TextStyle(color: Colors.white)),
          subtitle: const Text('Taslağı değiştirip gönderdiğinde farkı bu kişinin tarzına ekler.',
              style: TextStyle(color: Colors.white54)),
          value: cp.learnFromEdits,
          onChanged: (v) {
            cp.learnFromEdits = v;
            _save();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Profesyonel dil (müşteri)', style: TextStyle(color: Colors.white)),
          value: cp.professional,
          onChanged: (v) {
            cp.professional = v;
            _save();
          },
        ),
        const SizedBox(height: 8),
        const Text('Notlar ve iç espriler', style: TextStyle(color: _cyan)),
        for (final n in [...cp.insideJokes.map((e) => '😄 $e'), ...cp.notes]) Text('• $n', style: const TextStyle(color: Colors.white70)),
        Wrap(spacing: 8, children: [
          TextButton(onPressed: () => _addTo(cp.notes, 'Not'), child: const Text('Not ekle')),
          TextButton(onPressed: () => _addTo(cp.insideJokes, 'İç espri'), child: const Text('İç espri ekle')),
          TextButton(onPressed: () => _addBanned(), child: const Text('Hitap yasakla')),
        ]),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TestChatScreen(profileKey: cp.key))),
          icon: const Icon(Icons.science_outlined),
          label: const Text('Test konuşması (hiçbir şey gönderilmez)'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
          onPressed: () async {
            await svc.repo.deleteContact(cp.key);
            if (context.mounted) Navigator.pop(context);
          },
          icon: const Icon(Icons.delete_outline),
          label: const Text('Bu kişinin verilerini sil'),
        ),
      ]),
    );
  }

  List<Widget> _sliders() {
    final sl = cp.sliders;
    Widget one(String label, double v, void Function(double) set) => Row(children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13))),
          Expanded(
            child: Slider(
              value: v,
              min: 0,
              max: 2,
              divisions: 8,
              label: v == 1 ? 'öğrenildiği gibi' : '${(v * 100).round()}%',
              onChanged: (x) => setState(() => set(x)),
              onChangeEnd: (_) => _save(),
            ),
          ),
        ]);
    return [
      one('Yazım hatası', sl.typo, (x) => sl.typo = x),
      one('Argo', sl.slang, (x) => sl.slang = x),
      one('Emoji', sl.emoji, (x) => sl.emoji = x),
      one('Noktalama', sl.punctuation, (x) => sl.punctuation = x),
      one('Uzunluk', sl.length, (x) => sl.length = x),
      one('Mizah', sl.humor, (x) => sl.humor = x),
      one('Samimiyet', sl.intimacy, (x) => sl.intimacy = x),
    ];
  }

  Future<void> _addTo(List<String> list, String title) async {
    final ctl = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctl),
        actions: [FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Ekle'))],
      ),
    );
    if (t == null || t.isEmpty) return;
    list.add(t);
    await _save();
  }

  Future<void> _addBanned() async {
    final ctl = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bu kişiye kullanılmayacak hitap'),
        content: TextField(controller: ctl),
        actions: [FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Ekle'))],
      ),
    );
    if (t == null || t.isEmpty) return;
    cp.bannedTerms.add(t.toLowerCase());
    await _save();
  }
}

// ==================================================================== test konuşması

class TestChatScreen extends StatefulWidget {
  final String profileKey;
  const TestChatScreen({super.key, required this.profileKey});
  @override
  State<TestChatScreen> createState() => _TestChatScreenState();
}

class _TestChatScreenState extends State<TestChatScreen> {
  final svc = CommService.instance;
  final _ctl = TextEditingController();
  final List<ChatLine> _lines = [];
  DraftResult? _draft;
  bool _busy = false;
  String? _err;

  ContactProfile get cp => svc.repo.profiles[widget.profileKey]!;

  Future<void> _send() async {
    final t = _ctl.text.trim();
    if (t.isEmpty) return;
    _ctl.clear();
    setState(() {
      _lines.add(ChatLine(t, false));
      _busy = true;
      _err = null;
      _draft = null;
    });
    try {
      final d = await svc.center.replies.draft(cp: cp, mode: CommMode.assistant, recent: _lines, incoming: t);
      setState(() => _draft = d);
    } catch (e) {
      setState(() => _err = 'Taslak hazırlanamadı (yapay zekâya ulaşılamadı).');
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF05080D),
        appBar: AppBar(backgroundColor: Colors.transparent, title: Text('Test: ${cp.displayName}')),
        body: Column(children: [
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Karşı tarafın yazacağı mesajı sen yaz. Taslak yalnızca burada görünür, kimseye gönderilmez.',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(12), children: [
              for (final l in _lines)
                Align(
                  alignment: l.fromMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: l.fromMe ? const Color(0xFF0E3B2E) : const Color(0xFF1A2230),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(l.text, style: const TextStyle(color: Colors.white)),
                  ),
                ),
              if (_busy) const LinearProgressIndicator(),
              if (_err != null) Text(_err!, style: const TextStyle(color: Colors.orangeAccent)),
              if (_draft != null)
                DraftFeedbackCard(
                  profile: cp,
                  draft: _draft!,
                  onAccept: (finalText) {
                    setState(() {
                      _lines.add(ChatLine(finalText, true));
                      _draft = null;
                    });
                  },
                ),
            ]),
          ),
          SafeArea(
            child: Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TextField(
                    controller: _ctl,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(hintText: 'Karşı taraf yazıyor…'),
                    onSubmitted: (_) => _send(),
                  ),
                ),
              ),
              IconButton(onPressed: _busy ? null : _send, icon: const Icon(Icons.send, color: _cyan)),
            ]),
          ),
        ]),
      );
}

/// Taslak altındaki geri bildirim düğmeleri; her biri profili gerçekten değiştirir.
class DraftFeedbackCard extends StatefulWidget {
  final ContactProfile profile;
  final DraftResult draft;
  final void Function(String finalText) onAccept;
  const DraftFeedbackCard({super.key, required this.profile, required this.draft, required this.onAccept});
  @override
  State<DraftFeedbackCard> createState() => _DraftFeedbackCardState();
}

class _DraftFeedbackCardState extends State<DraftFeedbackCard> {
  late final TextEditingController _ctl = TextEditingController(text: widget.draft.text);
  final Set<DraftFeedback> _given = {};

  Future<void> _fb(DraftFeedback f) async {
    widget.profile.applyFeedback(f, draft: widget.draft.text, usedAddress: widget.draft.usedAddress);
    await CommService.instance.repo.save();
    setState(() => _given.add(f));
  }

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFF0B1420),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Taslak', style: TextStyle(color: _cyan)),
            TextField(controller: _ctl, maxLines: null, style: const TextStyle(color: Colors.white)),
            if (widget.draft.stickerCategory != null)
              Text('Çıkartma önerisi: ${widget.draft.stickerCategory}', style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final f in DraftFeedback.values)
                ActionChip(
                  label: Text(feedbackLabels[f]!, style: const TextStyle(fontSize: 12)),
                  avatar: _given.contains(f) ? const Icon(Icons.check, size: 16) : null,
                  onPressed: _given.contains(f) ? null : () => _fb(f),
                ),
            ]),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () async {
                  final t = _ctl.text.trim();
                  if (t != widget.draft.text && widget.profile.learnFromEdit(widget.draft.text, t)) {
                    await CommService.instance.repo.save();
                  }
                  widget.onAccept(t);
                },
                child: const Text('Bu hali benim cevabım'),
              ),
            ),
          ]),
        ),
      );
}

// ==================================================================== çıkartmalar

class StickerScreen extends StatefulWidget {
  const StickerScreen({super.key});
  @override
  State<StickerScreen> createState() => _StickerScreenState();
}

class _StickerScreenState extends State<StickerScreen> {
  final repo = CommService.instance.repo;

  @override
  Widget build(BuildContext context) {
    final list = repo.stickers.values.toList();
    return Scaffold(
      backgroundColor: const Color(0xFF05080D),
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Çıkartmalar')),
      body: GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.all(8),
        children: [
          for (final s in list)
            InkWell(
              onTap: () => _label(s),
              child: Column(children: [
                Expanded(
                  child: FutureBuilder<Uint8List?>(
                    future: repo.stickerBytes(s.file),
                    builder: (c, snap) => snap.data == null
                        ? const Icon(Icons.image_not_supported, color: Colors.white24)
                        : Image.memory(snap.data!, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
                  ),
                ),
                Text(s.category, style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ]),
            ),
        ],
      ),
    );
  }

  Future<void> _label(StickerItem s) async {
    final cat = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Bu çıkartma ne anlatıyor?'),
        children: [
          for (final k in stickerCategories) SimpleDialogOption(onPressed: () => Navigator.pop(c, k), child: Text(k)),
        ],
      ),
    );
    if (cat == null) return;
    s.category = cat;
    await repo.save();
    setState(() {});
  }
}
