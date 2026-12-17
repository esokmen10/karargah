import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/karargah_colors.dart';
import '../../settings/app_settings.dart';
import '../../platform/lock.dart';
import 'context_menu.dart';
import 'dialogs.dart';
import 'formatting.dart';

/// Not listesindeki tek satır.
class NoteTile extends StatelessWidget {
  const NoteTile({
    super.key,
    required this.store,
    required this.note,
    required this.onTap,
    this.selected = false,
    this.showPath = false,
    this.onDeleted,
    this.onOpenSide,
  });

  final KarargahStore store;
  final Note note;
  final VoidCallback onTap;
  final bool selected;
  final bool showPath;
  final VoidCallback? onDeleted;

  /// Bilgisayarda "Yan yana aç".
  final VoidCallback? onOpenSide;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final snippet = note.body.trim().replaceAll(RegExp(r'\s+'), ' ');
    // Sıkı görünüm: tarih başlığın yanında, önizleme tek satır; alt satırda yalnız
    // görev sayısı ve (Tüm notlar / aramada) konum.
    final meta = <String>[
      if (note.tasks.isNotEmpty) '${l.navTasks} ${note.doneCount}/${note.tasks.length}',
      if (showPath) store.pathLabel(note.parentId).isEmpty
          ? l.noLocation
          : store.pathLabel(note.parentId),
    ];
    return ContextMenuArea(
      onMenu: (p) => showNoteContextMenu(
        context,
        p,
        store,
        note,
        onOpen: onTap,
        onDeleted: onDeleted,
        onOpenSide: onOpenSide,
      ),
      child: Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? c.surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? c.accent : c.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          // Cmd+tık (Mac) / Ctrl+tık (Windows): notu yan yana aç.
          onTap: () {
            final k = HardwareKeyboard.instance;
            if (onOpenSide != null && (k.isMetaPressed || k.isControlPressed)) {
              onOpenSide!();
            } else {
              onTap();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (note.pinned) ...[
                      Icon(Icons.push_pin, size: 14, color: c.accent, semanticLabel: l.pin),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        noteTitle(context, note),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: c.text),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatWhenShort(context, note.updatedAt),
                      style: text.labelSmall?.copyWith(color: c.textMuted),
                    ),
                  ],
                ),
                if (snippet.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    snippet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: c.textMuted, height: 1.35),
                  ),
                ],
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    meta.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(color: c.textMuted.withValues(alpha: 0.8), fontSize: 10.5),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Bölüm başlığı (ör. "NOTLAR").
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: c.textMuted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Boş durum mesajı.
class EmptyMessage extends StatelessWidget {
  const EmptyMessage(this.text, {super.key, this.icon = Icons.inbox_outlined});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          Icon(icon, size: 32, color: c.textMuted),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Tüm projelerdeki görevler.
/// Görevin son tarihini gösteren / seçtiren küçük düğme.
class DueChip extends StatelessWidget {
  const DueChip({super.key, required this.store, required this.note, required this.task});

  final KarargahStore store;
  final Note note;
  final TaskItem task;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final due = task.due;
    final today = store.today;
    Future<void> pick() async {
      final d = await showDatePicker(
        context: context,
        initialDate: due ?? today,
        firstDate: DateTime(today.year - 2),
        lastDate: DateTime(today.year + 5),
        helpText: l.dueDate,
      );
      if (d != null) store.setTaskDue(note.id, task.id, d);
    }

    if (due == null) {
      return IconButton(
        tooltip: l.dueDate,
        icon: Icon(Icons.event_outlined, size: 18, color: c.textMuted),
        onPressed: pick,
      );
    }
    final overdue = !task.done && due.isBefore(today);
    final color = overdue ? const Color(0xFFB3261E) : (due == today ? c.accent : c.textMuted);
    return InputChip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(Icons.event, size: 16, color: color),
      label: Text(dueLabel(context, due, today), style: TextStyle(color: color, fontSize: 12)),
      onPressed: pick,
      onDeleted: () => store.setTaskDue(note.id, task.id, null),
      deleteIconColor: c.textMuted,
      side: BorderSide(color: overdue ? color : c.border),
    );
  }
}

/// "Bugün", "Yarın", "Dün", "Cuma", "12 Ara" gibi kısa tarih.
String dueLabel(BuildContext context, DateTime due, DateTime today) {
  final l = AppLocalizations.of(context);
  final diff = due.difference(today).inDays;
  if (diff == 0) return l.dueToday;
  if (diff == 1) return l.dueTomorrow;
  if (diff == -1) return l.dueYesterday;
  final locale = Localizations.localeOf(context).toString();
  if (diff > 1 && diff < 7) return DateFormat.EEEE(locale).format(due);
  return DateFormat(due.year == today.year ? 'd MMM' : 'd MMM y', locale).format(due);
}

/// Tüm notlardaki görevler, son tarihe göre gruplanmış.
class TasksList extends StatelessWidget {
  const TasksList({super.key, required this.store, required this.onOpenNote, this.padding});

  final KarargahStore store;
  final ValueChanged<String> onOpenNote;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final tasks = store.allTasks();
    if (tasks.isEmpty) {
      return ListView(
        padding: padding,
        children: [EmptyMessage(l.noTasks, icon: Icons.check_box_outlined)],
      );
    }
    final today = store.today;
    final weekEnd = today.add(Duration(days: 7 - today.weekday + 1)); // gelecek pazartesi
    final groups = <String, List<TaskRef>>{
      l.tasksOverdue: [],
      l.dueToday: [],
      l.tasksThisWeek: [],
      l.tasksLater: [],
      l.tasksNoDate: [],
      l.tasksDone: [],
    };
    for (final r in tasks) {
      final d = r.task.due;
      final String key;
      if (r.task.done) {
        key = l.tasksDone;
      } else if (d == null) {
        key = l.tasksNoDate;
      } else if (d.isBefore(today)) {
        key = l.tasksOverdue;
      } else if (d == today) {
        key = l.dueToday;
      } else if (d.isBefore(weekEnd)) {
        key = l.tasksThisWeek;
      } else {
        key = l.tasksLater;
      }
      groups[key]!.add(r);
    }
    final children = <Widget>[];
    for (final e in groups.entries) {
      if (e.value.isEmpty) continue;
      final overdue = e.key == l.tasksOverdue;
      children.add(Padding(
        padding: EdgeInsets.only(top: children.isEmpty ? 0 : 14, bottom: 6, left: 4),
        child: Text(
          '${e.key.toUpperCase()} · ${e.value.length}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: overdue ? const Color(0xFFB3261E) : c.textMuted,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
        ),
      ));
      for (final r in e.value) {
        final path = store.pathLabel(r.note.parentId);
        children.add(Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: c.border),
          ),
          child: ListTile(
            leading: Checkbox(
              value: r.task.done,
              onChanged: (_) => store.toggleTask(r.note.id, r.task.id),
            ),
            title: Text(
              r.task.text,
              style: TextStyle(
                color: r.task.done ? c.textMuted : c.text,
                decoration: r.task.done ? TextDecoration.lineThrough : null,
              ),
            ),
            subtitle: Text(
              path.isEmpty ? noteTitle(context, r.note) : '${noteTitle(context, r.note)} · $path',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textMuted),
            ),
            trailing: DueChip(store: store, note: r.note, task: r.task),
            onTap: () => onOpenNote(r.note.id),
          ),
        ));
      }
    }
    return ListView(padding: padding, children: children);
  }
}

/// Çöp kutusu listesi.
class TrashList extends StatelessWidget {
  const TrashList({super.key, required this.store, this.padding});

  final KarargahStore store;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final entries = store.trash;
    return ListView(
      padding: padding,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(l.trashInfo, style: TextStyle(color: c.onAccentSoft)),
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          EmptyMessage(l.trashEmpty, icon: Icons.delete_outline)
        else ...[
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                if (await showConfirm(context, l.emptyTrashConfirm, action: l.emptyTrash)) {
                  store.emptyTrash();
                }
              },
              icon: const Icon(Icons.delete_forever_outlined),
              label: Text(l.emptyTrash),
            ),
          ),
          for (final e in entries)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: c.border),
              ),
              child: ListTile(
                leading: e.folder != null
                    ? FolderGlyph(folder: e.folder!, size: 22)
                    : Icon(Icons.description_outlined, color: c.textMuted),
                title: Text(
                  e.folder?.name ?? noteTitle(context, e.note!),
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${e.folder != null ? kindLabel(context, e.folder!.kind) : l.kindNote} · ${l.daysLeft(store.daysLeft(e.deletedAt))}',
                  style: TextStyle(color: c.textMuted),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l.restore,
                      icon: const Icon(Icons.restore),
                      onPressed: () => e.folder != null
                          ? store.restoreFolder(e.folder!.id)
                          : store.restoreNote(e.note!.id),
                    ),
                    IconButton(
                      tooltip: l.deleteForever,
                      icon: const Icon(Icons.delete_forever_outlined),
                      onPressed: () async {
                        if (await showConfirm(context, l.deleteForeverConfirm)) {
                          e.folder != null
                              ? store.deleteFolderForever(e.folder!.id)
                              : store.deleteNoteForever(e.note!.id);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Bir klasöre ait işlemler menüsü (ekle, yeniden adlandır, renk, sil).
class FolderMenuButton extends StatelessWidget {
  const FolderMenuButton({
    super.key,
    required this.store,
    required this.folder,
    this.onCreated,
    this.onTrashed,
    this.icon,
  });

  final KarargahStore store;
  final Folder folder;
  final ValueChanged<CreateResult>? onCreated;
  final VoidCallback? onTrashed;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      tooltip: l.moreActions,
      icon: icon ?? const Icon(Icons.more_horiz, size: 18),
      onSelected: (v) =>
          runFolderAction(context, store, folder, v, onCreated: onCreated, onTrashed: onTrashed),
      itemBuilder: (_) => folderMenuItems(l, folder),
    );
  }
}


/// Not listesinin sıralama menüsü (tarihe, oluşturmaya, ada göre).
class SortButton extends StatelessWidget {
  const SortButton({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final items = {
      'updated': l.sortUpdated,
      'created': l.sortCreated,
      'title': l.sortTitle,
      'manual': l.sortManual,
    };
    return PopupMenuButton<String>(
      tooltip: l.sortLabel,
      icon: Icon(Icons.sort, size: 20, color: c.textMuted),
      initialValue: settings.sort,
      onSelected: settings.setSort,
      itemBuilder: (_) => [
        for (final e in items.entries)
          CheckedPopupMenuItem(value: e.key, checked: settings.sort == e.key, child: Text(e.value)),
      ],
    );
  }
}


/// Elle sıralama: soldaki tutamaçtan sürükleyerek notların yerini değiştir.
class ReorderableNotes extends StatelessWidget {
  const ReorderableNotes({
    super.key,
    required this.store,
    required this.notes,
    required this.onOpen,
    this.selectedId,
    this.onOpenSide,
  });

  final KarargahStore store;
  final List<Note> notes;
  final ValueChanged<String> onOpen;
  final String? selectedId;
  final ValueChanged<String>? onOpenSide;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: notes.length,
      onReorderItem: (a, b) => store.reorder(notes, a, b),
      proxyDecorator: (child, _, _) => Material(elevation: 4, borderRadius: BorderRadius.circular(14), child: child),
      itemBuilder: (context, i) {
        final n = notes[i];
        return Row(
          key: ValueKey('sira-${n.id}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReorderableDragStartListener(
              index: i,
              child: Tooltip(
                message: l.dragToReorder,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 18, 4, 0),
                  child: Icon(Icons.drag_indicator, size: 20, color: c.textMuted),
                ),
              ),
            ),
            Expanded(
              child: NoteTile(
                store: store,
                note: n,
                selected: selectedId == n.id,
                onTap: () => onOpen(n.id),
                onOpenSide: onOpenSide == null ? null : () => onOpenSide!(n.id),
              ),
            ),
          ],
        );
      },
    );
  }
}


/// Kilitli klasörün yerinde gösterilen "Kilidi aç" ekranı.
class LockedMessage extends StatelessWidget {
  const LockedMessage({super.key, required this.store});

  final KarargahStore store;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_outline, size: 48, color: c.textMuted),
          const SizedBox(height: 12),
          Text(l.lockedFolder, style: TextStyle(color: c.textMuted)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => unlockLocked(context, store, SettingsScope.of(context)),
            icon: const Icon(Icons.lock_open),
            label: Text(l.unlock),
          ),
        ],
      ),
    );
  }
}
