import 'dart:convert';

import '../data/models.dart';
import '../data/repository.dart';
import '../data/store.dart';
import 'markdown_export.dart';
import 'remote_store.dart';

/// Bir eşitleme turunun özeti.
class SyncReport {
  int uploaded = 0;
  int downloaded = 0;
  int deletedRemote = 0;
  int deletedLocal = 0;
  int conflicts = 0;

  /// Drive'dan elle silinip çöp kutusuna kurtarılan öğeler.
  int rescued = 0;

  /// Gönderilen / alınan ek dosyaları.
  int attachmentsUp = 0;
  int attachmentsDown = 0;
  int attachmentsDeleted = 0;

  bool get changedAnything =>
      uploaded + downloaded + deletedRemote + deletedLocal + conflicts + rescued +
          attachmentsUp + attachmentsDown >
      0;

  @override
  String toString() =>
      'yüklenen=$uploaded indirilen=$downloaded uzakta-silinen=$deletedRemote '
      'yerelde-silinen=$deletedLocal çakışma=$conflicts kurtarılan=$rescued';
}

/// Son başarılı eşitlemede her öğenin içerik özeti ve Drive'daki dosya kimliği.
class _SyncState {
  _SyncState(this.hashes, this.fileIds, this.account, [Set<String>? knownAttachments])
      : knownAttachments = knownAttachments ?? {};

  factory _SyncState.fromJson(Map<String, Object?>? j) => _SyncState(
        {...((j?['hashes'] as Map?) ?? const {}).cast<String, String>()},
        {...((j?['fileIds'] as Map?) ?? const {}).cast<String, String>()},
        j?['account'] as String?,
        {...((j?['knownAttachments'] as List?) ?? const []).cast<String>()},
      );

  /// Son eşitlemede bu cihazdaki notların kullandığı ek dosyaları. Drive'dan yalnız
  /// bunlardan artık kullanılmayanlar silinir; başka cihazın henüz notu gelmemiş
  /// yeni eki yanlışlıkla silinmez.
  final Set<String> knownAttachments;

  final Map<String, String> hashes;
  final Map<String, String> fileIds;

  /// Bu durumun ait olduğu Google hesabı (başka hesaba geçilince sıfırlanır).
  final String? account;

  void set(String key, String hash, String fileId) {
    hashes[key] = hash;
    fileIds[key] = fileId;
  }

  void remove(String key) {
    hashes.remove(key);
    fileIds.remove(key);
  }

  Map<String, Object?> toJson() =>
      {
        'version': 1,
        'account': account,
        'hashes': hashes,
        'fileIds': fileIds,
        'knownAttachments': knownAttachments.toList(),
      };
}

/// Cihazdaki verilerle Drive'daki "Karargâh" klasörünü eşitler.
///
/// Her proje/klasör (`f_<id>.json`) ve not (`n_<id>.json`) Drive'da ayrı bir dosyadır.
/// Kural (üç yönlü karşılaştırma, son eşitlemedeki hâl "ortak ata"dır):
/// - Sadece cihazda değiştiyse → Drive'a yüklenir.
/// - Sadece Drive'da değiştiyse → cihaza indirilir.
/// - İkisinde de değiştiyse → daha yeni olan kazanır; notlarda diğer sürüm
///   "çakışma kopyası" olarak saklanır, hiçbir yazı kaybolmaz.
/// - Kalıcı silmede Drive'daki dosya "silindi" işaretine dönüşür; diğer cihazlar da siler.
/// - Dosya Drive'dan elle silinirse öğe kaybolmaz: çöp kutusuna alınıp geri yüklenir.
class SyncEngine {
  SyncEngine({required this.store, required this.remote, required this.repo});

  final KarargahStore store;
  final RemoteStore remote;
  final Repository repo;

  static String fileName(String key) => '$key.json';

  static String? keyOf(String fileName) {
    final m = RegExp(r'^([fn]_[A-Za-z0-9]+)\.json$').firstMatch(fileName);
    return m?.group(1);
  }

  Future<SyncReport> run() async {
    await store.flush();
    final report = SyncReport();
    final state = _SyncState.fromJson(await repo.loadSyncState());

    final remoteByKey = <String, RemoteEntry>{};
    for (final e in await remote.list()) {
      final k = keyOf(e.name);
      if (k != null) remoteByKey[k] = e;
    }
    final local = store.syncSnapshot();

    // Klasörler notlardan önce: notun ait olduğu klasör önce gelsin.
    final keys = {...local.keys, ...remoteByKey.keys, ...state.hashes.keys}.toList()
      ..sort((a, b) => a[0] == b[0] ? a.compareTo(b) : (a[0] == 'f' ? -1 : 1));

    for (final key in keys) {
      final lContent = local[key];
      final lHash = lContent == null ? null : md5Of(lContent);
      final r = remoteByKey[key];
      final rHash = r?.md5;
      final rIsTomb = r != null && rHash == md5Of(tombstoneFor(key));
      final base = state.hashes[key];

      if (lHash == rHash) {
        lHash == null ? state.remove(key) : state.set(key, lHash, r!.id);
        continue;
      }

      if (lContent == null) {
        // Bu cihazda kalıcı olarak silinmiş.
        if (r == null) {
          state.remove(key);
        } else if (rIsTomb) {
          state.set(key, rHash!, r.id);
        } else if (rHash == base) {
          await _uploadTombstone(key, r, state, report);
        } else {
          await _pull(key, r, state, report); // başka cihazda değişmiş: geri gelir
        }
        continue;
      }

      final localChanged = lHash != base;
      if (r == null) {
        if (base == null) {
          await _upload(key, lContent, null, state, report);
        } else {
          // Dosya Drive'dan elle silinmiş: notu kaybetme, çöp kutusuna al ve geri yükle.
          store.trashLocalEntity(key);
          final content = store.syncSnapshot()[key] ?? lContent;
          await _upload(key, content, null, state, report);
          report.rescued++;
        }
        continue;
      }

      if (rIsTomb) {
        if (localChanged) {
          await _upload(key, lContent, r, state, report); // bu arada düzenlenmiş: yaşasın
        } else {
          store.removeLocalEntity(key);
          state.set(key, rHash!, r.id);
          report.deletedLocal++;
        }
        continue;
      }

      final remoteChanged = rHash != base;
      if (localChanged && !remoteChanged) {
        await _upload(key, lContent, r, state, report);
      } else if (!localChanged && remoteChanged) {
        await _pull(key, r, state, report);
      } else {
        await _resolveConflict(key, lContent, r, state, report);
      }
    }

    await repo.saveSyncState(state.toJson());

    // Ekler ve okunabilir kopyalar: biri başarısız olsa da notların eşitlemesi geçerli.
    try {
      await _syncAttachments(report, state);
      await repo.saveSyncState(state.toJson());
    } catch (_) {}
    try {
      await _syncReadable();
    } catch (_) {}
    return report;
  }

  /// Ek dosyaları değişmez: cihazda olup Drive'da olmayan yüklenir, Drive'da olup
  /// cihazda olmayan indirilir. (Silinen notun eki Drive'da kalır; yer sorunu değil.)
  Future<void> _syncAttachments(SyncReport report, _SyncState state) async {
    final wanted = <String, Attachment>{for (final a in store.allAttachments) a.fileName: a};
    final remoteList = await remote.list(folder: attachmentsFolder);
    // Hiçbir notun (çöptekiler dahil) kullanmadığı ekleri Drive'dan da sil.
    if (store.allNotesCount > 0) {
      for (final e in remoteList) {
        if (!wanted.containsKey(e.name) && state.knownAttachments.contains(e.name)) {
          try {
            await remote.delete(e.id);
            report.attachmentsDeleted++;
          } catch (_) {}
        }
      }
    }
    state.knownAttachments
      ..clear()
      ..addAll(wanted.keys);
    if (wanted.isEmpty) return;
    final remoteByName = {for (final e in remoteList) e.name: e};
    for (final entry in wanted.entries) {
      final name = entry.key;
      final r = remoteByName[name];
      final local = await repo.hasAttachment(name);
      try {
        if (local && r == null) {
          final bytes = await repo.readAttachment(name);
          if (bytes == null) continue;
          await remote.uploadBytes(name, bytes, folder: attachmentsFolder, mime: _mimeOf(entry.value.ext));
          report.attachmentsUp++;
        } else if (!local && r != null) {
          await repo.writeAttachment(name, await remote.downloadBytes(r.id));
          report.attachmentsDown++;
        }
      } catch (_) {
        // Tek bir dosya (ör. bağlantı koptu) diğerlerini durdurmasın; sonraki turda tekrar.
      }
    }
    if (report.attachmentsDown > 0) store.attachmentsChanged();
  }

  /// Her etkin not için "Okunabilir notlar" klasöründe güncel bir .md kopyası tutar.
  Future<void> _syncReadable() async {
    final remoteById = <String, RemoteEntry>{};
    for (final e in await remote.list(folder: readableFolder)) {
      final id = noteIdOfReadable(e.name);
      if (id == null) continue;
      if (remoteById.containsKey(id)) {
        await remote.delete(e.id); // aynı notun fazladan kopyası
      } else {
        remoteById[id] = e;
      }
    }
    final active = store.activeNotes;
    final activeIds = <String>{};
    for (final n in active) {
      activeIds.add(n.id);
      final content = noteToMarkdown(n, location: store.pathLabel(n.parentId));
      final name = readableFileName(n);
      final r = remoteById[n.id];
      if (r != null && r.name == name && r.md5 == md5Of(content)) continue;
      await remote.upload(name, content, existingId: r?.id, folder: readableFolder);
    }
    for (final e in remoteById.entries) {
      if (!activeIds.contains(e.key)) await remote.delete(e.value.id);
    }
  }

  static String _mimeOf(String ext) => switch (ext) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'gif' => 'image/gif',
        'webp' => 'image/webp',
        'heic' => 'image/heic',
        'pdf' => 'application/pdf',
        'm4a' || 'aac' => 'audio/mp4',
        'mp3' => 'audio/mpeg',
        'wav' => 'audio/wav',
        'ogg' || 'opus' => 'audio/ogg',
        'txt' => 'text/plain',
        'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        _ => 'application/octet-stream',
      };

  /// Kalıcı silinen öğenin Drive'daki dosyası silinmez, "silindi" işaretine dönüşür.
  /// Böylece diğer cihazlar bunun bilinçli bir silme olduğunu anlar.
  static String tombstoneFor(String key) => jsonEncode({'id': key.substring(2), 'purged': true});

  Future<void> _uploadTombstone(String key, RemoteEntry r, _SyncState state, SyncReport report) async {
    final content = tombstoneFor(key);
    final e = await remote.upload(fileName(key), content, existingId: r.id);
    state.set(key, e.md5 ?? md5Of(content), e.id);
    report.deletedRemote++;
  }

  Future<void> _upload(
    String key,
    String content,
    RemoteEntry? r,
    _SyncState state,
    SyncReport report,
  ) async {
    final e = await remote.upload(fileName(key), content, existingId: r?.id);
    state.set(key, e.md5 ?? md5Of(content), e.id);
    report.uploaded++;
  }

  Future<void> _pull(String key, RemoteEntry r, _SyncState state, SyncReport report) async {
    final content = await remote.download(r.id);
    store.applyRemoteEntity(key, (jsonDecode(content) as Map).cast<String, Object?>());
    state.set(key, md5Of(content), r.id);
    report.downloaded++;
  }

  Future<void> _resolveConflict(
    String key,
    String lContent,
    RemoteEntry r,
    _SyncState state,
    SyncReport report,
  ) async {
    final rContent = await remote.download(r.id);
    final localJson = (jsonDecode(lContent) as Map).cast<String, Object?>();
    final remoteJson = (jsonDecode(rContent) as Map).cast<String, Object?>();
    final lTime = DateTime.tryParse('${localJson['updatedAt']}') ?? DateTime(2000);
    final rTime = DateTime.tryParse('${remoteJson['updatedAt']}') ?? DateTime(2000);
    final remoteWins = rTime.isAfter(lTime);

    final winner = remoteWins ? remoteJson : localJson;
    final loser = remoteWins ? localJson : remoteJson;
    if (key.startsWith('n_') && loser['deletedAt'] == null && !_sameNoteContent(winner, loser)) {
      store.addConflictCopy(loser);
      report.conflicts++;
    }

    if (remoteWins) {
      store.applyRemoteEntity(key, remoteJson);
      state.set(key, md5Of(rContent), r.id);
      report.downloaded++;
    } else {
      final e = await remote.upload(fileName(key), lContent, existingId: r.id);
      state.set(key, e.md5 ?? md5Of(lContent), e.id);
      report.uploaded++;
    }
  }

  static bool _sameNoteContent(Map<String, Object?> a, Map<String, Object?> b) =>
      a['title'] == b['title'] &&
      a['body'] == b['body'] &&
      jsonEncode(_taskTexts(a)) == jsonEncode(_taskTexts(b)) &&
      jsonEncode(_attachmentIds(a)) == jsonEncode(_attachmentIds(b));

  static List<String> _attachmentIds(Map<String, Object?> j) => [
        for (final x in (j['attachments'] as List? ?? const []))
          if (x is Map) '${x['id']}',
      ];

  static List<String> _taskTexts(Map<String, Object?> j) => [
        for (final t in (j['tasks'] as List? ?? const []))
          if (t is Map) '${t['text']}|${t['done']}',
      ];
}
