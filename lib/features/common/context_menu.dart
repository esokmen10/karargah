import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../platform/lock.dart';
import '../../settings/app_settings.dart';
import 'dialogs.dart';
import 'history_sheet.dart';

/// Sağ tıklayınca (bilgisayar) ya da uzun basınca (telefon) menü açar.
class ContextMenuArea extends StatelessWidget {
  const ContextMenuArea({super.key, required this.onMenu, required this.child});

  final void Function(Offset globalPosition) onMenu;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onSecondaryTapUp: (d) => onMenu(d.globalPosition),
      onLongPressStart: (d) => onMenu(d.globalPosition),
      child: child,
    );
  }
}

RelativeRect _at(BuildContext context, Offset p) {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  return RelativeRect.fromRect(p & const Size(1, 1), Offset.zero & overlay.size);
}

/// "Çöp kutusuna taşındı · Geri al" bildirimi. Birkaç saniye sonra kendiliğinden kapanır.
void showUndoSnackBar(ScaffoldMessengerState messenger, String text, String undo, VoidCallback onUndo) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 4),
      persist: false,
      action: SnackBarAction(label: undo, onPressed: onUndo),
    ));
}

/// Proje/kitaplık/klasör menüsünün seçenekleri.
List<PopupMenuEntry<String>> folderMenuItems(AppLocalizations l, Folder folder) {
  // Hızlı Notlar silinemez ve adı değiştirilemez.
  final locked = folder.id == KarargahStore.quickNotesId;
  return [
      PopupMenuItem(value: 'folder', child: Text(l.addFolder)),
      PopupMenuItem(value: 'note', child: Text(l.addNote)),
      const PopupMenuDivider(),
      if (!locked) PopupMenuItem(value: 'rename', child: Text(l.rename)),
      if (folder.kind == NodeKind.project) PopupMenuItem(value: 'color', child: Text(l.changeColor)),
      if (!locked) PopupMenuItem(value: 'lock', child: Text(folder.locked ? l.removeLock : l.lockFolder)),
      if (!locked) PopupMenuItem(value: 'trash', child: Text(l.moveToTrash)),
    ];
}

Future<void> runFolderAction(
  BuildContext context,
  KarargahStore store,
  Folder folder,
  String action, {
  ValueChanged<CreateResult>? onCreated,
  VoidCallback? onTrashed,
}) async {
  final l = AppLocalizations.of(context);
  switch (action) {
    case 'folder':
    case 'note':
      final r = await showCreateDialog(
        context,
        store,
        kind: action == 'note' ? null : NodeKind.folder,
        parentId: folder.id,
      );
      if (r != null) onCreated?.call(r);
    case 'rename':
      final name = await showTextPrompt(context, title: l.rename, initial: folder.name);
      if (name != null) store.renameFolder(folder.id, name);
    case 'color':
      final i = await showColorPrompt(context, folder.colorIndex);
      if (i != null) store.setProjectColor(folder.id, i);
    case 'lock':
      // Kilitlemeden önce de doğrula: böylece cihaz kilidi yoksa şifre baştan belirlenir.
      final settings = SettingsScope.of(context);
      if (await unlockLocked(context, store, settings)) {
        store.setFolderLocked(folder.id, !folder.locked);
      }
    case 'trash':
      final messenger = ScaffoldMessenger.of(context);
      store.trashFolder(folder.id);
      onTrashed?.call();
      showUndoSnackBar(messenger, l.movedToTrash, l.undo, () => store.restoreFolder(folder.id));
  }
}

Future<void> showFolderContextMenu(
  BuildContext context,
  Offset position,
  KarargahStore store,
  Folder folder, {
  ValueChanged<CreateResult>? onCreated,
  VoidCallback? onTrashed,
}) async {
  final l = AppLocalizations.of(context);
  final v = await showMenu<String>(
    context: context,
    position: _at(context, position),
    items: folderMenuItems(l, folder),
  );
  if (v == null || !context.mounted) return;
  await runFolderAction(context, store, folder, v, onCreated: onCreated, onTrashed: onTrashed);
}

/// Not satırına sağ tık menüsü: aç, sabitle, taşı, geçmiş, sil.
Future<void> showNoteContextMenu(
  BuildContext context,
  Offset position,
  KarargahStore store,
  Note note, {
  VoidCallback? onOpen,
  VoidCallback? onDeleted,
  ValueChanged<String>? onDuplicated,
  VoidCallback? onOpenSide,
}) async {
  final l = AppLocalizations.of(context);
  final v = await showMenu<String>(
    context: context,
    position: _at(context, position),
    items: [
      if (onOpen != null) PopupMenuItem(value: 'open', child: Text(l.open)),
      if (onOpenSide != null) PopupMenuItem(value: 'side', child: Text(l.openSide)),
      PopupMenuItem(value: 'pin', child: Text(note.pinned ? l.unpin : l.pin)),
      PopupMenuItem(value: 'move', child: Text(l.moveNote)),
      PopupMenuItem(value: 'duplicate', child: Text(l.duplicateNote)),
      PopupMenuItem(value: 'merge', child: Text(l.mergeNote)),
      PopupMenuItem(value: 'archive', child: Text(note.archived ? l.unarchive : l.archive)),
      PopupMenuItem(value: 'history', child: Text(l.history)),
      const PopupMenuDivider(),
      PopupMenuItem(value: 'trash', child: Text(l.moveToTrash)),
    ],
  );
  if (v == null || !context.mounted) return;
  switch (v) {
    case 'open':
      onOpen?.call();
    case 'side':
      onOpenSide?.call();
    case 'merge':
      await mergeNoteInteractive(context, store, note, onDeleted: onDeleted);
    case 'archive':
      archiveWithUndo(context, store, note, onArchived: onDeleted);
    case 'pin':
      store.togglePin(note.id);
    case 'move':
      final target = await showMovePicker(context, store, note.parentId);
      if (target != null) store.moveNote(note.id, target.isEmpty ? null : target);
    case 'history':
      await showHistory(context, store, note.id);
    case 'duplicate':
      final copy = store.duplicateNote(note.id);
      if (copy != null && onDuplicated != null) onDuplicated(copy.id);
    case 'trash':
      final messenger = ScaffoldMessenger.of(context);
      store.trashNote(note.id);
      onDeleted?.call();
      showUndoSnackBar(messenger, l.movedToTrash, l.undo, () => store.restoreNote(note.id));
  }
}


/// Notu arşive alır (ya da arşivden çıkarır); "Geri al" ile geri döner.
void archiveWithUndo(BuildContext context, KarargahStore store, Note note, {VoidCallback? onArchived}) {
  final l = AppLocalizations.of(context);
  final to = !note.archived;
  store.setArchived(note.id, to);
  if (to) onArchived?.call();
  showUndoSnackBar(
    ScaffoldMessenger.of(context),
    to ? l.archived : l.unarchived,
    l.undo,
    () => store.setArchived(note.id, !to),
  );
}

/// "Başka notla birleştir": hedef notu seçtirir; bu notu onun sonuna ekler.
Future<void> mergeNoteInteractive(
  BuildContext context,
  KarargahStore store,
  Note note, {
  VoidCallback? onDeleted,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final target = await showNotePicker(context, store, exclude: note.id, title: l.mergeInto);
  if (target == null) return;
  store.mergeNotes(note.id, target);
  onDeleted?.call();
  messenger.showSnackBar(SnackBar(content: Text(l.merged)));
}
