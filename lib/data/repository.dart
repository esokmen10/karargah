import 'dart:convert';
import 'dart:io';

import 'models.dart';

/// Diskten okunan tüm veri.
class Snapshot {
  Snapshot({required this.folders, required this.notes, this.settings});

  final List<Folder> folders;
  final List<Note> notes;
  final Map<String, Object?>? settings;
}

/// Verinin nereye kaydedildiğini soyutlar. Faz 2'de Drive eşitlemesi buraya eklenecek.
abstract class Repository {
  Future<Snapshot> load();
  Future<void> saveFolders(List<Folder> folders);
  Future<void> saveNote(Note note);
  Future<void> deleteNote(String id);
  Future<void> saveSettings(Map<String, Object?> settings);
  Future<Map<String, Object?>?> loadSyncState();
  Future<void> saveSyncState(Map<String, Object?> state);
  Future<List<Map<String, Object?>>> loadHistory(String noteId);
  Future<void> saveHistory(String noteId, List<Map<String, Object?>> versions);
  Future<void> deleteHistory(String noteId);

  // Ek dosyaları (fotoğraf, PDF, ses...). Ad: Attachment.fileName
  Future<bool> hasAttachment(String fileName);
  Future<List<int>?> readAttachment(String fileName);
  Future<void> writeAttachment(String fileName, List<int> bytes);

  /// Cihazdaki bir dosyayı ek olarak kopyalar; boyutunu döndürür.
  Future<int> importAttachment(String fileName, String sourcePath);
  Future<void> deleteAttachment(String fileName);

  /// Cihazdaki tüm ek dosyalarının adları.
  Future<List<String>> listAttachments();

  /// Ekin cihazdaki yolu (açmak için). Bellekte çalışırken null.
  String? attachmentPath(String fileName);
}

/// Testler ve geçici kullanım için bellekte tutar.
class MemoryRepository implements Repository {
  final List<Map<String, Object?>> folders = [];
  final Map<String, Map<String, Object?>> notes = {};
  Map<String, Object?>? settings;

  @override
  Future<Snapshot> load() async => Snapshot(
        folders: folders.map(Folder.fromJson).toList(),
        notes: notes.values.map(Note.fromJson).toList(),
        settings: settings,
      );

  @override
  Future<void> saveFolders(List<Folder> list) async {
    folders
      ..clear()
      ..addAll(list.map((f) => f.toJson()));
  }

  @override
  Future<void> saveNote(Note note) async => notes[note.id] = note.toJson();

  @override
  Future<void> deleteNote(String id) async => notes.remove(id);

  @override
  Future<void> saveSettings(Map<String, Object?> s) async => settings = s;

  Map<String, Object?>? syncState;

  @override
  Future<Map<String, Object?>?> loadSyncState() async => syncState;

  @override
  Future<void> saveSyncState(Map<String, Object?> s) async => syncState = s;

  final Map<String, List<Map<String, Object?>>> history = {};

  @override
  Future<List<Map<String, Object?>>> loadHistory(String noteId) async => [...?history[noteId]];

  @override
  Future<void> saveHistory(String noteId, List<Map<String, Object?>> v) async =>
      history[noteId] = [...v];

  @override
  Future<void> deleteHistory(String noteId) async => history.remove(noteId);

  final Map<String, List<int>> attachments = {};

  @override
  Future<bool> hasAttachment(String fileName) async => attachments.containsKey(fileName);

  @override
  Future<List<int>?> readAttachment(String fileName) async => attachments[fileName];

  @override
  Future<void> writeAttachment(String fileName, List<int> bytes) async => attachments[fileName] = bytes;

  @override
  Future<int> importAttachment(String fileName, String sourcePath) async {
    final bytes = await File(sourcePath).readAsBytes();
    attachments[fileName] = bytes;
    return bytes.length;
  }

  @override
  Future<void> deleteAttachment(String fileName) async => attachments.remove(fileName);

  @override
  Future<List<String>> listAttachments() async => attachments.keys.toList();

  @override
  String? attachmentPath(String fileName) => null;
}

/// Cihazda bir klasöre JSON dosyaları olarak kaydeder:
///   yapi.json      – projeler, kitaplıklar, klasörler
///   `notlar/<id>.json` – her not ayrı dosya
///   ayarlar.json   – tema ve dil
///   esitleme.json  – Drive ile son eşitleme durumu
///   `gecmis/<id>.json` – notların eski sürümleri (eşitlenmez)
///   `ekler/<id>.<uzantı>` – nota eklenen dosyalar
class FileRepository implements Repository {
  FileRepository(this.root);

  final Directory root;

  File get _foldersFile => File('${root.path}/yapi.json');
  File get _settingsFile => File('${root.path}/ayarlar.json');
  File get _syncFile => File('${root.path}/esitleme.json');
  Directory get _notesDir => Directory('${root.path}/notlar');
  File _noteFile(String id) => File('${_notesDir.path}/$id.json');
  File _historyFile(String id) => File('${root.path}/gecmis/$id.json');
  File _attachmentFile(String name) => File('${root.path}/ekler/$name');

  static const _encoder = JsonEncoder.withIndent('  ');

  Future<Object?> _readJson(File f) async {
    try {
      if (!await f.exists()) return null;
      return jsonDecode(await f.readAsString());
    } catch (_) {
      return null; // Bozuk dosya uygulamayı çökertmesin.
    }
  }

  /// Önce geçici dosyaya yazıp sonra adını değiştirir; yarım yazılmış dosya kalmaz.
  Future<void> _writeJson(File f, Object data) async {
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(_encoder.convert(data), flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<Snapshot> load() async {
    await root.create(recursive: true);
    final folders = <Folder>[];
    final raw = await _readJson(_foldersFile);
    if (raw is List) {
      for (final m in raw.whereType<Map>()) {
        folders.add(Folder.fromJson(m.cast<String, Object?>()));
      }
    }
    final notes = <Note>[];
    if (await _notesDir.exists()) {
      await for (final e in _notesDir.list()) {
        if (e is File && e.path.endsWith('.json')) {
          final j = await _readJson(e);
          if (j is Map) notes.add(Note.fromJson(j.cast<String, Object?>()));
        }
      }
    }
    final s = await _readJson(_settingsFile);
    return Snapshot(
      folders: folders,
      notes: notes,
      settings: s is Map ? s.cast<String, Object?>() : null,
    );
  }

  @override
  Future<void> saveFolders(List<Folder> list) =>
      _writeJson(_foldersFile, list.map((f) => f.toJson()).toList());

  @override
  Future<void> saveNote(Note note) => _writeJson(_noteFile(note.id), note.toJson());

  @override
  Future<void> deleteNote(String id) async {
    final f = _noteFile(id);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> saveSettings(Map<String, Object?> s) => _writeJson(_settingsFile, s);

  @override
  Future<Map<String, Object?>?> loadSyncState() async {
    final j = await _readJson(_syncFile);
    return j is Map ? j.cast<String, Object?>() : null;
  }

  @override
  Future<void> saveSyncState(Map<String, Object?> s) => _writeJson(_syncFile, s);

  @override
  Future<List<Map<String, Object?>>> loadHistory(String noteId) async {
    final j = await _readJson(_historyFile(noteId));
    if (j is! List) return [];
    return [for (final m in j.whereType<Map>()) m.cast<String, Object?>()];
  }

  @override
  Future<void> saveHistory(String noteId, List<Map<String, Object?>> v) =>
      _writeJson(_historyFile(noteId), v);

  @override
  Future<void> deleteHistory(String noteId) async {
    final f = _historyFile(noteId);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<bool> hasAttachment(String fileName) => _attachmentFile(fileName).exists();

  @override
  Future<List<int>?> readAttachment(String fileName) async {
    final f = _attachmentFile(fileName);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> writeAttachment(String fileName, List<int> bytes) async {
    final f = _attachmentFile(fileName);
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<int> importAttachment(String fileName, String sourcePath) async {
    final f = _attachmentFile(fileName);
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await File(sourcePath).copy(tmp.path);
    await tmp.rename(f.path);
    return f.length();
  }

  @override
  Future<void> deleteAttachment(String fileName) async {
    final f = _attachmentFile(fileName);
    if (await f.exists()) await f.delete();
  }

  @override
  String? attachmentPath(String fileName) => _attachmentFile(fileName).path;

  @override
  Future<List<String>> listAttachments() async {
    final dir = Directory('${root.path}/ekler');
    if (!await dir.exists()) return const [];
    return [
      await for (final e in dir.list())
        if (e is File && !e.path.endsWith('.tmp')) e.uri.pathSegments.last,
    ];
  }
}
