import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'repository.dart';
import 'turkish_text.dart';

/// Çöp kutusundaki öğelerin kalıcı olarak silinmeden önce bekleme süresi.
const trashRetention = Duration(days: 30);

/// Bir notun içindeki tek görev (Görevler ekranı için).
class TaskRef {
  TaskRef(this.note, this.task);
  final Note note;
  final TaskItem task;
}

/// Çöp kutusunda gösterilen öğe: ya klasör (alt öğeleriyle) ya not.
class TrashEntry {
  TrashEntry.folder(Folder this.folder) : note = null;
  TrashEntry.note(Note this.note) : folder = null;

  final Folder? folder;
  final Note? note;

  DateTime get deletedAt => (folder?.deletedAt ?? note?.deletedAt)!;
}

/// Tüm proje/klasör/not verisini tutar, değişiklikleri kaydeder.
/// Not sıralama seçenekleri.
enum NoteSort { updated, created, title, manual }

class KarargahStore extends ChangeNotifier {
  KarargahStore(this._repo, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final Repository _repo;
  final DateTime Function() _now;

  final List<Folder> _folders = [];
  final List<Note> _notes = [];
  final Map<String, Timer> _pendingNoteSaves = {};
  Future<void> _queue = Future.value();
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Kullanıcının bu cihazda yaptığı her değişiklikte artar (eşitlemeyi tetikler).
  int localRevision = 0;

  void _localChange() {
    localRevision++;
    notifyListeners();
  }
  Map<String, Object?>? loadedSettings;

  // ---------------------------------------------------------------- yükleme

  Future<void> load() async {
    final s = await _repo.load();
    _folders
      ..clear()
      ..addAll(s.folders);
    _notes
      ..clear()
      ..addAll(s.notes);
    loadedSettings = s.settings;
    _loaded = true;
    await purgeExpiredTrash();
    notifyListeners();
  }

  /// Kayıtları sırayla yapar (aynı dosyaya aynı anda yazılmasın).
  Future<void> _enqueue(Future<void> Function() job) {
    _queue = _queue.then((_) => job()).catchError((Object e) {
      debugPrint('Kayıt hatası: $e');
    });
    return _queue;
  }

  Future<void> _saveFolders() => _enqueue(() => _repo.saveFolders(List.of(_folders)));

  Future<void> _saveNoteNow(Note n) {
    _pendingNoteSaves.remove(n.id)?.cancel();
    return _enqueue(() => _repo.saveNote(n));
  }

  /// Yazarken her tuşta değil, kısa bir duraklamadan sonra kaydeder.
  void _saveNoteSoon(Note n) {
    _pendingNoteSaves[n.id]?.cancel();
    _pendingNoteSaves[n.id] =
        Timer(const Duration(milliseconds: 400), () => _saveNoteNow(n));
  }

  /// Bekleyen tüm kayıtları hemen yazar.
  Future<void> flush() async {
    final ids = _pendingNoteSaves.keys.toList();
    for (final id in ids) {
      final n = noteById(id);
      if (n != null) await _saveNoteNow(n);
    }
    await _queue;
  }

  Future<void> saveSettings(Map<String, Object?> s) =>
      _enqueue(() => _repo.saveSettings(s));

  @override
  void dispose() {
    for (final t in _pendingNoteSaves.values) {
      t.cancel();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- okuma

  Folder? folderById(String? id) {
    if (id == null) return null;
    for (final f in _folders) {
      if (f.id == id) return f;
    }
    return null;
  }

  Note? noteById(String? id) {
    if (id == null) return null;
    for (final n in _notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  List<Folder> get projects => childFolders(null);

  /// Silinemeyen "Hızlı Notlar" kitaplığı. Kimliği her cihazda aynı, böylece
  /// iki cihaz ayrı ayrı oluştursa bile tek kitaplık olur.
  static const quickNotesId = 'hizli-notlar';

  Folder? get quickNotes => folderById(quickNotesId);

  bool isProtected(String id) => id == quickNotesId;

  /// Hızlı Notlar kitaplığı yoksa (ya da çöpe atılmışsa) geri getirir.
  void ensureQuickNotes() {
    final f = folderById(quickNotesId);
    if (f != null && !f.isDeleted) return;
    final at = _now();
    if (f != null) {
      f.deletedAt = null;
      f.updatedAt = at;
    } else {
      _folders.add(Folder(
        id: quickNotesId,
        kind: NodeKind.project,
        name: 'Hızlı Notlar',
        colorIndex: 4,
        createdAt: at,
        updatedAt: at,
      ));
    }
    _saveFolders();
    _localChange();
  }

  /// Yeni notun varsayılan yeri: Hızlı Notlar (varsa).
  String? get defaultNoteParent => quickNotes?.isDeleted == false ? quickNotesId : null;

  /// Son kullanılan klasörler (en son düzenlenen notlarına göre), hızlı yer önerisi için.
  List<Folder> recentFolders({int limit = 3}) {
    final seen = <String>{};
    final out = <Folder>[];
    final notes = _notes.where((n) => !n.isDeleted && n.parentId != null).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    for (final n in notes) {
      final id = n.parentId!;
      if (id == quickNotesId || !seen.add(id)) continue;
      final f = folderById(id);
      if (f == null || f.isDeleted) continue;
      out.add(f);
      if (out.length >= limit) break;
    }
    return out;
  }

  /// Notun bir kopyasını aynı yerde oluşturur (ekler dahil, dosyalar paylaşılır).
  Note? duplicateNote(String id) {
    final src = noteById(id);
    if (src == null) return null;
    final at = _now();
    final copy = Note(
      id: newId(),
      title: src.title.trim().isEmpty ? src.title : '${src.title} (kopya)',
      body: src.body,
      tasks: [for (final t in src.tasks) TaskItem(id: newId(), text: t.text, done: t.done)],
      attachments: [...src.attachments],
      parentId: src.parentId,
      createdAt: at,
      updatedAt: at,
    );
    _notes.add(copy);
    _enqueue(() => _repo.saveNote(copy));
    _localChange();
    return copy;
  }

  /// Bir öğenin doğrudan alt klasörleri (silinmemiş), alfabetik.
  List<Folder> childFolders(String? parentId) {
    final list = _folders
        .where((f) => !f.isDeleted && f.parentId == parentId)
        .toList()
      ..sort((a, b) {
        // Hızlı Notlar her zaman en üstte; aynı seviyede kitaplıklar klasörlerden önce.
        if (a.id == quickNotesId) return -1;
        if (b.id == quickNotesId) return 1;
        final k = a.kind.index.compareTo(b.kind.index);
        return k != 0 ? k : trCompare(a.name, b.name);
      });
    return list;
  }

  bool hasChildren(String id) =>
      _folders.any((f) => !f.isDeleted && f.parentId == id);

  /// Bir öğenin altındaki tüm klasörler (kendisi dahil değil).
  List<Folder> descendants(String id) {
    final out = <Folder>[];
    void walk(String pid) {
      for (final f in _folders.where((f) => f.parentId == pid)) {
        out.add(f);
        walk(f.id);
      }
    }

    walk(id);
    return out;
  }

  /// Projeden bu öğeye kadar olan yol.
  List<Folder> pathOf(String? id) {
    final out = <Folder>[];
    var cur = folderById(id);
    var guard = 0;
    while (cur != null && guard++ < 100) {
      out.insert(0, cur);
      cur = folderById(cur.parentId);
    }
    return out;
  }

  String pathLabel(String? id) => pathOf(id).map((f) => f.name).join(' › ');

  Folder? projectOf(String? id) {
    final p = pathOf(id);
    return p.isEmpty ? null : p.first;
  }

  /// Genel listelerde (Tüm notlar, arama, görevler) görünen notlar: silinmemiş,
  /// arşivlenmemiş, kilitli bir klasörde olmayan (kilit açıksa görünür) ve
  /// şablon olmayan notlar.
  List<Note> get activeNotes => _sortNotes(_notes.where(_listed));

  bool _listed(Note n) =>
      !n.isDeleted && !n.archived && !isHiddenByLock(n.parentId) && !_inTemplates(n.parentId);

  bool _inTemplates(String? folderId) => folderId == templatesId;

  /// Bir klasörün doğrudan içindeki notlar (arşivdekiler hariç).
  List<Note> notesIn(String? folderId) =>
      _sortNotes(_notes.where((n) => !n.isDeleted && !n.archived && n.parentId == folderId));

  int noteCountIn(String folderId) =>
      _notes.where((n) => !n.isDeleted && !n.archived && n.parentId == folderId).length;

  /// Arşivdeki notlar.
  List<Note> get archivedNotes => _sortNotes(
        _notes.where((n) => !n.isDeleted && n.archived && !isHiddenByLock(n.parentId)),
      );

  // ---------------------------------------------------------------- kilit

  bool _unlocked = false;

  /// Bu oturumda kilitli klasörler açıldı mı? Uygulama arka plana geçince kapanır.
  bool get unlocked => _unlocked;

  void unlock() {
    if (_unlocked) return;
    _unlocked = true;
    notifyListeners();
  }

  void lock() {
    if (!_unlocked) return;
    _unlocked = false;
    notifyListeners();
  }

  /// Klasörün kendisi ya da üstlerinden biri kilitli mi?
  bool isLockedFolder(String? id) => pathOf(id).any((f) => f.locked);

  /// Kilitli ve henüz açılmamış.
  bool isHiddenByLock(String? folderId) => !_unlocked && isLockedFolder(folderId);

  bool get hasLockedFolders => _folders.any((f) => f.locked && !f.isDeleted);

  void setFolderLocked(String id, bool locked) {
    final f = folderById(id);
    if (f == null || isProtected(id) || f.locked == locked) return;
    f.locked = locked;
    f.updatedAt = _now();
    _saveFolders();
    _localChange();
  }

  // ---------------------------------------------------------------- şablonlar

  /// Kullanıcının kendi şablonlarının durduğu kitaplık (ilk şablon kaydedilince oluşur).
  static const templatesId = 'sablonlar';

  List<Note> get userTemplates => notesIn(templatesId);

  /// Notun bir kopyasını "Şablonlar" kitaplığına koyar.
  Note? saveAsTemplate(String noteId) {
    final src = noteById(noteId);
    if (src == null) return null;
    final f = folderById(templatesId);
    final at = _now();
    if (f == null) {
      _folders.add(Folder(
        id: templatesId,
        kind: NodeKind.project,
        name: 'Şablonlar',
        colorIndex: 9,
        createdAt: at,
        updatedAt: at,
      ));
      _saveFolders();
    } else if (f.isDeleted) {
      f.deletedAt = null;
      f.updatedAt = at;
      _saveFolders();
    }
    final t = Note(
      id: newId(),
      title: src.title,
      body: src.body,
      tasks: [for (final x in src.tasks) TaskItem(id: newId(), text: x.text)],
      parentId: templatesId,
      createdAt: at,
      updatedAt: at,
    );
    _notes.add(t);
    _saveNoteNow(t);
    _localChange();
    return t;
  }

  /// Şablondan yeni not.
  Note createFromTemplate({
    String? parentId,
    required String title,
    required String body,
    List<String> tasks = const [],
  }) {
    final n = createNote(parentId: parentId, title: title);
    n.body = body;
    for (final t in tasks) {
      n.tasks.add(TaskItem(id: newId(), text: t));
    }
    _saveNoteNow(n);
    _localChange();
    return n;
  }

  // ---------------------------------------------------------------- arşiv, birleştirme

  void setArchived(String id, bool archived) {
    final n = noteById(id);
    if (n == null || n.archived == archived) return;
    n.archived = archived;
    if (archived) n.pinned = false;
    _touch(n, immediate: true);
  }

  /// [sourceId] notunu [targetId] notunun sonuna ekler, kaynağı çöp kutusuna taşır.
  void mergeNotes(String sourceId, String targetId) {
    final src = noteById(sourceId);
    final dst = noteById(targetId);
    if (src == null || dst == null || src.id == dst.id) return;
    _snapshot(dst, force: true);
    final title = src.title.trim();
    final parts = [
      dst.body.trimRight(),
      if (title.isNotEmpty) '## $title',
      if (src.body.trim().isNotEmpty) src.body.trim(),
    ].where((s) => s.isNotEmpty);
    dst.body = parts.join('\n\n');
    for (final t in src.tasks) {
      dst.tasks.add(TaskItem(id: newId(), text: t.text, done: t.done, due: t.due));
    }
    dst.attachments.addAll(src.attachments.where((a) => !dst.attachments.any((x) => x.id == a.id)));
    _touch(dst, immediate: true);
    trashNote(src.id);
  }

  // ---------------------------------------------------------------- elle sıralama

  /// Listedeki [oldIndex] sıradaki notu [newIndex] sırasına taşır ve listeyi
  /// yeniden numaralar. "Son düzenleme" tarihini değiştirmez.
  void reorder(List<Note> list, int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= list.length) return;
    final items = [...list];
    final moved = items.removeAt(oldIndex);
    items.insert(newIndex.clamp(0, items.length), moved);
    for (var i = 0; i < items.length; i++) {
      final n = items[i];
      if (n.order == i.toDouble()) continue;
      n.order = i.toDouble();
      _saveNoteNow(n);
    }
    _localChange();
  }

  List<Note> get pinnedNotes => activeNotes.where((n) => n.pinned).toList();

  /// Sabitlenenler önce, sonra en son düzenlenen.
  NoteSort _sort = NoteSort.updated;

  /// Not listelerinin sırası (sabitlenenler her zaman en üstte).
  NoteSort get sort => _sort;
  set sort(NoteSort v) {
    if (v == _sort) return;
    _sort = v;
    notifyListeners();
  }

  List<Note> _sortNotes(Iterable<Note> notes) {
    final list = notes.toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return switch (_sort) {
          NoteSort.updated => b.updatedAt.compareTo(a.updatedAt),
          NoteSort.created => b.createdAt.compareTo(a.createdAt),
          NoteSort.manual => _manualCompare(a, b),
          NoteSort.title => trCompare(
              a.title.trim().isEmpty ? '\uffff' : a.title.trim(),
              b.title.trim().isEmpty ? '\uffff' : b.title.trim(),
            ),
        };
      });
    return list;
  }

  /// Elle sıralananlar önce (sıra numarasına göre), sonra yeniler en üstte.
  static int _manualCompare(Note a, Note b) {
    final ao = a.order, bo = b.order;
    if (ao != null && bo != null) return ao.compareTo(bo);
    if (ao == null && bo == null) return b.createdAt.compareTo(a.createdAt);
    return ao == null ? -1 : 1; // sıralanmamış (yeni) not en üstte
  }

  /// Gelen kutusu: henüz bir yere konmamış notlar (paylaşılanlar buraya düşer).
  List<Note> get inboxNotes =>
      _sortNotes(_notes.where((n) => !n.isDeleted && !n.archived && n.parentId == null));

  /// Başlık, metin ve görevlerde Türkçe uyumlu arama.
  List<Note> search(String query, {String? withinFolder}) {
    final q = query.trim();
    Iterable<Note> pool = activeNotes;
    if (withinFolder != null) {
      final ids = {withinFolder, ...descendants(withinFolder).map((f) => f.id)};
      pool = pool.where((n) => ids.contains(n.parentId));
    }
    if (q.isEmpty) return pool.toList();
    return pool.where((n) {
      final text = [
        n.title,
        n.body,
        ...n.tasks.map((t) => t.text),
        pathLabel(n.parentId),
      ].join('\n');
      return matchesQuery(text, q);
    }).toList();
  }

  /// Tüm notlardaki görevler: önce yapılmamışlar.
  List<TaskRef> allTasks({bool includeDone = true}) {
    final out = <TaskRef>[];
    for (final n in activeNotes) {
      for (final t in n.tasks) {
        if (includeDone || !t.done) out.add(TaskRef(n, t));
      }
    }
    out.sort((a, b) {
      if (a.task.done != b.task.done) return a.task.done ? 1 : -1;
      // Tarihliler önce, en yakın tarih en üstte.
      final ad = a.task.due, bd = b.task.due;
      if (ad != null && bd != null && ad != bd) return ad.compareTo(bd);
      if ((ad == null) != (bd == null)) return ad == null ? 1 : -1;
      return b.note.updatedAt.compareTo(a.note.updatedAt);
    });
    return out;
  }

  void setTaskDue(String noteId, String taskId, DateTime? due) {
    final n = noteById(noteId);
    if (n == null) return;
    for (final t in n.tasks) {
      if (t.id == taskId) t.due = due == null ? null : DateTime(due.year, due.month, due.day);
    }
    _touch(n, immediate: true);
  }

  /// Bugünün tarihi (saat yok).
  DateTime get today {
    final n = _now();
    return DateTime(n.year, n.month, n.day);
  }

  int get openTaskCount =>
      activeNotes.fold(0, (s, n) => s + n.tasks.where((t) => !t.done).length);

  // ---------------------------------------------------------------- klasörler

  /// Bu türde bir öğe bu konuma eklenebilir mi?
  bool canPlace(NodeKind kind, String? parentId) {
    final parent = folderById(parentId);
    switch (kind) {
      case NodeKind.project:
        return parentId == null;
      case NodeKind.folder:
        return parent != null;
    }
  }

  Folder createFolder({
    required NodeKind kind,
    required String name,
    String? parentId,
    int colorIndex = 0,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Ad boş olamaz');
    if (!canPlace(kind, parentId)) {
      throw ArgumentError('Bu konuma eklenemez');
    }
    final f = Folder(
      id: newId(),
      kind: kind,
      name: trimmed,
      parentId: kind == NodeKind.project ? null : parentId,
      colorIndex: colorIndex,
      createdAt: _now(),
    );
    _folders.add(f);
    _saveFolders();
    _localChange();
    return f;
  }

  /// Klasör sürükle-bırak ile bu konuma taşınabilir mi?
  bool canMoveFolder(String id, String? parentId) {
    final f = folderById(id);
    final target = folderById(parentId);
    if (f == null || f.kind == NodeKind.project || target == null || target.isDeleted) return false;
    if (parentId == id || f.parentId == parentId) return false;
    return !descendants(id).any((d) => d.id == parentId);
  }

  void moveFolder(String id, String parentId) {
    if (!canMoveFolder(id, parentId)) return;
    final f = folderById(id)!;
    f.parentId = parentId;
    f.updatedAt = _now();
    _saveFolders();
    _localChange();
  }

  void renameFolder(String id, String name) {
    if (isProtected(id)) return;
    final f = folderById(id);
    final trimmed = name.trim();
    if (f == null || trimmed.isEmpty) return;
    f.name = trimmed;
    f.updatedAt = _now();
    _saveFolders();
    _localChange();
  }

  void setProjectColor(String id, int colorIndex) {
    final f = folderById(id);
    if (f == null) return;
    f.colorIndex = colorIndex;
    f.updatedAt = _now();
    _saveFolders();
    _localChange();
  }

  /// Klasörü, alt klasörlerini ve içindeki notları çöp kutusuna taşır.
  void trashFolder(String id) {
    final f = folderById(id);
    if (f == null || f.isDeleted || isProtected(id)) return;
    final at = _now();
    final group = [f, ...descendants(id)];
    final ids = group.map((g) => g.id).toSet();
    for (final g in group) {
      if (g.deletedAt == null) {
        g.deletedAt = at;
        g.updatedAt = at;
      }
    }
    for (final n in _notes) {
      if (!n.isDeleted && ids.contains(n.parentId)) {
        n.deletedAt = at;
        n.updatedAt = at;
        _saveNoteNow(n);
      }
    }
    _saveFolders();
    _localChange();
  }

  // ---------------------------------------------------------------- notlar

  Note createNote({String? parentId, String title = ''}) {
    final now = _now();
    final n = Note(
      id: newId(),
      title: title,
      parentId: folderById(parentId)?.isDeleted == false ? parentId : null,
      createdAt: now,
      updatedAt: now,
    );
    _notes.add(n);
    _saveNoteNow(n);
    _localChange();
    return n;
  }

  void _touch(Note n, {bool immediate = false}) {
    n.updatedAt = _now();
    immediate ? _saveNoteNow(n) : _saveNoteSoon(n);
    _localChange();
  }

  void updateNoteText(String id, {String? title, String? body}) {
    final n = noteById(id);
    if (n == null) return;
    if ((title != null && title != n.title) || (body != null && body != n.body)) _snapshot(n);
    if (title != null) n.title = title;
    if (body != null) n.body = body;
    _touch(n);
  }

  void setNoteAlign(String id, String align) {
    final n = noteById(id);
    if (n == null || n.align == align) return;
    n.align = align;
    _touch(n, immediate: true);
  }

  void togglePin(String id) {
    final n = noteById(id);
    if (n == null) return;
    n.pinned = !n.pinned;
    _touch(n, immediate: true);
  }

  void moveNote(String id, String? parentId) {
    final n = noteById(id);
    if (n == null) return;
    n.parentId = parentId;
    _touch(n, immediate: true);
  }

  void trashNote(String id) {
    final n = noteById(id);
    if (n == null || n.isDeleted) return;
    n.deletedAt = _now();
    n.updatedAt = n.deletedAt!;
    _saveNoteNow(n);
    _localChange();
  }

  // ---------------------------------------------------------------- sürüm geçmişi

  /// Bir notta tutulan en fazla eski sürüm sayısı.
  static const historyLimit = 50;

  /// Art arda yazarken her tuşta değil, en az bu kadar arayla sürüm alınır.
  static const historyGap = Duration(minutes: 10);

  final Map<String, DateTime> _lastSnapshotAt = {};

  /// Not değişmeden önceki hâlini geçmişe ekler.
  /// [force] olmadan, son sürümden bu yana [historyGap] geçmediyse eklemez.
  void _snapshot(Note n, {bool force = false}) {
    if (n.title.isEmpty && n.body.isEmpty && n.tasks.isEmpty) return;
    final now = _now();
    final last = _lastSnapshotAt[n.id];
    if (!force && last != null && now.difference(last) < historyGap) return;
    _lastSnapshotAt[n.id] = now;
    final version = NoteVersion.of(n);
    final id = n.id;
    _enqueue(() async {
      final list = (await _repo.loadHistory(id)).map(NoteVersion.fromJson).toList();
      if (list.isNotEmpty && list.last.sameContentAs(version)) return;
      list.add(version);
      while (list.length > historyLimit) {
        list.removeAt(0);
      }
      await _repo.saveHistory(id, [for (final v in list) v.toJson()]);
    });
  }

  /// Notun eski sürümleri, en yeni önce.
  Future<List<NoteVersion>> historyOf(String noteId) async {
    await _queue;
    final list = (await _repo.loadHistory(noteId)).map(NoteVersion.fromJson).toList();
    return list.reversed.toList();
  }

  /// Notu eski bir sürümüne döndürür; şimdiki hâli de geçmişe eklenir.
  void restoreVersion(String noteId, NoteVersion v) {
    final n = noteById(noteId);
    if (n == null) return;
    _snapshot(n, force: true);
    n.title = v.title;
    n.body = v.body;
    n.tasks
      ..clear()
      ..addAll([for (final t in v.tasks) TaskItem(id: newId(), text: t.text, done: t.done)]);
    _touch(n, immediate: true);
  }

  // ---------------------------------------------------------------- ekler

  /// Cihazdaki bir dosyayı nota ekler (kopyalar). Not yoksa null.
  Future<Attachment?> addAttachmentFile(String noteId, String path, {String? name}) async {
    final n = noteById(noteId);
    if (n == null) return null;
    final shown = (name ?? path.split(RegExp(r'[/\\]')).last).trim();
    final a0 = Attachment(
      id: newId(),
      name: shown.isEmpty ? 'dosya' : shown,
      ext: Attachment.extOf(shown),
      size: 0,
      createdAt: _now(),
    );
    final size = await _repo.importAttachment(a0.fileName, path);
    final a = Attachment(id: a0.id, name: a0.name, ext: a0.ext, size: size, createdAt: a0.createdAt);
    n.attachments.add(a);
    _touch(n, immediate: true);
    return a;
  }

  /// Bellekteki baytları ek olarak kaydeder (testler ve paylaşılan içerik için).
  Future<Attachment?> addAttachmentBytes(String noteId, String name, List<int> bytes) async {
    final n = noteById(noteId);
    if (n == null) return null;
    final a = Attachment(
      id: newId(),
      name: name,
      ext: Attachment.extOf(name),
      size: bytes.length,
      createdAt: _now(),
    );
    await _repo.writeAttachment(a.fileName, bytes);
    n.attachments.add(a);
    _touch(n, immediate: true);
    return a;
  }

  void removeAttachment(String noteId, String attachmentId) {
    final n = noteById(noteId);
    if (n == null) return;
    final i = n.attachments.indexWhere((a) => a.id == attachmentId);
    if (i < 0) return;
    // Dosya hemen silinmez ("Geri al" için); kullanılmayan dosyalar açılışta temizlenir.
    n.attachments.removeAt(i);
    _touch(n, immediate: true);
  }

  /// "Geri al": kaldırılan eki aynı yerine geri koyar.
  void restoreAttachment(String noteId, Attachment a, int index) {
    final n = noteById(noteId);
    if (n == null || n.attachments.any((x) => x.id == a.id)) return;
    n.attachments.insert(index.clamp(0, n.attachments.length), a);
    _touch(n, immediate: true);
  }

  /// Hiçbir notun kullanmadığı ek dosyalarını cihazdan siler (Drive'a dokunmaz).
  Future<void> cleanUnusedAttachments() async {
    final used = {for (final n in _notes) for (final a in n.attachments) a.fileName};
    for (final f in await _repo.listAttachments()) {
      if (!used.contains(f)) await _repo.deleteAttachment(f);
    }
  }

  bool _attachmentInUse(String fileName) =>
      _notes.any((n) => n.attachments.any((a) => a.fileName == fileName));

  /// Ekin cihazdaki yolu (henüz Drive'dan inmemişse dosya olmayabilir).
  String? attachmentPath(Attachment a) => _repo.attachmentPath(a.fileName);

  Future<bool> hasAttachmentFile(Attachment a) => _repo.hasAttachment(a.fileName);

  /// Çöp kutusundakiler dahil tüm notların ekleri (eşitleme için).
  Iterable<Attachment> get allAttachments => _notes.expand((n) => n.attachments);

  /// Silinmemiş ya da çöpteki tüm notların sayısı.
  int get allNotesCount => _notes.length;

  Repository get repository => _repo;

  /// Ek dosyaları Drive'dan indi: önizlemeler yenilensin.
  void attachmentsChanged() => notifyListeners();

  // ---------------------------------------------------------------- görevler

  TaskItem? addTask(String noteId, String text) {
    final n = noteById(noteId);
    final trimmed = text.trim();
    if (n == null || trimmed.isEmpty) return null;
    _snapshot(n);
    final t = TaskItem(id: newId(), text: trimmed);
    n.tasks.add(t);
    _touch(n, immediate: true);
    return t;
  }

  void toggleTask(String noteId, String taskId) {
    final n = noteById(noteId);
    if (n == null) return;
    for (final t in n.tasks) {
      if (t.id == taskId) t.done = !t.done;
    }
    _touch(n, immediate: true);
  }

  void editTask(String noteId, String taskId, String text) {
    final n = noteById(noteId);
    if (n == null) return;
    for (final t in n.tasks) {
      if (t.id == taskId) t.text = text;
    }
    _touch(n);
  }

  void removeTask(String noteId, String taskId) {
    final n = noteById(noteId);
    if (n == null) return;
    _snapshot(n);
    n.tasks.removeWhere((t) => t.id == taskId);
    _touch(n, immediate: true);
  }

  // ---------------------------------------------------------------- çöp kutusu

  /// Çöp kutusunda gösterilecek öğeler (bir klasörle birlikte silinenler ayrıca gösterilmez).
  List<TrashEntry> get trash {
    final out = <TrashEntry>[];
    for (final f in _folders.where((f) => f.isDeleted)) {
      final parent = folderById(f.parentId);
      if (parent == null || parent.deletedAt != f.deletedAt) {
        out.add(TrashEntry.folder(f));
      }
    }
    for (final n in _notes.where((n) => n.isDeleted)) {
      final parent = folderById(n.parentId);
      if (parent == null || parent.deletedAt != n.deletedAt) {
        out.add(TrashEntry.note(n));
      }
    }
    out.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return out;
  }

  /// Silinmiş üst klasörleri de geri getirir ki öğe yerine dönebilsin.
  void _restoreAncestors(String? parentId) {
    for (final f in pathOf(parentId)) {
      if (f.deletedAt != null) {
        f.deletedAt = null;
        f.updatedAt = _now();
      }
    }
  }

  void restoreFolder(String id) {
    final f = folderById(id);
    if (f == null || !f.isDeleted) return;
    final at = f.deletedAt;
    _restoreAncestors(f.parentId);
    final group = [f, ...descendants(id).where((d) => d.deletedAt == at)];
    final ids = group.map((g) => g.id).toSet();
    final now = _now();
    for (final g in group) {
      g.deletedAt = null;
      g.updatedAt = now;
    }
    for (final n in _notes) {
      if (n.deletedAt == at && ids.contains(n.parentId)) {
        n.deletedAt = null;
        n.updatedAt = now;
        _saveNoteNow(n);
      }
    }
    _saveFolders();
    _localChange();
  }

  void restoreNote(String id) {
    final n = noteById(id);
    if (n == null || !n.isDeleted) return;
    _restoreAncestors(n.parentId);
    n.deletedAt = null;
    n.updatedAt = _now();
    _saveFolders();
    _saveNoteNow(n);
    _localChange();
  }

  void deleteNoteForever(String id) {
    final files = [for (final a in noteById(id)?.attachments ?? const <Attachment>[]) a.fileName];
    _notes.removeWhere((n) => n.id == id);
    for (final f in files) {
      // Çoğaltılmış notlar aynı dosyayı paylaşabilir; başka not kullanıyorsa silme.
      if (!_attachmentInUse(f)) _enqueue(() => _repo.deleteAttachment(f));
    }
    _lastSnapshotAt.remove(id);
    _enqueue(() => _repo.deleteHistory(id));
    _pendingNoteSaves.remove(id)?.cancel();
    _enqueue(() => _repo.deleteNote(id));
    _localChange();
  }

  void deleteFolderForever(String id) {
    final ids = {id, ...descendants(id).map((d) => d.id)};
    final doomed = _notes.where((n) => ids.contains(n.parentId)).toList();
    for (final n in doomed) {
      deleteNoteForever(n.id);
    }
    _folders.removeWhere((f) => ids.contains(f.id));
    _saveFolders();
    _localChange();
  }

  void emptyTrash() {
    for (final e in trash) {
      if (e.folder != null) {
        deleteFolderForever(e.folder!.id);
      } else {
        deleteNoteForever(e.note!.id);
      }
    }
  }

  /// 30 günden eski çöp kutusu öğelerini kalıcı olarak siler.
  Future<void> purgeExpiredTrash() async {
    final limit = _now().subtract(trashRetention);
    for (final e in trash) {
      if (e.deletedAt.isBefore(limit)) {
        if (e.folder != null) {
          deleteFolderForever(e.folder!.id);
        } else {
          deleteNoteForever(e.note!.id);
        }
      }
    }
    await _queue;
  }

  /// Çöp kutusundaki bir öğenin kaç gün sonra silineceği.
  int daysLeft(DateTime deletedAt) {
    final left = deletedAt.add(trashRetention).difference(_now()).inHours / 24;
    return left.ceil().clamp(0, trashRetention.inDays).toInt();
  }

  // ---------------------------------------------------------------- eşitleme

  /// Eşitleme için her öğenin anahtarı (`f_<id>` / `n_<id>`) ve JSON metni.
  Map<String, String> syncSnapshot() => {
        for (final f in _folders) 'f_${f.id}': jsonEncode(f.toJson()),
        for (final n in _notes) 'n_${n.id}': jsonEncode(n.toJson()),
      };

  /// Drive'dan gelen bir öğeyi cihaza yazar (yerel değişiklik sayılmaz).
  void applyRemoteEntity(String key, Map<String, Object?> json) {
    if (key.startsWith('f_')) {
      final f = Folder.fromJson(json);
      final i = _folders.indexWhere((x) => x.id == f.id);
      i >= 0 ? _folders[i] = f : _folders.add(f);
      _saveFolders();
    } else if (key.startsWith('n_')) {
      final n = Note.fromJson(json);
      _pendingNoteSaves.remove(n.id)?.cancel();
      final i = _notes.indexWhere((x) => x.id == n.id);
      // Başka cihazdan gelen değişiklik bu cihazdaki hâlin üzerine yazmadan önce sakla.
      if (i >= 0) _snapshot(_notes[i], force: true);
      i >= 0 ? _notes[i] = n : _notes.add(n);
      _enqueue(() => _repo.saveNote(n));
    }
    notifyListeners();
  }

  /// Başka bir cihazda kalıcı olarak silinen öğeyi bu cihazdan da kaldırır.
  void removeLocalEntity(String key) {
    final id = key.substring(2);
    if (key.startsWith('f_')) {
      _folders.removeWhere((f) => f.id == id);
      _saveFolders();
    } else if (key.startsWith('n_')) {
      _notes.removeWhere((n) => n.id == id);
      _pendingNoteSaves.remove(id)?.cancel();
      _enqueue(() => _repo.deleteNote(id));
    }
    notifyListeners();
  }

  /// Drive'dan elle silinen öğeyi kaybetmemek için çöp kutusuna alır.
  void trashLocalEntity(String key) {
    final id = key.substring(2);
    if (key.startsWith('f_')) {
      final f = folderById(id);
      if (f != null && !f.isDeleted) trashFolder(id);
    } else if (key.startsWith('n_')) {
      final n = noteById(id);
      if (n != null && !n.isDeleted) trashNote(id);
    }
  }

  /// İki cihazda aynı anda değişen notun kaybolmaması için kopyasını oluşturur.
  Note addConflictCopy(Map<String, Object?> json) {
    final src = Note.fromJson(json);
    final now = _now();
    final copy = Note(
      id: newId(),
      title: '${src.title.trim().isEmpty ? 'Not' : src.title.trim()} (çakışma kopyası)',
      body: src.body,
      tasks: [for (final t in src.tasks) TaskItem(id: newId(), text: t.text, done: t.done)],
      parentId: src.parentId,
      createdAt: now,
      updatedAt: now,
    );
    _notes.add(copy);
    _saveNoteNow(copy);
    _localChange();
    return copy;
  }
}
