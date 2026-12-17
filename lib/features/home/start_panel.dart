import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../settings/app_settings.dart';
import '../../theme/karargah_colors.dart';
import '../attachments/recording.dart';
import '../common/dialogs.dart';
import '../common/formatting.dart';
import 'home_controller.dart';

/// Bilgisayarda not seçili değilken sağ tarafta görünen başlangıç ekranı:
/// bugünün görevleri, son düzenlenen notlar, hızlı işlemler, kitaplıklar ve
/// sabitlenmiş notlar.
class StartPanel extends StatelessWidget {
  const StartPanel({
    super.key,
    required this.store,
    required this.home,
    required this.settings,
    required this.onCreated,
  });

  final KarargahStore store;
  final HomeController home;
  final AppSettings settings;
  final ValueChanged<CreateResult> onCreated;

  String _greeting(AppLocalizations l) {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 12) return l.startMorning;
    if (h >= 12 && h < 18) return l.startDay;
    if (h >= 18 && h < 23) return l.startEvening;
    return l.startNight;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final text = Theme.of(context).textTheme;
    final today = store.today;
    final tasks = [
      for (final r in store.allTasks(includeDone: false))
        if (r.task.due != null && !r.task.due!.isAfter(today)) r,
    ]..sort((a, b) => a.task.due!.compareTo(b.task.due!));
    final recent = [...store.activeNotes]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final pinned = store.activeNotes.where((n) => n.pinned).toList();
    final libraries = store.projects.where((f) => !store.isHiddenByLock(f.id)).toList();
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = MaterialLocalizations.of(context).formatFullDate(DateTime.now());

    void open(Note n) => home.selectNote(n.id);

    final boxes = <Widget>[
      _Box(
        icon: Icons.check_box_outlined,
        title: l.startToday,
        child: tasks.isEmpty
            ? _Muted(l.startNoTasks)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in tasks.take(6))
                    _Row(
                      leading: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => store.toggleTask(r.note.id, r.task.id),
                        child: Icon(Icons.check_box_outline_blank,
                            size: 18, color: r.task.due!.isBefore(today) ? const Color(0xFFB3261E) : c.accent),
                      ),
                      label: r.task.text,
                      color: r.task.due!.isBefore(today) ? const Color(0xFFB3261E) : null,
                      onTap: () => open(r.note),
                    ),
                  if (tasks.length > 6) _Muted(l.startMore(tasks.length - 6)),
                ],
              ),
      ),
      _Box(
        icon: Icons.history,
        title: l.startRecent,
        child: recent.isEmpty
            ? _Muted(l.startNoNotes)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final n in recent.take(5))
                    _Row(
                      label: noteTitle(context, n),
                      trailing: formatWhenShort(context, n.updatedAt),
                      onTap: () => open(n),
                    ),
                ],
              ),
      ),
      _Box(
        icon: Icons.bolt,
        title: l.startQuick,
        child: Builder(builder: (context) {
          final acts = <Widget>[
            _Action(Icons.note_add_outlined, l.startNewNote, () {
              final n = store.createNote(parentId: store.defaultNoteParent);
              home.selectNote(n.id);
            }),
            _Action(Icons.mic_none, l.attachAudio, () {
              final n = store.createNote(parentId: store.defaultNoteParent, title: l.attachAudio);
              home.selectNote(n.id);
              RecordingController.instance.start(store, n.id);
            }),
            _Action(Icons.dashboard_customize_outlined, l.startFromTemplate, () async {
              final r = await showCreateDialog(context, store);
              if (r != null) onCreated(r);
            }),
            _Action(Icons.search, l.startSearch, () {
              if (settings.listCollapsed) settings.setListCollapsed(false);
              WidgetsBinding.instance.addPostFrameCallback((_) => home.searchFocus.requestFocus());
            }),
];
          Widget pair(int i) => Row(children: [
                Expanded(child: SizedBox(height: 40, child: acts[i])),
                const SizedBox(width: 8),
                Expanded(child: SizedBox(height: 40, child: acts[i + 1])),
              ]);
          return Column(children: [pair(0), const SizedBox(height: 8), pair(2)]);
        }),
      ),
      _Box(
        icon: Icons.collections_bookmark_outlined,
        title: l.startLibraries,
        child: libraries.isEmpty
            ? _Muted(l.startNoNotes)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final f in libraries.take(7))
                    _Row(
                      leading: FolderGlyph(folder: f, size: 14),
                      label: f.name,
                      trailing: '${store.noteCountIn(f.id)}',
                      onTap: () => home.openFolder(f.id),
                    ),
                ],
              ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, cons) {
        final twoCols = cons.maxWidth >= 620;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_greeting(l), style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: c.text)),
                  const SizedBox(height: 4),
                  Text(
                    l.startSummary(date, store.activeNotes.length, tasks.length),
                    style: text.bodyMedium?.copyWith(color: c.textMuted),
                    key: ValueKey(locale),
                  ),
                  const SizedBox(height: 20),
                  if (twoCols)
                    for (var i = 0; i < boxes.length; i += 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: boxes[i]),
                              const SizedBox(width: 14),
                              Expanded(child: i + 1 < boxes.length ? boxes[i + 1] : const SizedBox()),
                            ],
                          ),
                        ),
                      )
                  else
                    for (final b in boxes) Padding(padding: const EdgeInsets.only(bottom: 14), child: b),
                  if (pinned.isNotEmpty)
                    _Box(
                      icon: Icons.push_pin_outlined,
                      title: l.startPinned,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final n in pinned.take(6))
                            _Row(
                              label: noteTitle(context, n),
                              subtitle: n.body.trim().replaceAll(RegExp(r'\s+'), ' '),
                              onTap: () => open(n),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.icon, required this.title, required this.child});

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.accent, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.onTap, this.leading, this.trailing, this.subtitle, this.color});

  final String label;
  final VoidCallback onTap;
  final Widget? leading;
  final String? trailing;
  final String? subtitle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color ?? c.text)),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(subtitle!,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.textMuted, fontSize: 12)),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: Text(trailing!, maxLines: 1, style: TextStyle(color: c.textMuted, fontSize: 12)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return Material(
      color: c.accentSoft,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: c.onAccentSoft),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.onAccentSoft, fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: KarargahColors.of(context).textMuted, fontSize: 13));
}
