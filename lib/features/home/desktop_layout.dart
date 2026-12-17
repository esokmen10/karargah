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
import '../../platform/lock.dart';
import 'home_controller.dart';
import 'start_panel.dart';
import '../settings/settings_page.dart';
import 'welcome.dart';

/// Sürükle-bırak ile taşınan şey: bir not ya da bir klasör.
class DragItem {
  const DragItem.note(this.noteId) : folderId = null;
  const DragItem.folder(this.folderId) : noteId = null;

  final String? noteId;
  final String? folderId;
}

Widget _dragFeedback(BuildContext context, IconData icon, String label) {
  final c = KarargahColors.of(context);
  return Material(
    elevation: 6,
    borderRadius: BorderRadius.circular(10),
    color: c.surface,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: c.accent),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text)),
          ),
        ],
      ),
    ),
  );
}

/// Bilgisayar düzeni: sol menü · not listesi · not.
class DesktopLayout extends StatelessWidget {
  const DesktopLayout({super.key, required this.store, required this.home, required this.settings});

  final KarargahStore store;
  final HomeController home;
  final AppSettings settings;

  void _handleCreated(CreateResult r) {
    if (r.folder != null) {
      if (r.folder!.parentId != null) home.expanded.add(r.folder!.parentId!);
      home.openFolder(r.folder!.id);
    } else if (r.note != null) {
      home.selectNote(r.note!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([store, home, settings]),
      builder: (context, _) {
        home.sanitize();
        final l = AppLocalizations.of(context);
        final sideCollapsed = settings.sidebarCollapsed;
        final listCollapsed = settings.listCollapsed;
        return Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: sideCollapsed ? 60 : settings.sidebarWidth,
                child: sideCollapsed
                    ? _SidebarRail(store: store, home: home, settings: settings, onCreated: _handleCreated)
                    : _Sidebar(store: store, home: home, settings: settings, onCreated: _handleCreated),
              ),
              _Splitter(
                collapsed: sideCollapsed,
                tooltip: sideCollapsed ? l.expand : l.collapse,
                onToggle: () => settings.setSidebarCollapsed(!sideCollapsed),
                onDrag: (dx) => settings.setSidebarWidth(settings.sidebarWidth + dx),
              ),
              SizedBox(
                width: listCollapsed ? 52 : settings.listWidth,
                child: listCollapsed
                    ? _ListRail(store: store, home: home, settings: settings)
                    : _MiddlePane(store: store, home: home, settings: settings, onCreated: _handleCreated),
              ),
              _Splitter(
                collapsed: listCollapsed,
                tooltip: listCollapsed ? l.expand : l.collapse,
                onToggle: () => settings.setListCollapsed(!listCollapsed),
                onDrag: (dx) => settings.setListWidth(settings.listWidth + dx),
              ),
              Expanded(
                child: ColoredBox(
                  color: c.surface,
                  child: home.noteId != null && home.sideNoteId != null
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: NoteEditor(
                                key: ValueKey(home.noteId),
                                store: store,
                                noteId: home.noteId!,
                                onDeleted: () => home.selectNote(null),
                              ),
                            ),
                            VerticalDivider(width: 1, color: c.border),
                            Expanded(
                              child: NoteEditor(
                                key: ValueKey('yan-${home.sideNoteId}'),
                                store: store,
                                noteId: home.sideNoteId!,
                                onDeleted: home.closeSide,
                                onClose: home.closeSide,
                              ),
                            ),
                          ],
                        )
                      : home.noteId != null
                      ? NoteEditor(
                          key: ValueKey(home.noteId),
                          store: store,
                          noteId: home.noteId!,
                          onDeleted: () => home.selectNote(null),
                        )
                      : store.projects.isEmpty && store.activeNotes.isEmpty
                          ? Welcome(
                              onCreate: () async {
                                final r = await showCreateDialog(context, store, kind: NodeKind.project);
                                if (r != null) _handleCreated(r);
                              },
                            )
                          : StartPanel(store: store, home: home, settings: settings, onCreated: _handleCreated),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Bölmeler arasındaki ayraç: sürükleyerek genişlik ayarlanır; üstteki küçük
/// düğme soldaki bölmeyi daraltır / genişletir.
class _Splitter extends StatefulWidget {
  const _Splitter({
    required this.collapsed,
    required this.tooltip,
    required this.onToggle,
    required this.onDrag,
  });

  final bool collapsed;
  final String tooltip;
  final VoidCallback onToggle;
  final ValueChanged<double> onDrag;

  @override
  State<_Splitter> createState() => _SplitterState();
}

class _SplitterState extends State<_Splitter> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    return MouseRegion(
      cursor: widget.collapsed ? MouseCursor.defer : SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragUpdate: widget.collapsed ? null : (d) => widget.onDrag(d.delta.dx),
        child: SizedBox(
          width: 9,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Center(
                child: Container(
                  width: _hover && !widget.collapsed ? 3 : 1,
                  color: _hover && !widget.collapsed ? c.accent.withValues(alpha: 0.6) : c.border,
                ),
              ),
              Positioned(
                top: 14,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: _hover || widget.collapsed ? 1 : 0,
                  child: Tooltip(
                    message: widget.tooltip,
                    child: Material(
                      color: c.surface,
                      shape: CircleBorder(side: BorderSide(color: c.border)),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: widget.onToggle,
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(
                            widget.collapsed ? Icons.chevron_right : Icons.chevron_left,
                            size: 16,
                            color: c.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Daraltılmış sol menü: sadece simgeler.
class _SidebarRail extends StatelessWidget {
  const _SidebarRail({required this.store, required this.home, required this.settings, required this.onCreated});

  final KarargahStore store;
  final HomeController home;
  final AppSettings settings;
  final ValueChanged<CreateResult> onCreated;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    Widget item(IconData icon, String tip, bool selected, VoidCallback onTap, {int count = 0}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: IconButton(
            tooltip: tip,
            isSelected: selected,
            style: IconButton.styleFrom(backgroundColor: selected ? c.selected : null),
            icon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              child: Icon(icon, color: c.text, size: 20),
            ),
            onPressed: onTap,
          ),
        );
    return ColoredBox(
      color: c.sidebar,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 18),
            const AppMark(size: 30),
            const SizedBox(height: 14),
            IconButton.filled(
              tooltip: l.newItem,
              icon: const Icon(Icons.add),
              onPressed: () async {
                final r = await showCreateDialog(
                  context,
                  store,
                  parentId: home.view == HomeView.folder ? home.folderId : null,
                );
                if (r != null) onCreated(r);
              },
            ),
            const SizedBox(height: 12),
            item(Icons.description_outlined, l.navAllNotes, home.view == HomeView.allNotes, home.showAllNotes),
            // Gelen kutusu yalnız içinde bir şey varken görünür.
            if (store.inboxNotes.isNotEmpty || home.view == HomeView.inbox)
              item(Icons.inbox_outlined, l.navInbox, home.view == HomeView.inbox, home.showInbox,
                  count: store.inboxNotes.length),
            item(Icons.check_box_outlined, l.navTasks, home.view == HomeView.tasks, home.showTasks,
                count: store.openTaskCount),
            item(Icons.archive_outlined, l.navArchive, home.view == HomeView.archive, home.showArchive),
            item(Icons.delete_outline, l.navTrash, home.view == HomeView.trash, home.showTrash),
            item(Icons.folder_outlined, l.sidebarProjects, false, () => settings.setSidebarCollapsed(false)),
            const Spacer(),
            item(Icons.settings_outlined, l.navSettings, false, () => showSettings(context, settings)),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// Daraltılmış not listesi: genişlet, yeni not, ara.
class _ListRail extends StatelessWidget {
  const _ListRail({required this.store, required this.home, required this.settings});

  final KarargahStore store;
  final HomeController home;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    return ColoredBox(
      color: c.background,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 56),
            IconButton(
              tooltip: l.addNote,
              icon: Icon(Icons.note_add_outlined, color: c.text),
              onPressed: () {
                final parent = home.view == HomeView.folder ? home.folderId : store.defaultNoteParent;
                home.selectNote(store.createNote(parentId: parent).id);
              },
            ),
            IconButton(
              tooltip: l.searchHint,
              icon: Icon(Icons.search, color: c.text),
              onPressed: () {
                settings.setListCollapsed(false);
                WidgetsBinding.instance.addPostFrameCallback((_) => home.searchFocus.requestFocus());
              },
            ),
            IconButton(
              tooltip: l.expand,
              icon: Icon(Icons.view_list_outlined, color: c.text),
              onPressed: () => settings.setListCollapsed(false),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.store, required this.home, required this.settings, required this.onCreated});

  final KarargahStore store;
  final HomeController home;
  final AppSettings settings;
  final ValueChanged<CreateResult> onCreated;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    final pinned = store.pinnedNotes;

    Widget navItem(IconData icon, String label, bool selected, VoidCallback onTap, {String? badge}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Material(
          color: selected ? c.selected : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: c.text),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (badge != null)
                    Text(badge, style: TextStyle(fontSize: 12, color: c.textMuted)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final tree = <Widget>[];
    void addNodes(String? parentId, int depth) {
      for (final f in store.childFolders(parentId)) {
        tree.add(_TreeRow(
          store: store,
          home: home,
          folder: f,
          depth: depth,
          onCreated: onCreated,
        ));
        if (home.expanded.contains(f.id)) addNodes(f.id, depth + 1);
      }
    }

    addNodes(null, 0);

    return ColoredBox(
      color: c.sidebar,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 20, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Brand(),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () async {
                      final r = await showCreateDialog(
                        context,
                        store,
                        parentId: home.view == HomeView.folder ? home.folderId : null,
                      );
                      if (r != null) onCreated(r);
                    },
                    icon: const Icon(Icons.add),
                    label: Text(l.newItem),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  navItem(Icons.description_outlined, l.navAllNotes, home.view == HomeView.allNotes,
                      home.showAllNotes,
                      badge: '${store.activeNotes.length}'),
                  if (store.inboxNotes.isNotEmpty || home.view == HomeView.inbox)
                  DragTarget<DragItem>(
                    onWillAcceptWithDetails: (d) => d.data.noteId != null,
                    onAcceptWithDetails: (d) => store.moveNote(d.data.noteId!, null),
                    builder: (context, cand, _) => DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: cand.isNotEmpty ? c.accent : Colors.transparent, width: 2),
                      ),
                      child: navItem(Icons.inbox_outlined, l.navInbox, home.view == HomeView.inbox, home.showInbox,
                          badge: store.inboxNotes.isEmpty ? null : '${store.inboxNotes.length}'),
                    ),
                  ),
                  navItem(Icons.check_box_outlined, l.navTasks, home.view == HomeView.tasks, home.showTasks,
                      badge: store.openTaskCount > 0 ? '${store.openTaskCount}' : null),
                  navItem(Icons.archive_outlined, l.navArchive, home.view == HomeView.archive, home.showArchive,
                      badge: store.archivedNotes.isEmpty ? null : '${store.archivedNotes.length}'),
                  navItem(Icons.delete_outline, l.navTrash, home.view == HomeView.trash, home.showTrash),
                  if (pinned.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SectionLabel(l.sidebarPinned),
                    for (final n in pinned)
                      navItem(Icons.push_pin_outlined, noteTitle(context, n), home.noteId == n.id,
                          () => home.selectNote(n.id)),
                  ],
                  const SizedBox(height: 12),
                  SectionLabel(
                    l.sidebarProjects,
                    trailing: IconButton(
                      tooltip: l.newProject,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.add, size: 18, color: c.textMuted),
                      onPressed: () async {
                        final r = await showCreateDialog(context, store, kind: NodeKind.project);
                        if (r != null) onCreated(r);
                      },
                    ),
                  ),
                  ...tree,
                  const SizedBox(height: 16),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SyncStatus(),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () => showSettings(context, settings),
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      foregroundColor: c.text,
                    ),
                    icon: const Icon(Icons.settings_outlined),
                    label: Text(l.navSettings),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TreeRow extends StatelessWidget {
  const _TreeRow({
    required this.store,
    required this.home,
    required this.folder,
    required this.depth,
    required this.onCreated,
  });

  final KarargahStore store;
  final HomeController home;
  final Folder folder;
  final int depth;
  final ValueChanged<CreateResult> onCreated;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final selected = home.view == HomeView.folder && home.folderId == folder.id;
    final hasChildren = store.hasChildren(folder.id);
    final open = home.expanded.contains(folder.id);
    final row = ContextMenuArea(
      onMenu: (p) => showFolderContextMenu(
        context,
        p,
        store,
        folder,
        onCreated: (r) {
          home.expanded.add(folder.id);
          onCreated(r);
        },
      ),
      child: Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: Material(
        color: selected ? c.selected : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            if (store.isHiddenByLock(folder.id) &&
                !await unlockLocked(context, store, SettingsScope.of(context))) {
              return;
            }
            home.openFolder(folder.id);
          },
          child: Padding(
            padding: EdgeInsets.only(left: 2.0 + depth * 16),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  height: 36,
                  child: hasChildren
                      ? IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          onPressed: () => home.toggleExpanded(folder.id),
                          icon: Icon(open ? Icons.expand_more : Icons.chevron_right, color: c.textMuted),
                        )
                      : null,
                ),
                FolderGlyph(folder: folder),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      folder.name,
                      style: TextStyle(
                        color: c.text,
                        height: 1.3,
                        fontWeight: selected || folder.kind == NodeKind.project
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
                FolderMenuButton(
                  store: store,
                  folder: folder,
                  onCreated: (r) {
                    home.expanded.add(folder.id);
                    onCreated(r);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
    // Not ya da klasör bu satırın üstüne bırakılınca içine taşınır.
    final target = DragTarget<DragItem>(
      onWillAcceptWithDetails: (d) =>
          d.data.noteId != null || store.canMoveFolder(d.data.folderId!, folder.id),
      onAcceptWithDetails: (d) {
        if (d.data.noteId != null) {
          store.moveNote(d.data.noteId!, folder.id);
        } else {
          store.moveFolder(d.data.folderId!, folder.id);
          home.expanded.add(folder.id);
        }
      },
      builder: (context, cand, _) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cand.isNotEmpty ? c.accent : Colors.transparent, width: 2),
        ),
        child: row,
      ),
    );
    if (folder.kind == NodeKind.project) return target;
    return Draggable<DragItem>(
      data: DragItem.folder(folder.id),
      feedback: _dragFeedback(context, Icons.folder_outlined, folder.name),
      childWhenDragging: Opacity(opacity: 0.4, child: target),
      child: target,
    );
  }
}

class _MiddlePane extends StatelessWidget {
  const _MiddlePane({required this.store, required this.home, required this.settings, required this.onCreated});

  final KarargahStore store;
  final HomeController home;
  final AppSettings settings;
  final ValueChanged<CreateResult> onCreated;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final text = Theme.of(context).textTheme;
    const pad = EdgeInsets.fromLTRB(16, 20, 16, 16);

    switch (home.view) {
      case HomeView.tasks:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 16, 4),
              child: Text(l.navTasks, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: TasksList(store: store, onOpenNote: home.selectNote, padding: pad),
            ),
          ],
        );
      case HomeView.trash:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 16, 4),
              child: Text(l.navTrash, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Expanded(child: TrashList(store: store, padding: pad)),
          ],
        );
      case HomeView.archive:
        final archived = store.archivedNotes;
        return ListView(
          padding: pad,
          children: [
            Text(l.navArchive, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(l.archiveHint, style: text.bodySmall?.copyWith(color: c.textMuted)),
            const SizedBox(height: 12),
            if (archived.isEmpty)
              EmptyMessage(l.archiveEmpty, icon: Icons.archive_outlined)
            else
              for (final n in archived)
                NoteTile(
                  key: ValueKey(n.id),
                  store: store,
                  note: n,
                  showPath: true,
                  selected: home.noteId == n.id,
                  onTap: () => home.selectNote(n.id),
                ),
          ],
        );
      case HomeView.allNotes:
      case HomeView.inbox:
      case HomeView.folder:
        final folder = home.view == HomeView.folder ? store.folderById(home.folderId) : null;
        final inbox = home.view == HomeView.inbox;
        final searching = home.query.trim().isNotEmpty;
        final notes = searching
            ? store.search(home.query, withinFolder: folder?.id).where((n) => !inbox || n.parentId == null).toList()
            : folder != null
                ? store.notesIn(folder.id)
                : inbox
                    ? store.inboxNotes
                    : store.activeNotes;
        final subfolders = folder != null && !searching ? store.childFolders(folder.id) : const <Folder>[];
        final parentPath = folder != null ? store.pathOf(folder.parentId).map((f) => f.name).join(' › ') : '';

        return ListView(
          padding: pad,
          children: [
            if (parentPath.isNotEmpty)
              Text(parentPath, style: text.bodySmall?.copyWith(color: c.textMuted)),
            Row(
              children: [
                if (folder != null) ...[
                  FolderGlyph(folder: folder, size: 20),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    folder?.name ?? (inbox ? l.navInbox : l.navAllNotes),
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.3),
                  ),
                ),
                SortButton(settings: settings),
                if (folder != null)
                  FolderMenuButton(store: store, folder: folder, onCreated: (r) {
                    home.expanded.add(folder.id);
                    onCreated(r);
                  }),
              ],
            ),
            Text(
              inbox ? '${l.noteCount(notes.length)} · ${l.inboxHint}' : l.noteCount(notes.length),
              style: text.bodySmall?.copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              key: ValueKey('search-${home.view}-${home.folderId}'),
              focusNode: home.searchFocus,
              decoration: InputDecoration(
                hintText: l.searchHint,
                prefixIcon: Icon(Icons.search, color: c.textMuted),
              ),
              onChanged: home.setQuery,
            ),
            const SizedBox(height: 12),
            if (subfolders.isNotEmpty) ...[
              // Alt klasörler: bölmeyi boydan boya kaplayan, notlardan ayrı tonda satırlar.
              for (final s in subfolders)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ContextMenuArea(
                    onMenu: (p) => showFolderContextMenu(context, p, store, s, onCreated: onCreated),
                    child: Material(
                      color: Color.lerp(c.background, c.accent, 0.09),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Color.lerp(c.border, c.accent, 0.25)!),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          if (store.isHiddenByLock(s.id) &&
                              !await unlockLocked(context, store, SettingsScope.of(context))) {
                            return;
                          }
                          home.openFolder(s.id);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              FolderGlyph(folder: s, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  s.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: c.text),
                                ),
                              ),
                              Text(
                                '${store.noteCountIn(s.id)}',
                                style: text.bodySmall?.copyWith(color: c.textMuted),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
            ],
            if (folder != null && !searching)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    final n = store.createNote(parentId: folder.id);
                    home.selectNote(n.id);
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l.addNote),
                ),
              ),
            if (notes.isEmpty)
              EmptyMessage(searching ? l.noResults : l.folderEmpty)
            else if (store.sort == NoteSort.manual && !searching)
              ReorderableNotes(
                store: store,
                notes: notes,
                selectedId: home.noteId,
                onOpen: home.selectNote,
                onOpenSide: home.openSide,
              )
            else
              for (final n in notes)
                Draggable<DragItem>(
                  key: ValueKey(n.id),
                  data: DragItem.note(n.id),
                  feedback: _dragFeedback(context, Icons.description_outlined, noteTitle(context, n)),
                  childWhenDragging: Opacity(
                    opacity: 0.4,
                    child: NoteTile(store: store, note: n, showPath: folder == null || searching, onTap: () {}),
                  ),
                  child: NoteTile(
                    store: store,
                    note: n,
                    selected: home.noteId == n.id,
                    showPath: folder == null || searching,
                    onTap: () => home.selectNote(n.id),
                    onOpenSide: home.noteId == null || home.noteId == n.id ? null : () => home.openSide(n.id),
                  ),
                ),
          ],
        );
    }
  }
}
