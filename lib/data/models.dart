/// Karargâh'ın veri modelleri.
///
/// Düzen: Kitaplık › Klasör › Alt klasör (sınırsız) › Not.
/// (Kodda en üst seviyenin adı hâlâ `project`; ekranda "Kitaplık" yazar.)
library;

import 'dart:math';

enum NodeKind { project, folder }

/// Eski sürümlerdeki ara "library" katmanı artık sıradan klasördür.
NodeKind _kindFrom(String s) => NodeKind.values.firstWhere(
      (k) => k.name == s,
      orElse: () => NodeKind.folder,
    );

final _rand = Random.secure();

/// Kısa, çakışması çok düşük ihtimalli kimlik üretir.
String newId() {
  final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final r = List.generate(6, (_) => _rand.nextInt(36).toRadixString(36)).join();
  return '$t$r';
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// "2026-12-04" — günü saat dilimi karışmadan saklamak için.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Proje, kitaplık veya klasör.
class Folder {
  Folder({
    required this.id,
    required this.kind,
    required this.name,
    this.parentId,
    this.colorIndex = 0,
    this.locked = false,
    required this.createdAt,
    DateTime? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  final String id;
  final NodeKind kind;
  String name;

  /// Projeler için `null`.
  String? parentId;

  /// Sadece projelerde kullanılır (renk listesinden sıra).
  int colorIndex;

  /// Kilitli: içi parmak izi / şifre ile açılır.
  bool locked;
  final DateTime createdAt;

  /// Son değişiklik zamanı (eşitlemede hangi sürümün yeni olduğunu belirler).
  DateTime updatedAt;
  DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'name': name,
        'parentId': parentId,
        'colorIndex': colorIndex,
        if (locked) 'locked': true,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };

  factory Folder.fromJson(Map<String, Object?> j) => Folder(
        id: j['id'] as String,
        kind: _kindFrom(j['kind'] as String? ?? 'folder'),
        name: j['name'] as String? ?? '',
        parentId: j['parentId'] as String?,
        colorIndex: (j['colorIndex'] as num?)?.toInt() ?? 0,
        locked: j['locked'] as bool? ?? false,
        createdAt: _date(j['createdAt']) ?? DateTime.now(),
        updatedAt: _date(j['updatedAt']),
        deletedAt: _date(j['deletedAt']),
      );
}

/// Bir notun içindeki yapılacak maddesi.
class TaskItem {
  TaskItem({required this.id, required this.text, this.done = false, this.due});

  final String id;
  String text;
  bool done;

  /// Son tarih (sadece gün; saat yok).
  DateTime? due;

  Map<String, Object?> toJson() => {
        'id': id,
        'text': text,
        'done': done,
        if (due != null) 'due': dayKey(due!),
      };

  factory TaskItem.fromJson(Map<String, Object?> j) => TaskItem(
        id: j['id'] as String? ?? newId(),
        text: j['text'] as String? ?? '',
        done: j['done'] as bool? ?? false,
        due: j['due'] is String ? DateTime.tryParse(j['due'] as String) : null,
      );
}

/// Nota eklenmiş dosya (fotoğraf, PDF, ses, belge...). Dosyanın kendisi cihazda
/// `ekler/<id>.<uzantı>` olarak, Drive'da "Karargâh/Ekler" klasöründe durur.
class Attachment {
  Attachment({
    required this.id,
    required this.name,
    required this.ext,
    required this.size,
    required this.createdAt,
  });

  final String id;

  /// Kullanıcının gördüğü ad (ör. "fatura.pdf").
  final String name;

  /// Küçük harf uzantı, noktasız ("pdf", "jpg"); yoksa boş.
  final String ext;
  final int size;
  final DateTime createdAt;

  /// Cihazda ve Drive'da saklandığı dosya adı.
  String get fileName => ext.isEmpty ? id : '$id.$ext';

  AttachmentKind get kind => kindOfExt(ext);

  static AttachmentKind kindOfExt(String ext) {
    const images = {'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'heif', 'bmp'};
    const audio = {'m4a', 'aac', 'mp3', 'wav', 'ogg', 'opus', 'flac'};
    if (images.contains(ext)) return AttachmentKind.image;
    if (audio.contains(ext)) return AttachmentKind.audio;
    if (ext == 'pdf') return AttachmentKind.pdf;
    return AttachmentKind.file;
  }

  /// "Belge.PDF" → "pdf"; uzantı yoksa ya da tuhafsa boş.
  static String extOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    final e = name.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{1,8}$').hasMatch(e) ? e : '';
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'ext': ext,
        'size': size,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory Attachment.fromJson(Map<String, Object?> j) => Attachment(
        id: j['id'] as String? ?? newId(),
        name: j['name'] as String? ?? '',
        ext: j['ext'] as String? ?? '',
        size: (j['size'] as num?)?.toInt() ?? 0,
        createdAt: _date(j['createdAt']) ?? DateTime.now(),
      );
}

enum AttachmentKind { image, pdf, audio, file }

class Note {
  Note({
    required this.id,
    this.title = '',
    this.body = '',
    List<TaskItem>? tasks,
    List<Attachment>? attachments,
    this.parentId,
    this.pinned = false,
    this.archived = false,
    this.order,
    this.align = 'left',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  })  : tasks = tasks ?? [],
        attachments = attachments ?? [];

  final String id;
  String title;
  String body;
  final List<TaskItem> tasks;
  final List<Attachment> attachments;

  /// Bulunduğu proje/kitaplık/klasör. `null` = konumsuz not.
  String? parentId;
  bool pinned;

  /// Arşivde: listelerde görünmez ama silinmez.
  bool archived;

  /// Elle sıralamadaki yeri (küçük olan önce). Hiç sıralanmadıysa null.
  double? order;

  /// Metin hizası: left, center, right, justify.
  String align;
  final DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  int get doneCount => tasks.where((t) => t.done).length;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        // Eki olmayan notların dosyası eski sürümlerle birebir aynı kalsın.
        if (attachments.isNotEmpty) 'attachments': attachments.map((a) => a.toJson()).toList(),
        'parentId': parentId,
        'pinned': pinned,
        if (archived) 'archived': true,
        if (order != null) 'order': order,
        if (align != 'left') 'align': align,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };

  factory Note.fromJson(Map<String, Object?> j) => Note(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        tasks: ((j['tasks'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => TaskItem.fromJson(m.cast<String, Object?>()))
            .toList(),
        attachments: ((j['attachments'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => Attachment.fromJson(m.cast<String, Object?>()))
            .toList(),
        parentId: j['parentId'] as String?,
        pinned: j['pinned'] as bool? ?? false,
        archived: j['archived'] as bool? ?? false,
        order: (j['order'] as num?)?.toDouble(),
        align: const {'center', 'right', 'justify'}.contains(j['align']) ? j['align'] as String : 'left',
        createdAt: _date(j['createdAt']) ?? DateTime.now(),
        updatedAt: _date(j['updatedAt']) ?? DateTime.now(),
        deletedAt: _date(j['deletedAt']),
      );
}

/// Bir notun eski bir hâli (sürüm geçmişi). Sadece cihazda saklanır.
class NoteVersion {
  NoteVersion({required this.at, required this.title, required this.body, required this.tasks});

  /// Bu hâlin son düzenlendiği zaman.
  final DateTime at;
  final String title;
  final String body;
  final List<({String text, bool done})> tasks;

  factory NoteVersion.of(Note n) => NoteVersion(
        at: n.updatedAt,
        title: n.title,
        body: n.body,
        tasks: [for (final t in n.tasks) (text: t.text, done: t.done)],
      );

  bool sameContentAs(NoteVersion o) =>
      title == o.title &&
      body == o.body &&
      tasks.length == o.tasks.length &&
      List.generate(tasks.length, (i) => tasks[i] == o.tasks[i]).every((x) => x);

  Map<String, Object?> toJson() => {
        'at': at.toUtc().toIso8601String(),
        'title': title,
        'body': body,
        'tasks': [for (final t in tasks) {'text': t.text, 'done': t.done}],
      };

  factory NoteVersion.fromJson(Map<String, Object?> j) => NoteVersion(
        at: _date(j['at']) ?? DateTime.now(),
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        tasks: [
          for (final t in (j['tasks'] as List? ?? const []))
            if (t is Map) (text: '${t['text'] ?? ''}', done: t['done'] == true),
        ],
      );
}
