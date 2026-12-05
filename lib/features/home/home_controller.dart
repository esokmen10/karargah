import 'package:flutter/widgets.dart';

import '../../data/store.dart';

enum HomeView { allNotes, inbox, tasks, archive, trash, folder }

/// Ana ekranda neyin seçili olduğunu tutar.
class HomeController extends ChangeNotifier {
  HomeController(this.store);

  final KarargahStore store;

  HomeView view = HomeView.allNotes;
  String? folderId;
  String? noteId;
  String query = '';
  final Set<String> expanded = {};

  /// Ctrl/Cmd+F ile arama kutusuna gitmek için.
  final searchFocus = FocusNode();

  @override
  void dispose() {
    searchFocus.dispose();
    super.dispose();
  }

  void showInbox() {
    view = HomeView.inbox;
    folderId = null;
    query = '';
    notifyListeners();
  }

  void showAllNotes() {
    view = HomeView.allNotes;
    folderId = null;
    notifyListeners();
  }

  void showTasks() {
    view = HomeView.tasks;
    notifyListeners();
  }

  void showTrash() {
    view = HomeView.trash;
    noteId = null;
    notifyListeners();
  }

  void openFolder(String id) {
    view = HomeView.folder;
    folderId = id;
    query = '';
    for (final f in store.pathOf(id)) {
      if (f.id != id) expanded.add(f.id);
    }
    notifyListeners();
  }

  void selectNote(String? id) {
    noteId = id;
    notifyListeners();
  }

  void setQuery(String q) {
    query = q;
    notifyListeners();
  }

  void toggleExpanded(String id) {
    expanded.contains(id) ? expanded.remove(id) : expanded.add(id);
    notifyListeners();
  }

  /// Seçili klasör silindiyse veya not artık yoksa seçimi temizler.
  void sanitize() {
    if (view == HomeView.folder) {
      final f = store.folderById(folderId);
      if (f == null || f.isDeleted) {
        view = HomeView.allNotes;
        folderId = null;
      }
    }
    if (view == HomeView.folder && store.isHiddenByLock(folderId)) {
      view = HomeView.allNotes;
      folderId = null;
    }
    final n = store.noteById(noteId);
    if (n == null || n.isDeleted || store.isHiddenByLock(n.parentId)) noteId = null;
    final s = store.noteById(sideNoteId);
    if (s == null || s.isDeleted || s.id == noteId || store.isHiddenByLock(s.parentId)) sideNoteId = null;
  }

  /// Bilgisayarda yan yana açılan ikinci not.
  String? sideNoteId;

  void openSide(String id) {
    if (id == noteId) return;
    sideNoteId = id;
    notifyListeners();
  }

  void closeSide() {
    sideNoteId = null;
    notifyListeners();
  }

  void showArchive() {
    view = HomeView.archive;
    folderId = null;
    query = '';
    notifyListeners();
  }
}
