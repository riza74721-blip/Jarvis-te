import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../../services/app_usage_service.dart';
import '../../services/commute_traffic_service.dart';
import '../../services/conversational_memory_service.dart';
import '../../services/hermes_evolution_service.dart';
import '../../services/jarvis_service.dart';
import '../../services/macro_recorder_service.dart';
import '../../services/personality_service.dart';
import '../../services/phone_storage_service.dart';
import '../../services/proactive_agent_service.dart';
import '../../services/sentry_service.dart';
import '../../services/code_black_service.dart';
import '../../services/floating_copilot_service.dart';
import '../../services/settings_service.dart';
import '../../services/smart_home_service.dart';
import '../../services/system_diagnostics_service.dart';
import '../../services/vision_perception_service.dart';
import '../../services/voice_service.dart';
import '../../services/workflow_service.dart';
import '../../widgets/air_gestures_hud_widget.dart';
import '../../widgets/airspace_radar_dialog.dart';
import '../../widgets/arc_reactor_charging_dialog.dart';
import '../../widgets/network_audit_dialog.dart';
import '../../widgets/optical_solver_dialog.dart';
import '../../widgets/polyglot_diplomat_dialog.dart';
import 'permissions_screen.dart';
import '../../core/authority.dart';
import '../../services/stage7_service.dart';

/// Dedicated configuration suite for all J.A.R.V.I.S. autonomous capabilities:
/// - Always-On Voice & Speech Synthesis
/// - Personality & Emotional Intelligence
/// - Self-Evolving Workflows (Hermes Engine)
/// - Conversational Memory & Data Governance
/// - Hermes Self-Evolving tri-partite context (SOUL.md, USER.md, AGENT.md)
class JarvisSettingsScreen extends StatefulWidget {
  const JarvisSettingsScreen({super.key});

  @override
  State<JarvisSettingsScreen> createState() => _JarvisSettingsScreenState();
}

class _JarvisSettingsScreenState extends State<JarvisSettingsScreen> {
  final _settings = SettingsService.instance;
  final _hermes = HermesEvolutionService.instance;

  @override
  void initState() {
    super.initState();
    _hermes.init().then((_) {
      if (mounted) setState(() {});
    });
    _hermes.addListener(_onHermesChanged);
    SentryService.instance.addListener(_onHermesChanged);
  }

  @override
  void dispose() {
    _hermes.removeListener(_onHermesChanged);
    SentryService.instance.removeListener(_onHermesChanged);
    super.dispose();
  }

  void _onHermesChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.6),
                  width: 1.2,
                ),
              ),
              child: const Icon(
                Icons.shield_outlined,
                size: 16,
                color: Color(0xFF00E5FF),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'J.A.R.V.I.S.',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          _sectionTitle('JARVIS Ekranı (HUD Görsel Stili)'),
          _screenStyleCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('Sürekli Dinleme ve Konuşma Sentezi'),
          _voiceCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('Kişilik ve Duygusal Zekâ'),
          _personalityCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('Kendini Geliştiren İş Akışları (Hermes Motoru)'),
          _workflowsCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('🛡️ Nöbetçi Modu (Hırsızlığa Karşı Bekçi)'),
          _sentryCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('⚡ Yüzen Ark Reaktörü HUD (Sistem Geneli Hologram)'),
          _arcReactorHudCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('📁 Doğrudan Depolama ve Sistem Telemetrisi (Dokunmadan)'),
          _directToolsCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('👁️ "Jarvis Göz" — Çok Modlu Kamera Algısı'),
          _jarvisEyeCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('🚀 Stark Süper Güçleri ve Siber Paket'),
          _starkSuperpowersCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('🪄 Otonom "Makro Kaydedici" (Hermes Becerileri)'),
          _macroRecorderCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('🏠 Akıllı Ev ve IoT Otomasyonu (Home Assistant)'),
          _smartHomeCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('🗺️ Proaktif Yol ve Anlık Trafik Uyarıları'),
          _commuteCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('🗣️ Proaktif Otonom Ses ve Zamanlanmış Hatırlatmalar'),
          _proactiveVoiceCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('Hafıza ve Gizlilik Yönetimi'),
          _privacyCard(theme),
          const SizedBox(height: 20),
          _sectionTitle('Hermes Kendini Geliştiren Bağlam (SOUL, USER, AGENT)'),
          _hermesEvolutionCard(theme),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(
          text
              .replaceAll('i', 'İ')
              .replaceAll('ı', 'I')
              .toUpperCase(),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );

  // ---------------------------------------------------------------------------
  // 0. JARVIS Screen (Visual Style) Card
  // ---------------------------------------------------------------------------
  Widget _screenStyleCard(ThemeData theme) {
    final currentStyle = _settings.jarvisScreenStyle;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.4),
                      width: 1.0,
                    ),
                  ),
                  child: const Icon(
                    Icons.view_in_ar_rounded,
                    size: 20,
                    color: Color(0xFF00E5FF),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'JARVIS Ekran Modu',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'JARVIS modu için görsel hologram ekranını seç',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _screenStyleOption(
                    theme: theme,
                    title: 'Ark Reaktörü',
                    subtitle: '3B Küresel Çekirdek ve Jiroskop',
                    icon: Icons.blur_circular_rounded,
                    isSelected: currentStyle == JarvisScreenStyle.arcReactor,
                    onTap: () async {
                      await _settings.setJarvisScreenStyle(JarvisScreenStyle.arcReactor);
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _screenStyleOption(
                    theme: theme,
                    title: 'Jarvis',
                    subtitle: '3B Iron Man Hologram Zırhı',
                    icon: Icons.accessibility_new_rounded,
                    isSelected: currentStyle == JarvisScreenStyle.jarvis,
                    onTap: () async {
                      await _settings.setJarvisScreenStyle(JarvisScreenStyle.jarvis);
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _screenStyleOption({
    required ThemeData theme,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    const activeColor = Color(0xFF00E5FF);
    final borderColor = isSelected ? activeColor : theme.colorScheme.outline.withValues(alpha: 0.25);
    final bgColor = isSelected
        ? activeColor.withValues(alpha: 0.12)
        : (theme.brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.03)
            : Colors.black.withValues(alpha: 0.02));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 1.8 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: isSelected ? activeColor : theme.colorScheme.onSurfaceVariant,
                ),
                Icon(
                  isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: isSelected ? activeColor : theme.colorScheme.outline.withValues(alpha: 0.5),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: isSelected ? activeColor : theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Voice & Speech Synthesis Card
  // ---------------------------------------------------------------------------
  Widget _voiceCard(ThemeData theme) {
    final neuralVoiceOptions = [
      ('tr-TR-AhmetNeural', 'Ahmet — Türkçe erkek, önerilen', 'Doğal, sıcak ve net Türkçe erkek sesi'),
      ('tr-TR-EmelNeural', 'Emel — Türkçe kadın', 'Doğal, akıcı Türkçe kadın sesi'),
      ('en-GB-RyanNeural', 'Ryan (İngiliz Nöral - Orijinal Jarvis, İngilizce)', 'Paul Bettany tarzı, sıcak, net ve insansı'),
      ('en-GB-ThomasNeural', 'Thomas (İngiliz Nöral - Sohbet, İngilizce)', 'Doğal İngiliz vurgusu ve akıcı söyleyiş'),
      ('en-US-GuyNeural', 'Guy (ABD Nöral - Stüdyo Erkek, İngilizce)', 'Cilalı, otoriter Amerikan spiker tonu'),
      ('en-US-ChristopherNeural', 'Christopher (ABD Nöral - Kendinden Emin, İngilizce)', 'Doğrudan, net ve odaklı'),
      ('en-IE-EmilyNeural', 'Emily (İrlandalı Nöral - F.R.I.D.A.Y., İngilizce)', 'Sevimli, canlı İrlanda aksanı'),
    ];
    // Kayıtlı ses listede yoksa (ör. başka bir Türkçe ses) açılır menü hata vermesin diye ekle.
    final savedVoice = _settings.jarvisNeuralVoice;
    if (!neuralVoiceOptions.any((o) => o.$1 == savedVoice)) {
      neuralVoiceOptions.add((savedVoice, savedVoice, ''));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Always-on Hands-free toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Sürekli Dinleme (Her Zaman Açık)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: const Text(
                'Masa modu: arka planda sessizce dinler, odadaki konuşmaları yok sayar ve "Hey Jarvis" deyince uyanır',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.jarvisAlwaysOn,
              onChanged: (val) async {
                await _settings.setJarvisAlwaysOn(val);
                if (val) {
                  JarvisService.instance.ensureAlwaysOnRunning();
                } else {
                  JarvisService.instance.stopAlwaysOn();
                }
                setState(() {});
              },
            ),
            const Divider(height: 24),

            // Ultra-Realistic Neural Voice Toggle & Selector
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Ultra Gerçekçi Stüdyo Nöral Ses',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: const Text(
                'Yayın kalitesinde doğal insan sesi sentezi (çevrimdışıyken otomatik yedeğe geçer)',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.useNeuralVoice,
              onChanged: (val) async {
                await _settings.setUseNeuralVoice(val);
                setState(() {});
              },
            ),
            const SizedBox(height: 8),

            const Text(
              'Ses Modeli ve Kişilik',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Jarvis\'in sesli yanıtları için stüdyo insan sesini seç.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _settings.jarvisNeuralVoice,
                    isExpanded: true,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: neuralVoiceOptions.map((opt) {
                      return DropdownMenuItem<String>(
                        value: opt.$1,
                        child: Text(
                          opt.$2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (newVoice) async {
                      if (newVoice != null) {
                        await _settings.setJarvisNeuralVoice(newVoice);
                        setState(() {});
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: 'Sesi dene',
                  icon: const Icon(Icons.volume_up_rounded, size: 22),
                  onPressed: () async {
                    await VoiceService.instance.speak(
                      'Tüm sistemler çalışıyor efendim. Komutunuzu bekliyorum.',
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Personality & Tone Card
  // ---------------------------------------------------------------------------
  Widget _personalityCard(ThemeData theme) {
    final personality = PersonalityService.instance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kişilik Tipi',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              personality.archetypeDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            SegmentedButton<PersonalityArchetype>(
              segments: const [
                ButtonSegment(
                  value: PersonalityArchetype.jarvis,
                  label: Text('JARVIS', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.shield_outlined, size: 16),
                ),
                ButtonSegment(
                  value: PersonalityArchetype.companion,
                  label: Text('Arkadaş', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.favorite_outline, size: 16),
                ),
                ButtonSegment(
                  value: PersonalityArchetype.cyberpunk,
                  label: Text('Siber', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.terminal, size: 16),
                ),
                ButtonSegment(
                  value: PersonalityArchetype.executive,
                  label: Text('Yönetici', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.business_center_outlined, size: 16),
                ),
              ],
              selected: {personality.archetype},
              onSelectionChanged: (val) async {
                await personality.setArchetype(val.first);
                setState(() {});
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Resmiyet ve Konuşma Tarzı',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            SegmentedButton<FormalityLevel>(
              segments: const [
                ButtonSegment(
                  value: FormalityLevel.casual,
                  label: Text('Samimi', style: TextStyle(fontSize: 12)),
                ),
                ButtonSegment(
                  value: FormalityLevel.balanced,
                  label: Text('Dengeli', style: TextStyle(fontSize: 12)),
                ),
                ButtonSegment(
                  value: FormalityLevel.formal,
                  label: Text('Resmî', style: TextStyle(fontSize: 12)),
                ),
              ],
              selected: {personality.formality},
              onSelectionChanged: (val) async {
                await personality.setFormality(val.first);
                setState(() {});
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Mizah ve Espri',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            SegmentedButton<HumorLevel>(
              segments: const [
                ButtonSegment(
                  value: HumorLevel.none,
                  label: Text('Yok', style: TextStyle(fontSize: 12)),
                ),
                ButtonSegment(
                  value: HumorLevel.subtle,
                  label: Text('Hafif', style: TextStyle(fontSize: 12)),
                ),
                ButtonSegment(
                  value: HumorLevel.high,
                  label: Text('Bol Espri', style: TextStyle(fontSize: 12)),
                ),
              ],
              selected: {personality.humor},
              onSelectionChanged: (val) async {
                await personality.setHumor(val.first);
                setState(() {});
              },
            ),
            const Divider(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Duygusal Zekâ ve Algılama',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Konuşma tarzından aciliyeti, stresi ve yorgunluğu algılar, sohbetteki empatiyi buna göre ayarlar',
                style: TextStyle(fontSize: 12),
              ),
              value: personality.emotionalAwarenessEnabled,
              onChanged: (val) async {
                await personality.setEmotionalAwarenessEnabled(val);
                setState(() {});
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Self-Evolving Workflows Card (Hermes Engine)
  // ---------------------------------------------------------------------------
  Widget _workflowsCard(ThemeData theme) {
    final workflows = WorkflowService.instance.workflows;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Kendini Geliştiren Beceriler ve İş Akışları',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: const Text(
                'Hermes Motoru: niyetini otomatik algılar ve donanım protokollerini devreye sokar',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.jarvisWorkflowsEnabled,
              onChanged: (val) async {
                await _settings.setJarvisWorkflowsEnabled(val);
                setState(() {});
              },
            ),
            if (_settings.jarvisWorkflowsEnabled) ...[
              const SizedBox(height: 8),
              Text(
                'ETKİN DONANIM PROTOKOLLERİ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              for (final wf in workflows) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        wf.id == 'study'
                            ? Icons.school_outlined
                            : (wf.id == 'night'
                                ? Icons.bedtime_outlined
                                : (wf.id == 'cinema'
                                    ? Icons.movie_outlined
                                    : Icons.work_outline)),
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              wf.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              wf.description,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Sesli tetikleyici: "${wf.triggerKeywords.take(3).join('", "')}"',
                              style: TextStyle(
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () async {
                          await WorkflowService.instance.executeWorkflow(wf);
                          await VoiceService.instance
                              .speak(wf.spokenConfirmation);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${wf.name} tetiklendi'),
                                duration: const Duration(seconds: 2),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        child:
                            const Text('Dene', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3a-1. Sentry Mode (Tactical Anti-Theft Watchdog) Card
  // ---------------------------------------------------------------------------
  Widget _sentryCard(ThemeData theme) {
    final sentry = SentryService.instance;
    final isArmed = sentry.isArmed;
    final ownerChat = _settings.telegramOwnerChatId;
    final hasTelegram = ownerChat.isNotEmpty;

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isArmed
              ? const Color(0xFFFF5252).withValues(alpha: 0.7)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          width: isArmed ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isArmed
                        ? const Color(0xFFFF5252).withValues(alpha: 0.2)
                        : theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isArmed ? Icons.shield : Icons.shield_outlined,
                    color: isArmed ? const Color(0xFFFF5252) : theme.colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Taktik Nöbetçi Bekçi',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        isArmed
                            ? 'AKTİF // İvmeölçer ve çevre izleniyor'
                            : 'BEKLEMEDE // Hareket sensörleri devre dışı',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isArmed ? const Color(0xFFFF5252) : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: isArmed,
                  activeThumbColor: const Color(0xFFFF5252),
                  onChanged: (val) async {
                    if (val) {
                      await sentry.armSentry();
                    } else {
                      await sentry.disarmSentry();
                    }
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Aktif bekçi, telefonun izinsiz ellenmesini algılar, sert bir güvenlik uyarısı seslendirir, ön kamerayla sessizce fotoğraf çeker ve fotoğrafı hemen eşleştirilmiş Telegram hesabına gönderir.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: hasTelegram
                    ? Colors.green.withValues(alpha: 0.1)
                    : Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: hasTelegram
                      ? Colors.green.withValues(alpha: 0.3)
                      : Colors.amber.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    hasTelegram ? Icons.telegram : Icons.warning_amber_rounded,
                    color: hasTelegram ? Colors.greenAccent : Colors.amber,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasTelegram
                          ? 'Telegram Bağlantısı: Bağlı (Sohbet ID: $ownerChat)'
                          : 'Telegram Bağlantısı: Eşleştirilmedi. Fotoğraf gönderimi için Ayarlar\'dan yapılandır.',
                      style: TextStyle(
                        fontSize: 11,
                        color: hasTelegram ? Colors.greenAccent : Colors.amber,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (sentry.lastBreachTime != null) ...[
              const SizedBox(height: 10),
              Text(
                'Son ihlal olayı: ${sentry.lastBreachTime}',
                style: const TextStyle(fontSize: 11, color: Color(0xFFFF5252), fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3a-2. Floating Arc-Reactor HUD Hologram Card
  // ---------------------------------------------------------------------------
  Widget _arcReactorHudCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: const Color(0xFF00E5FF).withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bolt,
                    color: Color(0xFF00E5FF),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Yüzen Ark Reaktörü HUD',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        'Sistem Geneli Holografik Katman',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF00E5FF),
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00E5FF).withValues(alpha: 0.2),
                    foregroundColor: const Color(0xFF00E5FF),
                    elevation: 0,
                    side: const BorderSide(color: Color(0xFF00E5FF), width: 1),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  icon: const Icon(Icons.open_in_new, size: 14),
                  label: const Text('Aç/Kapat', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  onPressed: () async {
                    if (await FlutterOverlayWindow.isActive()) {
                      await FlutterOverlayWindow.closeOverlay();
                    } else {
                      final granted = await FlutterOverlayWindow.isPermissionGranted();
                      if (!granted) {
                        await FlutterOverlayWindow.requestPermission();
                      }
                      await FlutterOverlayWindow.showOverlay(
                        enableDrag: true,
                        overlayTitle: 'J.A.R.V.I.S. HUD',
                        overlayContent: 'Stark Ark Reaktörü Çekirdeği Etkin',
                        flag: OverlayFlag.defaultFlag,
                        visibility: NotificationVisibility.visibilityPublic,
                        positionGravity: PositionGravity.auto,
                        width: 110,
                        height: 110,
                      );
                    }
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Her tarayıcının ya da uygulamanın üstünde yüzer. Beklemedeyken camgöbeği parlar, sesini dinlerken zümrüt yeşiline döner, düşünürken ya da konuşurken altın sarısına geçer.\n\nHerhangi bir web sayfasında ya da makalede "Ekranı Özetle"ye dokun, J.A.R.V.I.S. sana net bir özet brifingi sesli okusun.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3a-3. Direct Storage & Telemetry (No UI Taps) Card
  // ---------------------------------------------------------------------------
  Widget _directToolsCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.teal.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.speed, color: Colors.tealAccent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Doğrudan Donanım ve Depolama Araçları',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        'Ekrana Dokunmadan // Yerel Sistem API\'leri',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.tealAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'J.A.R.V.I.S. rutin tanılama işleri için artık telefon ayarlarında gezinmez ya da ekrana dokunmaz. Donanım özellikleri, en çok kullanılan uygulamalar, ekran süresi istatistikleri ve dosya oluşturma doğrudan Android API\'leriyle yapılır.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.memory, size: 14),
                  label: const Text('Özellikleri Gör', style: TextStyle(fontSize: 11)),
                  onPressed: () async {
                    final spoken = await SystemDiagnosticsService.instance.getDiagnosticsSpoken();
                    await VoiceService.instance.speak(spoken);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(spoken), duration: const Duration(seconds: 4)),
                      );
                    }
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.apps, size: 14),
                  label: const Text('Popüler Uygulamalar', style: TextStyle(fontSize: 11)),
                  onPressed: () async {
                    final spoken = await AppUsageService.instance.getInstalledAppsSpoken();
                    await VoiceService.instance.speak(spoken);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(spoken), duration: const Duration(seconds: 3)),
                      );
                    }
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.pie_chart_outline, size: 14),
                  label: const Text('Ekran Süresi', style: TextStyle(fontSize: 11)),
                  onPressed: () async {
                    final spoken = await AppUsageService.instance.getTopUsedAppsSpoken();
                    await VoiceService.instance.speak(spoken);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(spoken), duration: const Duration(seconds: 4)),
                      );
                    }
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.note_add_outlined, size: 14),
                  label: const Text('Şarkı Dosyası Yaz', style: TextStyle(fontSize: 11)),
                  onPressed: () async {
                    const song = 'Elektrik Ufuklar — J.A.R.V.I.S.\nNeon nabızlar titanyum gövdede atıyor...';
                    final res = await PhoneStorageService.instance.createFile(
                      fileName: 'song.txt',
                      content: song,
                      folder: 'Download',
                    );
                    const msg = 'song.txt doğrudan İndirilenler klasörüne oluşturuldu!';
                    await VoiceService.instance.speak('song.txt dosyasını doğrudan İndirilenler klasörünüze oluşturdum efendim.');
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res['success'] == true ? msg : 'Hata: ${res['message']}')),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3b. "Jarvis Eye" Multimodal Camera & Optical Perception Card
  // ---------------------------------------------------------------------------
  Widget _jarvisEyeCard(ThemeData theme) {
    final vision = VisionPerceptionService.instance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Jarvis Göz Optik Algı',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Anlık kamera görüntüsü ve optik analiz (nesneleri, belgeleri, fiziksel hataları, fişleri, devre kartlarını inceler); yapay zekâ ile görsel yorum',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.jarvisEyeEnabled,
              onChanged: (val) async {
                await _settings.setJarvisEyeEnabled(val);
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                icon: vision.isInspecting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.remove_red_eye_outlined, size: 18),
                label: Text(vision.isInspecting
                    ? 'Optik hedef taranıyor...'
                    : 'Jarvis Göz Çekimini Dene'),
                onPressed: vision.isInspecting
                    ? null
                    : () async {
                        final result = await vision.inspectOpticalSnapshot();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(result.spokenSummary),
                              duration: const Duration(seconds: 4),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          setState(() {});
                        }
                      },
              ),
            ),
            if (vision.lastResult != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.radar_outlined,
                          size: 14,
                          color: Color(0xFF00E5FF),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'SON OPTİK TELEMETRİ',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: Color(0xFF00E5FF),
                            fontFamily: 'monospace',
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${vision.lastResult!.timestamp.hour.toString().padLeft(2, '0')}:${vision.lastResult!.timestamp.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF00E5FF),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      vision.lastResult!.spokenSummary,
                      style: const TextStyle(fontSize: 12.5, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3b-2. Stark Superpowers & Cyber Suite Card
  // ---------------------------------------------------------------------------
  Widget _starkSuperpowersCard(ThemeData theme) {
    const cyan = Color(0xFF00E5FF);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.shield_outlined, color: cyan, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Stark Taktik Süper Güçler Paketi',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Dokunmadan yakınlık hareketleri, şarja takınca Ark Reaktörü telemetrisi, canlı sesli çeviri, hava sahası radarı ve siber savunma ağ denetimi.',
              style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
            ),
            const Divider(height: 24),

            // 1. Air Gestures
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.pan_tool_outlined, color: cyan),
              title: const Text('Iron Man Dokunmadan Hava Hareketleri'),
              subtitle: const Text('Atlamak, duraklatmak ya da ekran görüntüsü almak için elini yakınlık sensörünün üstünde salla veya tut'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: cyan.withValues(alpha: 0.15),
                  foregroundColor: cyan,
                  side: const BorderSide(color: cyan, width: 1.0),
                ),
                onPressed: () {
                  showDialog(
                    context: context,
                    barrierColor: Colors.black.withValues(alpha: 0.65),
                    builder: (_) => const AirGesturesHudWidget(),
                  );
                },
                child: const Text('Hava HUD'),
              ),
            ),
            const SizedBox(height: 8),

            // 2. Arc Reactor Charging Telemetry
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bolt, color: Color(0xFFFFD54F)),
              title: const Text('Ark Reaktörü Şarj Telemetrisi'),
              subtitle: const Text('Şarj takılınca sinematik parlayan HUD ve sesli güç (watt) bilgisi'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD54F).withValues(alpha: 0.15),
                  foregroundColor: const Color(0xFFFFD54F),
                  side: const BorderSide(color: Color(0xFFFFD54F), width: 1.0),
                ),
                onPressed: () {
                  showDialog(
                    context: context,
                    barrierColor: Colors.black.withValues(alpha: 0.7),
                    builder: (_) => const ArcReactorChargingDialog(),
                  );
                },
                child: const Text('HUD\'u Dene'),
              ),
            ),
            const SizedBox(height: 8),

            // 3. Polyglot Diplomat
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.translate, color: Color(0xFF64B5F6)),
              title: const Text('Çok Dilli Diplomat (Canlı Çevirmen)'),
              subtitle: const Text('14\'ten fazla dil arasında iki yönlü, anlık sesli tercüman'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF64B5F6).withValues(alpha: 0.15),
                  foregroundColor: const Color(0xFF64B5F6),
                  side: const BorderSide(color: Color(0xFF64B5F6), width: 1.0),
                ),
                onPressed: () {
                  showDialog(
                    context: context,
                    barrierColor: Colors.black.withValues(alpha: 0.65),
                    builder: (_) => const PolyglotDiplomatDialog(),
                  );
                },
                child: const Text('Çevir'),
              ),
            ),
            const SizedBox(height: 8),

            // 4. Gizlilik perdesi
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_person_outlined, color: Colors.redAccent),
              title: const Text('Gizlilik perdesi'),
              subtitle: const Text('Ekranı siyah bir perdeyle gizler, telefonu kilitlemez. Kaldırmak için düğmeye basılı tut; kimlik koruması açıksa doğrulama istenir.'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.withValues(alpha: 0.18),
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent, width: 1.0),
                ),
                onPressed: () {
                  CodeBlackService.instance.arm();
                },
                child: const Text('Perdeyi aç'),
              ),
            ),
            const SizedBox(height: 8),

            // 5. Floating Co-Pilot
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.picture_in_picture_alt, color: Color(0xFFBA68C8)),
              title: const Text('Holografik Yüzen Yardımcı Pilot'),
              subtitle: const Text('Diğer uygulamaların üstünde Ark Reaktörü baloncuğu (WhatsApp, Chrome, Amazon)'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFBA68C8).withValues(alpha: 0.15),
                  foregroundColor: const Color(0xFFBA68C8),
                  side: const BorderSide(color: Color(0xFFBA68C8), width: 1.0),
                ),
                onPressed: () async {
                  await FloatingCopilotService.instance.activateOverlay();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Yüzen Yardımcı Pilot ekranda etkin'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                child: const Text('Başlat'),
              ),
            ),
            const SizedBox(height: 8),

            // 6. Overhead Airspace Radar
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.radar, color: Color(0xFF00E676)),
              title: const Text('Hava Sahası ve Uydu Radarı'),
              subtitle: const Text('"Jarvis, üstümde ne uçuyor?" — Canlı ADS-B uçuşları ve ISS geçişleri'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E676).withValues(alpha: 0.15),
                  foregroundColor: const Color(0xFF00E676),
                  side: const BorderSide(color: Color(0xFF00E676), width: 1.0),
                ),
                onPressed: () {
                  showDialog(
                    context: context,
                    barrierColor: Colors.black.withValues(alpha: 0.7),
                    builder: (_) => const AirspaceRadarDialog(),
                  );
                },
                child: const Text('Radar'),
              ),
            ),
            const SizedBox(height: 8),

            // 7. Optical HUD Solver
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.document_scanner_outlined, color: Color(0xFFFFB300)),
              title: const Text('Anlık Optik HUD Çözücü'),
              subtitle: const Text('Kamerayı matematik denklemlerine, ekrandaki hata kayıtlarına tut ya da hesabı bölüştür'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFB300).withValues(alpha: 0.15),
                  foregroundColor: const Color(0xFFFFB300),
                  side: const BorderSide(color: Color(0xFFFFB300), width: 1.0),
                ),
                onPressed: () {
                  showDialog(
                    context: context,
                    barrierColor: Colors.black.withValues(alpha: 0.7),
                    builder: (_) => const OpticalSolverDialog(),
                  );
                },
                child: const Text('AR ile Çöz'),
              ),
            ),
            const SizedBox(height: 8),

            // 8. Network Cyber Security Audit
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.security, color: cyan),
              title: const Text('Ağ Güvenliği ve Wi-Fi Tarayıcı'),
              subtitle: const Text('Yerel ağı tarar, ARP MAC adreslerini çözer, RTSP IP kameraları ve SSH portlarını yoklar'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: cyan.withValues(alpha: 0.15),
                  foregroundColor: cyan,
                  side: const BorderSide(color: cyan, width: 1.0),
                ),
                onPressed: () {
                  showDialog(
                    context: context,
                    barrierColor: Colors.black.withValues(alpha: 0.7),
                    builder: (_) => const NetworkAuditDialog(),
                  );
                },
                child: const Text('Ağı Denetle'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3c. Autonomous "Macro Recorder" (Hermes Skills) Card
  // ---------------------------------------------------------------------------
  Widget _macroRecorderCard(ThemeData theme) {
    final recorder = MacroRecorderService.instance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Otonom Makro Kaydı',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Diğer uygulamalardaki dokunma adımlarını erişilebilirlik olaylarıyla kaydeder ve AGENT.md içinde adlandırılmış, çalıştırılabilir becerilere dönüştürür',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.macroRecorderEnabled,
              onChanged: (val) async {
                await _settings.setMacroRecorderEnabled(val);
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            if (recorder.isRecording) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5252).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFFF5252).withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.fiber_manual_record,
                          size: 14,
                          color: Color(0xFFFF5252),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'KAYDEDİLİYOR: "${recorder.activeMacroGoal}"',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFF5252),
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Adımları istediğin uygulamada göster. Erişilebilirlik olayları görev adımlarına dönüştürülüyor.',
                      style: TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5252),
                        ),
                        icon: const Icon(Icons.stop, size: 16),
                        label: const Text('Durdur ve AGENT.md\'ye Kaydet'),
                        onPressed: () async {
                          final skill = await recorder.stopRecording();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('"${skill?.goal}" AGENT.md\'ye kaydedildi!'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            setState(() {});
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.fiber_manual_record_outlined, size: 16),
                  label: const Text('Makro Gösterimini Kaydetmeye Başla'),
                  onPressed: () {
                    _showStartMacroDialog();
                  },
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                const Text(
                  'KAYITLI MAKRO BECERİLERİ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const Spacer(),
                Text(
                  '${recorder.recordedMacros.length} kayıtlı',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (recorder.recordedMacros.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Henüz kayıtlı makro yok. Otonom bir beceri göstermek için "Kaydetmeye Başla"ya dokun ya da "Jarvis, makro kaydet <ad>" de.',
                  style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                ),
              )
            else
              ...recorder.recordedMacros.take(5).map(
                    (skill) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.bolt_outlined, size: 16, color: Color(0xFFBA68C8)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  skill.goal,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${skill.steps.length} temel adım • ${skill.successCount} kez kullanıldı',
                                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.play_arrow_outlined, size: 20),
                            tooltip: 'Makroyu Oynat',
                            onPressed: () async {
                              await recorder.replaySkill(skill);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            tooltip: 'Makroyu Sil',
                            onPressed: () async {
                              await recorder.deleteSkill(skill.id);
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  void _showStartMacroDialog() {
    final controller = TextEditingController(text: 'Spotify\'ı aç ve spor listesini çal');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Otonom Makro Kaydet'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bu makronun amacını günlük dille yaz. Kayıt başlayınca adımları telefonundaki herhangi bir uygulamada yap:',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Makro Amacı',
                border: OutlineInputBorder(),
                hintText: 'ör. Starbucks\'tan her zamanki kahvemi sipariş et',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.fiber_manual_record, size: 16),
            label: const Text('Kaydetmeye Başla'),
            onPressed: () async {
              final goal = controller.text.trim();
              Navigator.pop(ctx);
              if (goal.isNotEmpty) {
                await MacroRecorderService.instance.startRecording(goal);
                setState(() {});
              }
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3d. Smart Home & IoT Automation Card
  // ---------------------------------------------------------------------------
  Widget _smartHomeCard(ThemeData theme) {
    final smartHome = SmartHomeService.instance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Akıllı Ev ve IoT Kontrolleri',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Home Assistant için yerel ağ REST/webhook kontrolleri (ışıklar, anahtarlar, sahneler); sesli tetikleyiciler ve Gece/Sinema protokolü entegrasyonu',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.smartHomeEnabled,
              onChanged: (val) async {
                await _settings.setSmartHomeEnabled(val);
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _settings.homeAssistantUrl,
              decoration: const InputDecoration(
                labelText: 'Home Assistant Temel URL',
                hintText: 'http://homeassistant.local:8123',
                prefixIcon: Icon(Icons.link, size: 18),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              style: const TextStyle(fontSize: 13),
              onChanged: (val) async {
                await _settings.setHomeAssistantUrl(val);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: _settings.homeAssistantToken,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Uzun Ömürlü Erişim Anahtarı (Bearer)',
                hintText: 'eyJhbGciOi...',
                prefixIcon: Icon(Icons.key_outlined, size: 18),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              style: const TextStyle(fontSize: 13),
              onChanged: (val) async {
                await _settings.setHomeAssistantToken(val);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: _settings.smartHomeDefaultEntity,
              decoration: const InputDecoration(
                labelText: 'Varsayılan Hedef Cihaz (Entity ID)',
                hintText: 'light.living_room',
                prefixIcon: Icon(Icons.lightbulb_outline, size: 18),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              style: const TextStyle(fontSize: 13),
              onChanged: (val) async {
                await _settings.setSmartHomeDefaultEntity(val);
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: smartHome.isConnecting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.network_check, size: 16),
                    label: const Text('Bağlantıyı Dene', style: TextStyle(fontSize: 12)),
                    onPressed: smartHome.isConnecting
                        ? null
                        : () async {
                            final res = await smartHome.checkConnection();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(res.message),
                                  duration: const Duration(seconds: 3),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              setState(() {});
                            }
                          },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () async {
                    await smartHome.turnOn();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Işık AÇMA sinyali gönderildi'),
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  child: const Text('AÇ', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 6),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () async {
                    await smartHome.turnOff();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Işık KAPATMA sinyali gönderildi'),
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  child: const Text('KAPAT', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3e. Proactive Commute & Real-Time Traffic Warnings Card
  // ---------------------------------------------------------------------------
  Widget _commuteCard(ThemeData theme) {
    final commute = CommuteTrafficService.instance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Proaktif Yol ve Trafik Uyarıları',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Takvimdeki toplantılarına göre anlık yol süresini ve yoğun saat trafiğini hesaplar, ne zaman çıkman gerektiğini önceden söyler',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.proactiveCommuteEnabled,
              onChanged: (val) async {
                await _settings.setProactiveCommuteEnabled(val);
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _settings.commuteHomeAddress,
              decoration: const InputDecoration(
                labelText: 'Ev / Başlangıç Adresi',
                hintText: 'ör. Kadıköy, İstanbul ya da şehir merkezi',
                prefixIcon: Icon(Icons.home_outlined, size: 18),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              style: const TextStyle(fontSize: 13),
              onChanged: (val) async {
                await _settings.setCommuteHomeAddress(val);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: _settings.commuteWorkAddress,
              decoration: const InputDecoration(
                labelText: 'İş / Olağan Varış Noktası',
                hintText: 'ör. Teknopark ya da Stark Kulesi',
                prefixIcon: Icon(Icons.business_outlined, size: 18),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              style: const TextStyle(fontSize: 13),
              onChanged: (val) async {
                await _settings.setCommuteWorkAddress(val);
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                icon: commute.isChecking
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.directions_car_outlined, size: 16),
                label: Text(commute.isChecking
                    ? 'Canlı rota hesaplanıyor...'
                    : 'Canlı Yol ve Trafik Durumunu Gör'),
                onPressed: commute.isChecking
                    ? null
                    : () async {
                        final status = await commute.checkCommute();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(status.spokenSummary),
                              duration: const Duration(seconds: 4),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          setState(() {});
                        }
                      },
              ),
            ),
            if (commute.lastStatus != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.traffic_outlined,
                          size: 15,
                          color: commute.lastStatus!.trafficSeverity == TrafficSeverity.heavy
                              ? const Color(0xFFFF5252)
                              : (commute.lastStatus!.trafficSeverity == TrafficSeverity.moderate
                                  ? const Color(0xFFFFB300)
                                  : const Color(0xFF00E676)),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          commute.lastStatus!.severityLabel
                              .replaceAll('i', 'İ')
                              .replaceAll('ı', 'I')
                              .toUpperCase(),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: commute.lastStatus!.trafficSeverity == TrafficSeverity.heavy
                                ? const Color(0xFFFF5252)
                                : (commute.lastStatus!.trafficSeverity == TrafficSeverity.moderate
                                    ? const Color(0xFFFFB300)
                                    : const Color(0xFF00E676)),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${commute.lastStatus!.distanceKm} km',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      commute.lastStatus!.spokenSummary,
                      style: const TextStyle(fontSize: 12, height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3f. Proactive Autonomous Voice & Scheduled Nudges Card
  // ---------------------------------------------------------------------------
  Widget _proactiveVoiceCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Otonom Proaktif Sesli Hatırlatmalar',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: const Text(
                'Jarvis gece modu, ders çalışma saatleri, yaklaşan toplantılar ve kalan yapılacaklar hakkında seni sesli olarak uyarır',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.jarvisAutoSpeakEnabled,
              onChanged: (val) async {
                await _settings.setJarvisAutoSpeakEnabled(val);
                setState(() {});
              },
            ),
            if (_settings.jarvisAutoSpeakEnabled) ...[
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Eller Serbest Sesli Onay',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'Jarvis bir soru sorduktan sonra kısa süre dinler; telefona dokunmadan "Evet" ya da "Hayır" diyebilirsin',
                  style: TextStyle(fontSize: 12),
                ),
                value: _settings.proactiveVoiceConfirmationEnabled,
                onChanged: (val) async {
                  await _settings.setProactiveVoiceConfirmationEnabled(val);
                  setState(() {});
                },
              ),
              const Divider(height: 20),
              const Text(
                'OTONOM ZAMAN VE PLAN TETİKLEYİCİLERİ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: Color(0xFF00E5FF),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '🌙 Gece Modu Sesli Hatırlatma',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  '"Gece oldu efendim. Gece modunu açayım mı?" (21:00 – 23:30)',
                  style: TextStyle(fontSize: 12),
                ),
                value: _settings.proactiveNightModePrompt,
                onChanged: (val) async {
                  await _settings.setProactiveNightModePrompt(val);
                  setState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '📚 Ders ve Odak Protokolü Hatırlatması',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Öğleden sonraki odak saatlerinde Ders Protokolünü açıp dikkat dağıtıcıları susturmayı önerir (14:00 – 16:30)',
                  style: TextStyle(fontSize: 12),
                ),
                value: _settings.proactiveStudyPrompt,
                onChanged: (val) async {
                  await _settings.setProactiveStudyPrompt(val);
                  setState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '📅 Yaklaşan Toplantı ve Takvim Hatırlatmaları',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Takvimdeki etkinliklerden 15–30 dk önce kısa bilgi ve trafik kontrolüyle uyarır',
                  style: TextStyle(fontSize: 12),
                ),
                value: _settings.proactiveMeetingReminders,
                onChanged: (val) async {
                  await _settings.setProactiveMeetingReminders(val);
                  setState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '📋 Kalan Görevlerin Gözden Geçirilmesi',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Akşam, gündemdeki öncelikli işlerin durumunu sorar (17:00 – 19:30)',
                  style: TextStyle(fontSize: 12),
                ),
                value: _settings.proactiveTaskReminderPrompt,
                onChanged: (val) async {
                  await _settings.setProactiveTaskReminderPrompt(val);
                  setState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '☀️ Sabah Brifingi Rutini',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Uyandığında hava durumu, takvim ve önemli haberleri okumayı önerir (07:00 – 09:30)',
                  style: TextStyle(fontSize: 12),
                ),
                value: _settings.proactiveMorningBriefingPrompt,
                onChanged: (val) async {
                  await _settings.setProactiveMorningBriefingPrompt(val);
                  setState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '🔋 Düşük Pil Uyarısı',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Pil %20\'nin altına düşünce uyarır ve Pil Tasarrufu protokolünü açmayı önerir',
                  style: TextStyle(fontSize: 12),
                ),
                value: _settings.proactiveBatteryAlert,
                onChanged: (val) async {
                  await _settings.setProactiveBatteryAlert(val);
                  setState(() {});
                },
              ),
              const Divider(height: 24),
              const Text(
                'PROAKTİF OTONOM HATIRLATMALARI DENE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: Color(0xFF00E5FF),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Jarvis\'in sesli konuşup eller serbest onayını ("Evet" / "Hayır") beklemesini denemek için birine dokun:',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.nightlight_round, size: 14),
                    label: const Text('Gece Modunu Dene', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      ProactiveAgentService.instance.testProactivePrompt('night');
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Gece modu hatırlatması deneniyor... Jarvis\'e "Evet" ya da "Hayır" de.'),
                          duration: Duration(seconds: 3),
                        ),
                      );
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.menu_book, size: 14),
                    label: const Text('Ders Protokolünü Dene', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      ProactiveAgentService.instance.testProactivePrompt('study');
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Ders protokolü hatırlatması deneniyor... Jarvis\'e "Evet" ya da "Hayır" de.'),
                          duration: Duration(seconds: 3),
                        ),
                      );
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 14),
                    label: const Text('Toplantı Uyarısını Dene', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      ProactiveAgentService.instance.testProactivePrompt('meeting');
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Toplantı uyarısı deneniyor... Jarvis\'e "Evet" ya da "Hayır" de.'),
                          duration: Duration(seconds: 3),
                        ),
                      );
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.check_circle_outline, size: 14),
                    label: const Text('Görev Gözden Geçirmeyi Dene', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      ProactiveAgentService.instance.testProactivePrompt('todo');
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Görev gözden geçirme deneniyor... Jarvis\'e "Evet" ya da "Hayır" de.'),
                          duration: Duration(seconds: 3),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Memory & Privacy Governance Card
  // ---------------------------------------------------------------------------
  Widget _privacyCard(ThemeData theme) {
    final memory = ConversationalMemoryService.instance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Önce Yerel Gizlilik Modu',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Yapay zekâyı tamamen cihaz üstünde Ollama (127.0.0.1:11434) ve çevrimdışı ses ile çalıştırır — cihazının dışına hiç veri gönderilmez',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.localFirstPrivacyMode,
              onChanged: (val) async {
                await _settings.setLocalFirstPrivacyMode(val);
                setState(() {});
              },
            ),
            const Divider(height: 20),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Hassas İşlemler İçin Onay İste',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Mesaj göndermeden, arama yapmadan ya da etkisi büyük cihaz işlemlerinden önce açıkça onay ister',
                style: TextStyle(fontSize: 12),
              ),
              value: _settings.confirmRiskyActions,
              onChanged: (val) async {
                await _settings.setConfirmRiskyActions(val);
                setState(() {});
              },
            ),
            const Divider(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.verified_user_outlined,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
              ),
              title: const Text(
                'Uygulama ve Gelen Kutusu İzinleri',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'SMS gelen kutusu, e-posta akışı, mikrofon ve ekran otomasyonu izinlerini kontrol et ve ver',
                style: TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PermissionsScreen()),
                );
              },
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sohbet Hafızası ve Bilgiler',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Cihazda saklanan ${memory.facts.length} hatırlanan bilgi',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.manage_search_rounded, size: 18),
                  label: const Text('Yönet', style: TextStyle(fontSize: 12)),
                  onPressed: () => _showMemoryFactsSheet(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                icon: const Icon(Icons.delete_forever_outlined, size: 18),
                label: const Text('Tüm Sohbet Hafızasını Sil'),
                onPressed: () => _confirmWipeMemory(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMemoryFactsSheet() {
    final addController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final memory = ConversationalMemoryService.instance;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom,
                  left: 16,
                  right: 16,
                  top: 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.psychology_outlined),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Hatırlanan Bilgiler ve Tercihler',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: addController,
                            decoration: const InputDecoration(
                              hintText: 'Yeni bilgi ekle (ör. "Tuttuğum takım Galatasaray")',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          icon: const Icon(Icons.add, size: 20),
                          onPressed: () async {
                            final text = addController.text.trim();
                            if (text.isNotEmpty) {
                              await memory.addFact(text);
                              addController.clear();
                              setModalState(() {});
                              setState(() {});
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.45,
                      ),
                      child: memory.facts.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text('Henüz kayıtlı bilgi yok.'),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: memory.facts.length,
                              itemBuilder: (context, i) {
                                final f = memory.facts[i];
                                return ListTile(
                                  dense: true,
                                  title: Text(f.fact, style: const TextStyle(fontSize: 13)),
                                  subtitle: Text(
                                    '${f.category} • ${f.createdAt.toString().split('.').first}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18),
                                    onPressed: () async {
                                      await memory.deleteFact(f.id);
                                      setModalState(() {});
                                      setState(() {});
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _confirmWipeMemory() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tüm hafıza silinsin mi?'),
        content: const Text(
          'Bu işlem tüm oturumlardaki konuşma geçmişini, öğrenilen tercihleri ve kayıtlı bilgileri kalıcı olarak siler. Geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              // Kalıcı silme: kimlik koruması açıksa önce telefon kilidi ya da PIN.
              final ok = await Stage7Service.instance
                  .confirmIdentity(ActionKind.permanentDelete, 'Tüm sohbet hafızasını sil');
              if (!ok) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Kimliğini doğrulayamadım, hafızayı silmedim.')),
                  );
                }
                return;
              }
              await ConversationalMemoryService.instance.wipeAll();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Tüm hafıza başarıyla silindi.')),
                );
                setState(() {});
              }
            },
            child: const Text('Tümünü Sil'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. Hermes Self-Evolving tri-partite context (SOUL.md, USER.md, AGENT.md)
  // ---------------------------------------------------------------------------
  Widget _hermesEvolutionCard(ThemeData theme) {
    final soulLines = _hermes.soulMd.trim().split('\n').length;
    final userLines = _hermes.userMd.trim().split('\n').length;
    final agentLines = _hermes.agentMd.trim().split('\n').length;

    final lastEvolved = _hermes.lastEvolvedAt != null
        ? 'Son gelişim: ${_hermes.lastEvolvedAt!.toLocal().toString().split('.').first}'
        : 'Varsayılan Hermes şablonları etkin';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF00E5FF).withValues(alpha: 0.25),
                        const Color(0xFF7C4DFF).withValues(alpha: 0.25),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.6),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_motion_rounded,
                    color: Color(0xFF00E5FF),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Hermes Kendini Geliştirme Motoru',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: const Color(0xFF00E5FF).withValues(alpha: 0.5),
                                width: 0.7,
                              ),
                            ),
                            child: const Text(
                              'ETKİN',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF00E5FF),
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Nous Research Hermes\'e dayanan üç parçalı bağlam dosyaları (SOUL, USER, AGENT).',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              lastEvolved,
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: theme.colorScheme.primary,
              ),
            ),
            const Divider(height: 20),

            // SOUL.md Card
            _hermesFileTile(
              theme: theme,
              fileName: 'SOUL.md',
              slotBadge: 'YUVA 1',
              badgeColor: const Color(0xFF00E5FF),
              icon: Icons.shield_outlined,
              description:
                  'Asistanın kişiliğini, ağırbaşlı duruşunu, hitap şeklini ("efendim"), davranış sınırlarını ve etik kurallarını belirler.',
              metrics: '$soulLines satır • ${_hermes.soulMd.length} karakter',
              content: _hermes.soulMd,
              onTap: () => _openMarkdownEditor(
                fileName: 'SOUL.md',
                title: 'Temel Kimlik ve Davranış Anayasası',
                slotBadge: 'YUVA 1',
                initialContent: _hermes.soulMd,
                onSave: (val) => _hermes.updateSoul(val),
                onReset: () => _hermes.resetSoul(),
              ),
            ),
            const SizedBox(height: 10),

            // USER.md Card
            _hermesFileTile(
              theme: theme,
              fileName: 'USER.md',
              slotBadge: 'YUVA 2',
              badgeColor: const Color(0xFFFFB300),
              icon: Icons.person_outline_rounded,
              description:
                  'Kullanıcı profili, konuşma tercihleri, günlük rutinler ve otomatik derlenen hafıza bilgileri.',
              metrics: '$userLines satır • ${_hermes.userMd.length} karakter',
              content: _hermes.userMd,
              onTap: () => _openMarkdownEditor(
                fileName: 'USER.md',
                title: 'Kullanıcı Profili ve Öğrenilen Tercihler',
                slotBadge: 'YUVA 2',
                initialContent: _hermes.userMd,
                onSave: (val) => _hermes.updateUser(val),
                onReset: () => _hermes.resetUser(),
              ),
            ),
            const SizedBox(height: 10),

            // AGENT.md Card
            _hermesFileTile(
              theme: theme,
              fileName: 'AGENT.md',
              slotBadge: 'YUVA 3',
              badgeColor: const Color(0xFF7C4DFF),
              icon: Icons.smart_toy_outlined,
              description:
                  'Çalışma protokolleri (Ders, Gece, İş, Sinema), donanım kontrolleri ve kendi geliştirdiği beceriler.',
              metrics: '$agentLines satır • ${_hermes.agentMd.length} karakter',
              content: _hermes.agentMd,
              onTap: () => _openMarkdownEditor(
                fileName: 'AGENT.md',
                title: 'Çalışma Protokolleri ve Kendini Geliştiren Beceriler',
                slotBadge: 'YUVA 3',
                initialContent: _hermes.agentMd,
                onSave: (val) => _hermes.updateAgent(val),
                onReset: () => _hermes.resetAgent(),
              ),
            ),
            const SizedBox(height: 16),

            // Evolutionary Action Buttons
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.auto_mode_rounded, size: 18),
                label: const Text('Şimdi Geliştir (Hafıza ve Becerileri Derle)'),
                onPressed: () async {
                  await _hermes.evolveContext();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Hermes Motoru SOUL.md, USER.md ve AGENT.md dosyalarını son verilerle güncelledi!'),
                        duration: Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    setState(() {});
                  }
                },
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.restore_page_outlined, size: 18),
                label: const Text('Tüm Bağlam Dosyalarını Varsayılana Sıfırla'),
                onPressed: () => _confirmResetHermesAll(),
              ),
            ),

            if (_hermes.evolutionLog.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Divider(height: 16),
              Text(
                'SON KENDİNİ GELİŞTİRME KAYITLARI',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              for (final entry in _hermes.evolutionLog.take(3))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.commit, size: 14, color: theme.colorScheme.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry,
                          style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hermesFileTile({
    required ThemeData theme,
    required String fileName,
    required String slotBadge,
    required Color badgeColor,
    required IconData icon,
    required String description,
    required String metrics,
    required String content,
    required VoidCallback onTap,
  }) {
    final snippet = content
        .split('\n')
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
        .take(2)
        .join(' ')
        .trim();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: badgeColor.withValues(alpha: 0.3),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: badgeColor),
                const SizedBox(width: 8),
                Text(
                  fileName,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: badgeColor.withValues(alpha: 0.4), width: 0.6),
                  ),
                  child: Text(
                    slotBadge,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  metrics,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 11.5,
              ),
            ),
            if (snippet.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  snippet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'Markdown\'ı Gör ve Düzenle',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 11,
                  color: theme.colorScheme.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openMarkdownEditor({
    required String fileName,
    required String title,
    required String slotBadge,
    required String initialContent,
    required Future<void> Function(String) onSave,
    required Future<void> Function() onReset,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _HermesMarkdownEditorSheet(
        fileName: fileName,
        title: title,
        slotBadge: slotBadge,
        initialContent: initialContent,
        onSave: onSave,
        onReset: onReset,
      ),
    );
  }

  void _confirmResetHermesAll() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tüm Hermes dosyaları sıfırlansın mı?'),
        content: const Text(
          'Bu işlem SOUL.md, USER.md ve AGENT.md dosyalarını varsayılan Nous Research şablonlarına geri döndürür.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _hermes.resetAll();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Tüm Hermes bağlam dosyaları varsayılana sıfırlandı.')),
                );
                setState(() {});
              }
            },
            child: const Text('Tümünü Sıfırla'),
          ),
        ],
      ),
    );
  }
}

class _HermesMarkdownEditorSheet extends StatefulWidget {
  final String fileName;
  final String title;
  final String slotBadge;
  final String initialContent;
  final Future<void> Function(String) onSave;
  final Future<void> Function() onReset;

  const _HermesMarkdownEditorSheet({
    required this.fileName,
    required this.title,
    required this.slotBadge,
    required this.initialContent,
    required this.onSave,
    required this.onReset,
  });

  @override
  State<_HermesMarkdownEditorSheet> createState() =>
      _HermesMarkdownEditorSheetState();
}

class _HermesMarkdownEditorSheetState
    extends State<_HermesMarkdownEditorSheet> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialContent);
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = _controller.text;
    final lines = text.split('\n').length;
    final chars = text.length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    widget.fileName,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      widget.slotBadge,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                widget.title,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.edit_note, size: 18), text: 'Markdown Düzenle'),
              Tab(icon: Icon(Icons.preview_outlined, size: 18), text: 'Önizleme'),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Text(
                    '$lines satır • $chars karakter',
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.restore, size: 14),
                    label: const Text('Dosyayı Sıfırla', style: TextStyle(fontSize: 11)),
                    onPressed: () async {
                      await widget.onReset();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('${widget.fileName} varsayılan şablona sıfırlandı')),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: TabBarView(
                children: [
                  // Tab 1: Edit
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: _controller,
                      maxLines: null,
                      expands: true,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        height: 1.4,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Markdown içeriğini yaz...',
                      ),
                    ),
                  ),
                  // Tab 2: Rendered Preview
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: MarkdownBody(
                      data: text,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                        code: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Kaydediliyor...' : '${widget.fileName} Değişikliklerini Kaydet'),
                    onPressed: _saving
                        ? null
                        : () async {
                            setState(() => _saving = true);
                            await widget.onSave(_controller.text);
                            if (context.mounted) {
                              Navigator.of(context).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${widget.fileName} değişiklikleri kaydedildi'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

