import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../settings/app_settings.dart';
import '../../sync/remote_store.dart' show DriveUsage;
import '../../sync/sync_controller.dart';
import '../../theme/choices.dart';
import '../../theme/karargah_colors.dart';
import '../../update/update_ui.dart';
import '../../update/updater.dart';
import '../common/drive_actions.dart';
import '../common/formatting.dart';
import 'about_text.dart';
import 'color_picker.dart';

/// Ayarlar ana sayfasını açar.
Future<void> showSettings(BuildContext context, AppSettings settings) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => SettingsPage(settings: settings)),
  );
}

/// Ayarlar sayfalarının ortak iskeleti: geniş ekranda ortada dar bir sütun.
class _SettingsScaffold extends StatelessWidget {
  const _SettingsScaffold({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// Ana liste: Görünüm, Dil, Google Drive, Güncellemeler.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.settings});

  final AppSettings settings;

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sync = SyncScope.maybeOf(context);
    final update = UpdateScope.maybeOf(context);
    final c = KarargahColors.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final paletteName = settings.palette == autoPalette
            ? l.themeAuto
            : (settings.chosenPalette?.label(l) ?? '');
        final font = fontChoices.firstWhere((f) => f.id == settings.font);
        final sizeName = [l.textSizeSmall, l.textSizeNormal, l.textSizeLarge, l.textSizeHuge][
            textScales.indexOf(settings.textScale).clamp(0, 3)];
        final lang = (settings.locale ?? Localizations.localeOf(context)).languageCode;
        final String driveText;
        if (sync == null || !sync.canSignIn) {
          driveText = l.driveNotConfigured;
        } else if (sync.isConnected) {
          driveText = sync.accountEmail ?? l.driveConnected;
        } else {
          driveText = l.driveNotConnected;
        }
        final tiles = <Widget>[
          _MenuTile(
            icon: Icons.palette_outlined,
            title: l.themeLabel,
            subtitle: '$paletteName · ${font.family == null ? l.fontSystem : font.name} · $sizeName',
            onTap: () => _open(context, AppearancePage(settings: settings)),
          ),
          _MenuTile(
            icon: Icons.translate,
            title: l.languageLabel,
            subtitle: lang == 'en' ? 'English' : 'Türkçe',
            onTap: () => _open(context, LanguagePage(settings: settings)),
          ),
          if (sync != null)
            _MenuTile(
              icon: Icons.cloud_outlined,
              title: l.driveSection,
              subtitle: driveText,
              onTap: () => _open(context, const DrivePage()),
            ),
          if (update != null)
            _MenuTile(
              icon: Icons.system_update_alt,
              title: l.updateSection,
              subtitle: update.currentVersion.isEmpty
                  ? l.updateDevBuild
                  : l.updateCurrent(update.currentVersion),
              onTap: () => _open(context, const UpdatesPage()),
            ),
          _MenuTile(
            icon: Icons.info_outline,
            title: l.aboutSection,
            subtitle: appVersion.isEmpty ? l.aboutSubtitle : '${l.aboutSubtitle} · $appVersion',
            onTap: () => _open(context, AboutPage(settings: settings)),
          ),
        ];
        return _SettingsScaffold(
          title: l.navSettings,
          children: [
            ...tiles,
            const SizedBox(height: 40),
            // Geliştirici imzası
            Center(
              child: Text(
                'Efe SÖKMEN',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.2,
                  color: c.textMuted.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.border),
      ),
      child: ListTile(
        leading: Icon(icon, color: c.accent),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Icon(Icons.chevron_right, color: c.textMuted),
        onTap: onTap,
      ),
    );
  }
}

// ───────────────────────────── Görünüm ─────────────────────────────

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => _SettingsScaffold(
        title: l.themeLabel,
        children: [
          _Heading(l.themeHeading),
          _ThemePicker(settings: settings),
          _Heading(l.fontLabel),
          _FontPicker(settings: settings),
          _Heading(l.textSizeLabel),
          _TextSizePicker(settings: settings),
        ],
      ),
    );
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final light = paletteChoices.where((p) => p.brightness == Brightness.light);
    final dark = paletteChoices.where((p) => p.brightness == Brightness.dark);
    Widget card(PaletteChoice p) => _ThemeCard(
          label: p.label(l),
          left: p.colors,
          selected: settings.palette == p.id,
          onTap: () => settings.setPalette(p.id),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _ThemeCard(
              label: l.themeAuto,
              tooltip: l.themeAutoHint,
              left: KarargahColors.day,
              right: KarargahColors.night,
              selected: settings.palette == autoPalette,
              onTap: () => settings.setPalette(autoPalette),
            ),
            _ThemeCard(
              label: l.paletteCustom,
              left: settings.custom.colors,
              selected: settings.palette == customPalette,
              badge: Icons.edit,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => CustomThemePage(settings: settings)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(l.themesLight, style: TextStyle(color: KarargahColors.of(context).textMuted, fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [for (final p in light) card(p)]),
        const SizedBox(height: 14),
        Text(l.themesDark, style: TextStyle(color: KarargahColors.of(context).textMuted, fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [for (final p in dark) card(p)]),
      ],
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.label,
    required this.left,
    this.right,
    this.tooltip,
    this.badge,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final KarargahColors left;
  final KarargahColors? right;
  final String? tooltip;
  final IconData? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final card = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 92,
        child: Column(
          children: [
            Container(
              height: 64,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? scheme.primary : scheme.outline,
                  width: selected ? 2.5 : 1,
                ),
              ),
              child: Stack(
                children: [
                  Row(
                    children: [
                      Expanded(child: ThemeSwatch(colors: left, wide: right == null)),
                      if (right != null) Expanded(child: ThemeSwatch(colors: right!, wide: false)),
                    ],
                  ),
                  if (badge != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Icon(badge, size: 14, color: left.textMuted),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w400),
            ),
          ],
        ),
      ),
    );
    return tooltip == null ? card : Tooltip(message: tooltip!, child: card);
  }
}

/// Bir temanın küçük önizlemesi: başlık, satır ve vurgu rengi.
class ThemeSwatch extends StatelessWidget {
  const ThemeSwatch({super.key, required this.colors, this.wide = true});

  final KarargahColors colors;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return ColoredBox(
      color: c.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 6,
              width: 34,
              decoration: BoxDecoration(color: c.text, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(height: 5),
            Container(
              height: 4,
              width: 48,
              decoration: BoxDecoration(color: c.textMuted, borderRadius: BorderRadius.circular(2)),
            ),
            const Spacer(),
            Container(
              height: 10,
              width: wide ? 26 : 14,
              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(5)),
            ),
          ],
        ),
      ),
    );
  }
}

class _FontPicker extends StatelessWidget {
  const _FontPicker({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final f in fontChoices)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: settings.font == f.id ? scheme.primaryContainer : scheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: settings.font == f.id ? scheme.primary : scheme.outline),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => settings.setFont(f.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.family == null ? l.fontSystem : f.name,
                              style: TextStyle(fontFamily: f.family, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              l.fontPreview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: f.family,
                                fontSize: 13,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (settings.font == f.id) Icon(Icons.check, color: scheme.primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TextSizePicker extends StatelessWidget {
  const _TextSizePicker({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final names = [l.textSizeSmall, l.textSizeNormal, l.textSizeLarge, l.textSizeHuge];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<double>(
          showSelectedIcon: false,
          segments: [
            for (final (i, scale) in textScales.indexed)
              ButtonSegment(
                value: scale,
                tooltip: names[i],
                label: Text(
                  'A',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontSize: 12.0 + i * 3, fontWeight: FontWeight.w600),
                ),
              ),
          ],
          selected: {settings.textScale},
          onSelectionChanged: (s) => settings.setTextScale(s.first),
        ),
        const SizedBox(height: 10),
        Text(l.fontPreview, style: TextStyle(color: c.text, fontSize: 15)),
      ],
    );
  }
}

// ───────────────────────────── Kendi temam ─────────────────────────────

class CustomThemePage extends StatefulWidget {
  const CustomThemePage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<CustomThemePage> createState() => _CustomThemePageState();
}

class _CustomThemePageState extends State<CustomThemePage> {
  late CustomColors _c = widget.settings.custom;

  Future<void> _pick(String which) async {
    final l = AppLocalizations.of(context);
    final current = switch (which) {
      'background' => _c.background,
      'text' => _c.text,
      _ => _c.accent,
    };
    final title = switch (which) {
      'background' => l.customBackground,
      'text' => l.customText,
      _ => l.customAccent,
    };
    final picked = await showColorPickerDialog(context, title: title, initial: current);
    if (picked == null) return;
    setState(() {
      _c = switch (which) {
        'background' => _c.copyWith(background: picked),
        'text' => _c.copyWith(text: picked),
        _ => _c.copyWith(accent: picked),
      };
    });
  }

  void _startFrom(KarargahColors p) => setState(
        () => _c = CustomColors(background: p.background, text: p.text, accent: p.accent),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final preview = _c.colors;
    final lowContrast = _contrast(_c.background, _c.text) < 4.5;
    return _SettingsScaffold(
      title: l.paletteCustom,
      children: [
        Text(l.customIntro, style: TextStyle(color: KarargahColors.of(context).textMuted)),
        const SizedBox(height: 16),
        _Preview(colors: preview),
        const SizedBox(height: 16),
        _ColorRow(label: l.customBackground, color: _c.background, onTap: () => _pick('background')),
        _ColorRow(label: l.customText, color: _c.text, onTap: () => _pick('text')),
        _ColorRow(label: l.customAccent, color: _c.accent, onTap: () => _pick('accent')),
        if (lowContrast)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l.customLowContrast, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12)),
          ),
        _Heading(l.customStartFrom),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in paletteChoices)
              ActionChip(
                avatar: CircleAvatar(backgroundColor: p.colors.accent, radius: 7),
                label: Text(p.label(l)),
                onPressed: () => _startFrom(p.colors),
              ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () {
            widget.settings.setCustom(_c);
            Navigator.of(context).pop();
          },
          icon: const Icon(Icons.check),
          label: Text(l.customApply),
        ),
      ],
    );
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: c.border),
        ),
      ),
      title: Text(label),
      subtitle: Text(hexOf(color)),
      trailing: Icon(Icons.chevron_right, color: c.textMuted),
      onTap: onTap,
    );
  }
}

/// Seçilen renklerle küçük bir uygulama önizlemesi.
class _Preview extends StatelessWidget {
  const _Preview({required this.colors});

  final KarargahColors colors;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final l = AppLocalizations.of(context);
    return Container(
      height: 150,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: KarargahColors.of(context).border),
      ),
      child: Row(
        children: [
          Container(
            width: 96,
            color: c.sidebar,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Karargâh', style: TextStyle(color: c.text, fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(color: c.selected, borderRadius: BorderRadius.circular(6)),
                  child: Text(l.navAllNotes, style: TextStyle(color: c.text, fontSize: 11)),
                ),
                const SizedBox(height: 6),
                Text(l.navTasks, style: TextStyle(color: c.textMuted, fontSize: 11)),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: c.background,
              padding: const EdgeInsets.all(10),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.fontPreview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.text, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('1. …\n2. …', style: TextStyle(color: c.textMuted, fontSize: 12)),
                    const Spacer(),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(8)),
                          child: Text(l.addNote, style: TextStyle(color: c.onAccent, fontSize: 11)),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(8)),
                          child: Text('#', style: TextStyle(color: c.onAccentSoft, fontSize: 11)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Dil ─────────────────────────────

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final current = (settings.locale ?? Localizations.localeOf(context)).languageCode;
        Widget option(String code, String name) => ListTile(
              title: Text(name),
              trailing: current == code
                  ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                  : null,
              onTap: () => settings.setLocale(Locale(code)),
            );
        return _SettingsScaffold(
          title: l.languageLabel,
          children: [option('tr', 'Türkçe'), option('en', 'English')],
        );
      },
    );
  }
}

// ───────────────────────────── Google Drive ─────────────────────────────

class DrivePage extends StatelessWidget {
  const DrivePage({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = SyncScope.maybeOf(context);
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final children = <Widget>[];
    if (sync == null || !sync.canSignIn) {
      children.add(Text(l.driveNotConfigured, style: TextStyle(color: c.textMuted)));
    } else if (sync.isConnected) {
      final last = sync.lastSyncedAt;
      final r = sync.lastReport;
      children.addAll([
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.account_circle_outlined, color: c.accent),
          title: Text(sync.accountEmail ?? l.driveConnected),
          subtitle: Text(l.driveFolderInfo),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            sync.phase == SyncPhase.error ? Icons.error_outline : Icons.sync,
            color: sync.phase == SyncPhase.error ? const Color(0xFFB3261E) : c.accent,
          ),
          title: Text(switch (sync.phase) {
            SyncPhase.syncing => l.driveSyncing,
            SyncPhase.error => l.driveSyncError,
            _ => last == null ? l.driveConnected : l.driveLastSync(formatWhen(context, last)),
          }),
          subtitle: sync.phase == SyncPhase.error
              ? Text(sync.needsReconnect ? l.driveReconnectNeeded : l.driveErrorDetail(sync.errorSummary ?? ''))
              : r == null
                  ? null
                  : Text(l.driveLastReport(r.uploaded, r.downloaded)),
        ),
        const SizedBox(height: 8),
        _DriveUsageBox(sync: sync),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (sync.needsReconnect)
              FilledButton.icon(
                onPressed: sync.signingIn ? null : () => connectGoogle(context, sync),
                icon: const Icon(Icons.login),
                label: Text(l.driveReconnect),
              ),
            FilledButton.tonalIcon(
              onPressed: sync.phase == SyncPhase.syncing ? null : sync.syncNow,
              icon: const Icon(Icons.sync),
              label: Text(l.driveSyncNow),
            ),
          ],
        ),
        _Heading(l.driveAccountHeading),
        Text(l.driveDisconnectInfo, style: TextStyle(color: c.textMuted, fontSize: 13)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: sync.signOut,
            icon: const Icon(Icons.logout),
            label: Text(l.driveDisconnect),
          ),
        ),
      ]);
    } else {
      children.addAll([
        Text(l.driveIntro, style: TextStyle(color: c.textMuted)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: sync.signingIn ? null : () => connectGoogle(context, sync),
            icon: const Icon(Icons.cloud_outlined),
            label: Text(l.driveConnect),
          ),
        ),
      ]);
    }
    return _SettingsScaffold(title: l.driveSection, children: children);
  }
}

/// Karargâh'ın Drive'da kapladığı alan.
class _DriveUsageBox extends StatefulWidget {
  const _DriveUsageBox({required this.sync});

  final SyncController sync;

  @override
  State<_DriveUsageBox> createState() => _DriveUsageBoxState();
}

class _DriveUsageBoxState extends State<_DriveUsageBox> {
  late Future<DriveUsage?> _future = widget.sync.usage();
  bool _cleaning = false;

  Future<void> _clean() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.driveCleanTitle),
        content: Text(l.driveCleanBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.driveCleanConfirm)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cleaning = true);
    final n = await widget.sync.cleanUnusedAttachments();
    if (!mounted) return;
    setState(() {
      _cleaning = false;
      _future = widget.sync.usage();
    });
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(n == null ? l.driveCleanFailed : n == 0 ? l.driveCleanNone : l.driveCleanDone(n)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color.lerp(c.surface, c.accent, 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: FutureBuilder<DriveUsage?>(
        future: _future,
        builder: (context, snap) {
          final u = snap.data;
          final header = Row(
            children: [
              Icon(Icons.pie_chart_outline, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(child: Text(l.driveUsageTitle, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              IconButton(
                tooltip: l.driveUsageRefresh,
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                icon: const Icon(Icons.refresh),
                onPressed: snap.connectionState == ConnectionState.waiting
                    ? null
                    : () => setState(() => _future = widget.sync.usage()),
              ),
            ],
          );
          if (snap.connectionState == ConnectionState.waiting) {
            return Column(children: [header, const LinearProgressIndicator(minHeight: 2)]);
          }
          if (u == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [header, Text(l.driveUsageError, style: TextStyle(color: c.textMuted))],
            );
          }
          Widget row(String label, String value) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(label, style: TextStyle(color: c.textMuted))),
                    Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              );
          final used = u.driveUsed, limit = u.driveLimit;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header,
              Text(formatBytes(u.totalBytes), style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              row(l.driveUsageNotes(u.noteFiles), formatBytes(u.notesBytes)),
              row(l.driveUsageAttachments(u.attachmentFiles), formatBytes(u.attachmentsBytes)),
              row(l.driveUsageReadable, formatBytes(u.readableBytes)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _cleaning ? null : _clean,
                  icon: _cleaning
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.cleaning_services_outlined, size: 18),
                  label: Text(l.driveCleanButton),
                ),
              ),
              if (used != null) ...[
                const SizedBox(height: 10),
                if (limit != null && limit > 0) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (used / limit).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: c.border,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  limit != null && limit > 0
                      ? l.driveUsageAccount(formatBytes(used), formatBytes(limit))
                      : l.driveUsageAccountNoLimit(formatBytes(used)),
                  style: TextStyle(color: c.textMuted, fontSize: 12),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// 1536 → "1,5 KB"
String formatBytes(int b) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = b.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  final s = i == 0 || v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  return '${s.replaceAll('.', ',')} ${units[i]}';
}

// ───────────────────────────── Hakkında ─────────────────────────────

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final text = Theme.of(context).textTheme;
    final a = AboutText.of(Localizations.localeOf(context).languageCode);
    return _SettingsScaffold(
      title: l.aboutSection,
      children: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(18)),
            child: const Icon(Icons.shield_outlined, size: 40, color: Colors.white),
          ),
        ),
        const SizedBox(height: 10),
        Center(child: Text('Karargâh', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700))),
        Center(
          child: Text(
            appVersion.isEmpty ? l.updateDevBuild : l.updateCurrent(appVersion),
            style: TextStyle(color: c.textMuted),
          ),
        ),
        const SizedBox(height: 20),
        Text(a.welcome, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(a.intro, style: text.bodyMedium?.copyWith(height: 1.5)),
        _Heading(a.guideTitle),
        for (final (title, body) in a.guide)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$title: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: body),
              ]),
              style: text.bodyMedium?.copyWith(height: 1.45),
            ),
          ),
        const SizedBox(height: 30),
        Center(
          child: Text(
            'Efe SÖKMEN',
            style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: c.textMuted.withValues(alpha: 0.7)),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────── Güncellemeler ─────────────────────────────

class UpdatesPage extends StatelessWidget {
  const UpdatesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _SettingsScaffold(title: l.updateSection, children: const [UpdateSection()]);
  }
}
