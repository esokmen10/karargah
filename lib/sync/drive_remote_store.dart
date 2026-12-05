import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show BytesBuilder;

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import 'remote_store.dart';

/// Google Drive'daki "Karargâh" klasörünü [RemoteStore] olarak kullanır.
///
/// Sadece `drive.file` izniyle çalışır: uygulama yalnızca kendi oluşturduğu
/// dosyaları görebilir, kullanıcının Drive'ındaki diğer dosyalara erişemez.
class DriveRemoteStore implements RemoteStore {
  DriveRemoteStore(http.Client authClient, {this.folderName = 'Karargâh'})
      : _api = drive.DriveApi(authClient);

  final drive.DriveApi _api;
  final String folderName;
  String? _folderId;
  final Map<String, String> _subIds = {};

  static const _folderMime = 'application/vnd.google-apps.folder';

  /// Uygulama klasörünü bulur, yoksa oluşturur. Klasör adıyla değil, oluşturulurken
  /// verilen gizli etiketle bulunur; bu yüzden taşınsa ya da adı değişse de bulunur.
  Future<String> _folder() async {
    final cached = _folderId;
    if (cached != null) return cached;
    var found = await _api.files.list(
      q: "mimeType='$_folderMime' and appProperties has { key='karargah' and value='kok' } "
          'and trashed=false',
      spaces: 'drive',
      orderBy: 'createdTime',
      $fields: 'files(id,name)',
    );
    if (found.files == null || found.files!.isEmpty) {
      // Eski sürümlerle uyum: etiketsiz klasörü adından bul.
      final escaped = folderName.replaceAll("'", r"\'");
      found = await _api.files.list(
        q: "mimeType='$_folderMime' and name='$escaped' and trashed=false",
        spaces: 'drive',
        $fields: 'files(id,name)',
      );
    }
    final existing = found.files;
    if (existing != null && existing.isNotEmpty && existing.first.id != null) {
      return _folderId = existing.first.id!;
    }
    final created = await _api.files.create(
      drive.File()
        ..name = folderName
        ..mimeType = _folderMime
        ..appProperties = {'karargah': 'kok'},
      $fields: 'id',
    );
    return _folderId = created.id!;
  }

  /// "Karargâh" içindeki alt klasörü (Ekler, Okunabilir notlar) bulur ya da oluşturur.
  Future<String> _subFolder(String name) async {
    final cached = _subIds[name];
    if (cached != null) return cached;
    final root = await _folder();
    final tag = name == attachmentsFolder ? 'ekler' : 'okunabilir';
    final found = await _api.files.list(
      q: "mimeType='$_folderMime' and '$root' in parents and trashed=false and "
          "appProperties has { key='karargah' and value='$tag' }",
      spaces: 'drive',
      $fields: 'files(id)',
    );
    final existing = found.files;
    if (existing != null && existing.isNotEmpty && existing.first.id != null) {
      return _subIds[name] = existing.first.id!;
    }
    final created = await _api.files.create(
      drive.File()
        ..name = name
        ..mimeType = _folderMime
        ..parents = [root]
        ..appProperties = {'karargah': tag},
      $fields: 'id',
    );
    return _subIds[name] = created.id!;
  }

  Future<String> _target(String? sub) => sub == null ? _folder() : _subFolder(sub);

  @override
  Future<List<RemoteEntry>> list({String? folder}) async {
    final parent = await _target(folder);
    return _listIn(parent);
  }

  @override
  Future<DriveUsage> usage() async {
    Future<(int, int)> sizeOf(String folder) async {
      var bytes = 0, count = 0;
      String? pageToken;
      do {
        final page = await _api.files.list(
          q: "'$folder' in parents and trashed=false and mimeType!='$_folderMime'",
          spaces: 'drive',
          pageSize: 1000,
          pageToken: pageToken,
          $fields: 'nextPageToken, files(size)',
        );
        for (final f in page.files ?? const <drive.File>[]) {
          bytes += int.tryParse(f.size ?? '') ?? 0;
          count++;
        }
        pageToken = page.nextPageToken;
      } while (pageToken != null);
      return (bytes, count);
    }

    final notes = await sizeOf(await _folder());
    final att = await sizeOf(await _subFolder(attachmentsFolder));
    final readable = await sizeOf(await _subFolder(readableFolder));
    int? used, limit;
    try {
      final about = await _api.about.get($fields: 'storageQuota');
      used = int.tryParse(about.storageQuota?.usage ?? '');
      limit = int.tryParse(about.storageQuota?.limit ?? '');
    } catch (_) {}
    return DriveUsage(
      notesBytes: notes.$1,
      noteFiles: notes.$2,
      attachmentsBytes: att.$1,
      attachmentFiles: att.$2,
      readableBytes: readable.$1,
      driveUsed: used,
      driveLimit: limit,
    );
  }

  Future<List<RemoteEntry>> _listIn(String folder) async {
    final out = <RemoteEntry>[];
    String? pageToken;
    do {
      final page = await _api.files.list(
        q: "'$folder' in parents and trashed=false",
        spaces: 'drive',
        pageSize: 1000,
        pageToken: pageToken,
        $fields: 'nextPageToken, files(id,name,md5Checksum)',
      );
      for (final f in page.files ?? const <drive.File>[]) {
        if (f.id != null && f.name != null) {
          out.add(RemoteEntry(id: f.id!, name: f.name!, md5: f.md5Checksum));
        }
      }
      pageToken = page.nextPageToken;
    } while (pageToken != null);
    return out;
  }

  @override
  Future<String> download(String fileId) async => utf8.decode(await downloadBytes(fileId));

  @override
  Future<List<int>> downloadBytes(String fileId) async {
    final media = await _api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in media.stream) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  @override
  Future<RemoteEntry> upload(String name, String content, {String? existingId, String? folder}) =>
      uploadBytes(
        name,
        utf8.encode(content),
        existingId: existingId,
        folder: folder,
        mime: folder == null ? 'application/json' : 'text/markdown',
      );

  @override
  Future<RemoteEntry> uploadBytes(
    String name,
    List<int> bytes, {
    String? existingId,
    String? folder,
    String mime = 'application/octet-stream',
  }) async {
    final media = drive.Media(Stream.value(bytes), bytes.length, contentType: mime);
    final drive.File result;
    if (existingId != null) {
      result = await _api.files.update(
        drive.File()..name = name,
        existingId,
        uploadMedia: media,
        $fields: 'id,name,md5Checksum',
      );
    } else {
      final parent = await _target(folder);
      result = await _api.files.create(
        drive.File()
          ..name = name
          ..parents = [parent]
          ..mimeType = mime,
        uploadMedia: media,
        $fields: 'id,name,md5Checksum',
      );
    }
    return RemoteEntry(id: result.id!, name: result.name ?? name, md5: result.md5Checksum);
  }

  /// Eşitleme artık dosya silmiyor (kalıcı silmede "silindi" işareti yazılır);
  /// yine de arayüzün gereği olarak duruyor.
  @override
  Future<void> delete(String fileId) => _api.files.delete(fileId);
}
