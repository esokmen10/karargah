import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../settings/app_settings.dart';
import '../../theme/karargah_colors.dart';
import '../common/context_menu.dart';
import '../common/dialogs.dart';
import '../common/formatting.dart';
import '../common/lists.dart';
import '../common/note_editor.dart';
import '../settings/settings_page.dart';
import '../../platform/lock.dart';
import 'welcome.dart';

/// Telefon düzeni: alt menü (Notlar, Görevler, Projeler).
class MobileLayout extends StatefulWidget {
  const MobileLayout({super.key, required this.store, required this.settings});

  final KarargahStore store;
  final AppSettings settings;

  @override
  State<MobileLayout> createState() => _MobileLayoutState();
}

class _MobileLayoutState extends State<MobileLayout> {
  // Alt menü sırası: Kitaplıklar · Notlar · Görevler
  static const _tabLibraries = 0;
  static const _tabNotes = 1;
  static const _tabTasks = 2;
  int _tab = _tabLibraries;
  String _query = '';

  KarargahStore get store => widget.store;

  void _openNote(String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NoteEditorPage(store: store, noteId: id),
    ));
  }

  void _openFolder(String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => FolderPage(store: store, folderId: id),
    ));
  }

  void _openInbox() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => InboxPage(store: store),
    ));
  }

  void _openArchive() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ArchivePage(store: store),
    ));
  }

  void _openTrash() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TrashPage(store: store),
    ));
  }

  Future<void> _create() async {
    final r = await showCreateDialog(
      context,
      store,
      kind: _tab == _tabLibraries ? NodeKind.project : null,
    );
    if (r == null || !mounted) return;
    if (r.note != null) _openNote(r.note!.id);
    if (r.folder != null) _openFolder(r.folder!.id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final empty = store.projects.isEmpty && store.activeNotes.isEmpty;
        Widget body;
        if (empty && _tab != _tabTasks) {
          body = Welcome(onCreate: () async {
            final r = await showCreateDialog(context, store, kind: NodeKind.project);
            if (r?.folder != null && mounted) _openFolder(r!.folder!.id);
          });
        } else {
          switch (_tab) {
            case _tabTasks:
              body = TasksList(
                store: store,
                onOpenNote: _openNote,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              );
            case _tabLibraries:
              body = _ProjectsTab(store: store, onOpenFolder: _openFolder);
            default:
              body = _NotesTab(
                store: store,
                query: _query,
                onQuery: (q) => setState(() => _query = q),
                onOpenNote: _openNote,
                onOpenInbox: _openInbox,
              );
          }
        }
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                const AppMark(size: 28),
                const SizedBox(width: 10),
                Text(l.appTitle),
              ],
            ),
            actions: [
              if (_tab == _tabNotes) SortButton(settings: widget.settings),
              IconButton(
                tooltip: l.navArchive,
                onPressed: _openArchive,
                icon: const Icon(Icons.archive_outlined),
              ),
              IconButton(
                tooltip: l.navTrash,
                onPressed: _openTrash,
                icon: const Icon(Icons.delete_outline),
              ),
              IconButton(
                tooltip: l.navSettings,
                onPressed: () => showSettings(context, widget.settings),
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          body: body,
          floatingActionButton: empty
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Tek dokunuşla Hızlı Notlar'a yeni not.
                    FloatingActionButton.small(
                      heroTag: 'hizli-not',
                      tooltip: l.quickNote,
                      onPressed: () => _openNote(store.createNote(parentId: store.defaultNoteParent).id),
                      child: const Icon(Icons.bolt),
                    ),
                    const SizedBox(height: 12),
                    FloatingActionButton(
                      heroTag: 'yeni',
                      tooltip: _tab == _tabLibraries ? l.newProject : l.newNote,
                      onPressed: _create,
                      child: const Icon(Icons.add),
                    ),
                  ],
                ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(icon: const Icon(Icons.folder_outlined), label: l.navProjects),
              NavigationDestination(icon: const Icon(Icons.description_outlined), label: l.navNotes),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: store.openTaskCount > 0,
                  label: Text('${store.openTaskCount}'),
                  child: const Icon(Icons.check_box_outlined),
                ),
                label: l.navTasks,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NotesTab extends StatelessWidget {
  const _NotesTab({
    required this.store,
    required this.query,
    required this.onQuery,
    required this.onOpenNote,
    required this.onOpenInbox,
  });

  final KarargahStore store;
  final String query;
  final ValueChanged<String> onQuery;
  final ValueChanged<String> onOpenNote;
  final VoidCallback onOpenInbox;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final searching = query.trim().isNotEmpty;
    final notes = searching ? store.search(query) : store.activeNotes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: l.searchHint,
            prefixIcon: Icon(Icons.search, color: c.textMuted),
          ),
          onChanged: onQuery,
        ),
        const SizedBox(height: 12),
        if (!searching && store.inboxNotes.isNotEmpty)
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 12),
            color: c.accentSoft,
            child: ListTile(
              leading: Icon(Icons.inbox_outlined, color: c.onAccentSoft),
              title: Text(l.navInbox, style: TextStyle(color: c.onAccentSoft, fontWeight: FontWeight.w600)),
              subtitle: Text(l.inboxHint, style: TextStyle(color: c.onAccentSoft)),
              trailing: Text('${store.inboxNotes.length}',
                  style: TextStyle(color: c.onAccentSoft, fontWeight: FontWeight.w700)),
              onTap: onOpenInbox,
            ),
          ),
        if (notes.isEmpty)
          EmptyMessage(searching ? l.noResults : l.folderEmpty)
        else
          for (final n in notes)
            SwipeNote(
              key: ValueKey(n.id),
              store: store,
              note: n,
              child: NoteTile(store: store, note: n, showPath: true, onTap: () => onOpenNote(n.id)),
            ),
      ],
    );
  }
}

class _ProjectsTab extends StatelessWidget {
  const _ProjectsTab({required this.store, required this.onOpenFolder});

  final KarargahStore store;
  final ValueChanged<String> onOpenFolder;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        SectionLabel(l.sidebarProjects),
        for (final p in store.projects)
          FolderRow(store: store, folder: p, onTap: () => onOpenFolder(p.id)),
      ],
    );
  }
}

/// Telefonda klasör satırı: simge, ad, içerik sayısı.
class FolderRow extends StatelessWidget {
  const FolderRow({super.key, required this.store, required this.folder, required this.onTap});

  final KarargahStore store;
  final Folder folder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    final subs = store.childFolders(folder.id).length;
    final meta = [
      l.noteCount(store.noteCountIn(folder.id)),
      if (subs > 0) '$subs ${l.subfolders.toLowerCase()}',
    ].join(' · ');
    return ContextMenuArea(
      onMenu: (p) => showFolderContextMenu(context, p, store, folder),
      child: Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.border),
      ),
      child: ListTile(
        minVerticalPadding: 12,
        leading: FolderGlyph(folder: folder, size: 24),
        title: Text(folder.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(meta, style: TextStyle(color: c.textMuted)),
        trailing: Icon(Icons.chevron_right, color: c.textMuted),
        onTap: () async {
          if (store.isHiddenByLock(folder.id) &&
              !await unlockLocked(context, store, SettingsScope.of(context))) {
            return;
          }
          onTap();
        },
      ),
      ),
    );
  }
}

/// Bir proje/kitaplık/klasörün içi: alt klasörler ve notlar.
class FolderPage extends StatelessWidget {
  const FolderPage({super.key, required this.store, required this.folderId});

  final KarargahStore store;
  final String folderId;

  void _openNote(BuildContext context, String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NoteEditorPage(store: store, noteId: id),
    ));
  }

  void _openFolder(BuildContext context, String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => FolderPage(store: store, folderId: id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final folder = store.folderById(folderId);
        if (folder == null || folder.isDeleted) {
          return Scaffold(appBar: AppBar(), body: EmptyMessage(l.folderEmpty));
        }
        if (store.isHiddenByLock(folder.id)) {
          return Scaffold(
            appBar: AppBar(title: Text(folder.name)),
            body: LockedMessage(store: store),
          );
        }
        final parentPath = store.pathOf(folder.parentId).map((f) => f.name).join(' › ');
        final subs = store.childFolders(folder.id);
        final notes = store.notesIn(folder.id);
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (parentPath.isNotEmpty)
                  Text(parentPath, style: TextStyle(fontSize: 12, color: c.textMuted)),
                Text(folder.name, overflow: TextOverflow.ellipsis),
              ],
            ),
            actions: [
              FolderMenuButton(
                store: store,
                folder: folder,
                icon: const Icon(Icons.more_vert),
                onCreated: (r) {
                  if (r.note != null) _openNote(context, r.note!.id);
                },
                onTrashed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (subs.isNotEmpty) ...[
                SectionLabel(l.subfolders.toUpperCase()),
                for (final s in subs)
                  FolderRow(store: store, folder: s, onTap: () => _openFolder(context, s.id)),
                const SizedBox(height: 8),
              ],
              SectionLabel(l.notesHeader),
              if (notes.isEmpty && subs.isEmpty)
                EmptyMessage(l.folderEmpty)
              else if (store.sort == NoteSort.manual)
                ReorderableNotes(store: store, notes: notes, onOpen: (id) => _openNote(context, id))
              else
                for (final n in notes)
                  SwipeNote(
                    key: ValueKey(n.id),
                    store: store,
                    note: n,
                    child: NoteTile(store: store, note: n, onTap: () => _openNote(context, n.id)),
                  ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: l.addNote,
            onPressed: () {
              final n = store.createNote(parentId: folder.id);
              _openNote(context, n.id);
            },
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}

/// Telefonda tam ekran not.
/// Gelen kutusu: paylaşılan ve henüz bir yere konmamış notlar.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key, required this.store});

  final KarargahStore store;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final notes = store.inboxNotes;
        return Scaffold(
          appBar: AppBar(title: Text(l.navInbox)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(l.inboxHint, style: TextStyle(color: KarargahColors.of(context).textMuted)),
              const SizedBox(height: 12),
              if (notes.isEmpty)
                EmptyMessage(l.inboxEmpty)
              else
                for (final n in notes)
                  SwipeNote(
                    key: ValueKey(n.id),
                    store: store,
                    note: n,
                    child: NoteTile(
                      store: store,
                      note: n,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => NoteEditorPage(store: store, noteId: n.id),
                      )),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class NoteEditorPage extends StatelessWidget {
  const NoteEditorPage({super.key, required this.store, required this.noteId});

  final KarargahStore store;
  final String noteId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final n = store.noteById(noteId);
        if (n != null && store.isHiddenByLock(n.parentId)) {
          return Scaffold(appBar: AppBar(), body: LockedMessage(store: store));
        }
        return Scaffold(
          appBar: AppBar(
            actions: n == null || n.isDeleted
                ? null
                : noteActions(context, store, n, onDeleted: () => Navigator.of(context).maybePop()),
          ),
          body: NoteEditor(store: store, noteId: noteId, showToolbar: false),
        );
      },
    );
  }
}

class ArchivePage extends StatelessWidget {
  const ArchivePage({super.key, required this.store});

  final KarargahStore store;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.navArchive)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final notes = store.archivedNotes;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l.archiveHint, style: TextStyle(color: KarargahColors.of(context).textMuted)),
              const SizedBox(height: 12),
              if (notes.isEmpty)
                EmptyMessage(l.archiveEmpty, icon: Icons.archive_outlined)
              else
                for (final n in notes)
                  NoteTile(
                    key: ValueKey(n.id),
                    store: store,
                    note: n,
                    showPath: true,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => NoteEditorPage(store: store, noteId: n.id),
                    )),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class TrashPage extends StatelessWidget {
  const TrashPage({super.key, required this.store});

  final KarargahStore store;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.navTrash)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => TrashList(store: store, padding: const EdgeInsets.all(16)),
      ),
    );
  }
}


/// Telefonda not satırını kaydırma: sağa → sabitle, sola → çöp kutusuna taşı.
class SwipeNote extends StatelessWidget {
  const SwipeNote({super.key, required this.store, required this.note, required this.child});

  final KarargahStore store;
  final Note note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    Widget bg(Color color, IconData icon, String text, Alignment align) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          alignment: align,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ],
          ),
        );
    return Dismissible(
      key: ValueKey('kaydir-${note.id}'),
      background: bg(c.accent, Icons.push_pin_outlined, note.pinned ? l.swipeUnpin : l.swipePin, Alignment.centerLeft),
      secondaryBackground: bg(const Color(0xFFB3261E), Icons.delete_outline, l.moveToTrash, Alignment.centerRight),
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          store.togglePin(note.id);
          return false;
        }
        return true;
      },
      onDismissed: (_) {
        final messenger = ScaffoldMessenger.of(context);
        store.trashNote(note.id);
        showUndoSnackBar(messenger, l.movedToTrash, l.undo, () => store.restoreNote(note.id));
      },
      child: child,
    );
  }
}
