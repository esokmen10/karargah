import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Drive'daki bir dosya (içeriği indirilmeden bilinenler).
class RemoteEntry {
  RemoteEntry({required this.id, required this.name, this.md5});

  final String id;
  final String name;

  /// Dosya içeriğinin md5 özeti; içerik değişmiş mi diye indirmeden anlamaya yarar.
  final String? md5;
}

/// Eşitlemenin kullandığı uzak depo. Gerçeği Google Drive'daki "Karargâh" klasörü,
/// testlerde [MemoryRemoteStore].
abstract class RemoteStore {
  /// Ana klasördeki dosyalar; [folder] verilirse o alt klasördekiler
  /// ([attachmentsFolder] ya da [readableFolder]).
  Future<List<RemoteEntry>> list({String? folder});
  Future<String> download(String fileId);
  Future<List<int>> downloadBytes(String fileId);
  Future<RemoteEntry> upload(String name, String content, {String? existingId, String? folder});
  Future<RemoteEntry> uploadBytes(
    String name,
    List<int> bytes, {
    String? existingId,
    String? folder,
    String mime = 'application/octet-stream',
  });
  Future<void> delete(String fileId);

  /// Karargâh'ın Drive'da kapladığı alan ve Drive'ın genel doluluğu.
  Future<DriveUsage> usage();
}

class DriveUsage {
  const DriveUsage({
    required this.notesBytes,
    required this.noteFiles,
    required this.attachmentsBytes,
    required this.attachmentFiles,
    required this.readableBytes,
    this.driveUsed,
    this.driveLimit,
  });

  final int notesBytes;
  final int noteFiles;
  final int attachmentsBytes;
  final int attachmentFiles;
  final int readableBytes;

  /// Google hesabının tamamında kullanılan / toplam alan (bilinmiyorsa null).
  final int? driveUsed;
  final int? driveLimit;

  int get totalBytes => notesBytes + attachmentsBytes + readableBytes;
}

/// Alt klasörler: ek dosyaları ve notların okunabilir (.md) kopyaları.
const attachmentsFolder = 'Ekler';
const readableFolder = 'Okunabilir notlar';

String md5OfBytes(List<int> bytes) => md5.convert(bytes).toString();

String md5Of(String content) => md5.convert(utf8.encode(content)).toString();

/// Bellekte çalışan sahte Drive (testler için). Birden fazla "cihaz" aynı örneği paylaşabilir.
class MemoryRemoteStore implements RemoteStore {
  /// Ana klasördeki JSON dosyaları.
  final Map<String, ({String name, String content})> files = {};

  /// Alt klasörlerdeki dosyalar: kimlik → (klasör, ad, bayt).
  final Map<String, ({String folder, String name, List<int> bytes})> subFiles = {};
  int _seq = 0;
  int uploads = 0;
  int downloads = 0;

  /// Alt klasör (ek, .md) işlemleri ayrı sayılır.
  int subUploads = 0;
  int subDownloads = 0;

  @override
  Future<List<RemoteEntry>> list({String? folder}) async => folder == null
      ? [
          for (final e in files.entries)
            RemoteEntry(id: e.key, name: e.value.name, md5: md5Of(e.value.content)),
        ]
      : [
          for (final e in subFiles.entries)
            if (e.value.folder == folder)
              RemoteEntry(id: e.key, name: e.value.name, md5: md5OfBytes(e.value.bytes)),
        ];

  @override
  Future<String> download(String fileId) async {
    downloads++;
    final f = files[fileId];
    if (f != null) return f.content;
    final s = subFiles[fileId];
    if (s != null) return utf8.decode(s.bytes);
    throw StateError('Dosya yok: $fileId');
  }

  @override
  Future<List<int>> downloadBytes(String fileId) async {
    subDownloads++;
    final s = subFiles[fileId];
    if (s != null) return s.bytes;
    final f = files[fileId];
    if (f != null) return utf8.encode(f.content);
    throw StateError('Dosya yok: $fileId');
  }

  @override
  Future<RemoteEntry> upload(String name, String content, {String? existingId, String? folder}) async {
    if (folder != null) {
      return uploadBytes(name, utf8.encode(content), existingId: existingId, folder: folder);
    }
    uploads++;
    final id = existingId != null && files.containsKey(existingId) ? existingId : 'r${++_seq}';
    files[id] = (name: name, content: content);
    return RemoteEntry(id: id, name: name, md5: md5Of(content));
  }

  @override
  Future<RemoteEntry> uploadBytes(
    String name,
    List<int> bytes, {
    String? existingId,
    String? folder,
    String mime = 'application/octet-stream',
  }) async {
    subUploads++;
    final id = existingId != null && subFiles.containsKey(existingId) ? existingId : 'r${++_seq}';
    subFiles[id] = (folder: folder ?? '', name: name, bytes: [...bytes]);
    return RemoteEntry(id: id, name: name, md5: md5OfBytes(bytes));
  }

  @override
  Future<void> delete(String fileId) async {
    files.remove(fileId);
    subFiles.remove(fileId);
  }

  String? contentByName(String name) {
    for (final f in files.values) {
      if (f.name == name) return f.content;
    }
    return null;
  }

  @override
  Future<DriveUsage> usage() async {
    int sum(Iterable<List<int>> xs) => xs.fold(0, (a, b) => a + b.length);
    int sub(String f) => sum(subFiles.values.where((e) => e.folder == f).map((e) => e.bytes));
    return DriveUsage(
      notesBytes: files.values.fold(0, (a, f) => a + utf8.encode(f.content).length),
      noteFiles: files.length,
      attachmentsBytes: sub(attachmentsFolder),
      attachmentFiles: subFiles.values.where((e) => e.folder == attachmentsFolder).length,
      readableBytes: sub(readableFolder),
    );
  }

  /// Bir alt klasördeki dosya adları (testler için).
  List<String> namesIn(String folder) =>
      [for (final f in subFiles.values) if (f.folder == folder) f.name]..sort();
}
