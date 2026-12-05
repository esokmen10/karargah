import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:desktop_drop/desktop_drop.dart' show DropTarget;
import 'package:file_picker/file_picker.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams;
import 'package:url_launcher/url_launcher.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/karargah_colors.dart';
import '../common/context_menu.dart';

bool get _isAndroid => Platform.isAndroid;

/// Not ekranındaki "Ekle" düğmesi: dosya, fotoğraf, tarama, ses.
class AttachButton extends StatelessWidget {
  const AttachButton({super.key, required this.store, required this.noteId});

  final KarargahStore store;
  final String noteId;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    return PopupMenuButton<String>(
      tooltip: l.attachAdd,
      icon: Icon(Icons.attach_file, size: 20, color: c.textMuted),
      onSelected: (v) => _run(context, v),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'file',
          child: ListTile(leading: const Icon(Icons.insert_drive_file_outlined), title: Text(l.attachFile)),
        ),
        if (_isAndroid)
          PopupMenuItem(
            value: 'camera',
            child: ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(l.attachCamera)),
          ),
        if (_isAndroid)
          PopupMenuItem(
            value: 'scan',
            child: ListTile(leading: const Icon(Icons.document_scanner_outlined), title: Text(l.attachScan)),
          ),
        PopupMenuItem(
          value: 'audio',
          child: ListTile(leading: const Icon(Icons.mic_none), title: Text(l.attachAudio)),
        ),
      ],
    );
  }

  Future<void> _run(BuildContext context, String v) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      switch (v) {
        case 'file':
          // macOS'ta uygulama "kum havuzu" dışında çalışıyor; eklentinin kum havuzu
          // izin denetimi bu durumda yanlışlıkla seçimi engelliyordu.
          if (Platform.isMacOS) await FilePickerPlatform.instance.skipEntitlementsChecks();
          final files = await FilePicker.pickFiles();
          for (final PlatformFile f in files) {
            final path = f.path;
            if (path != null) {
              await store.addAttachmentFile(noteId, path, name: f.name);
            } else {
              await store.addAttachmentBytes(noteId, f.name, await f.readAsBytes());
            }
          }
        case 'camera':
          final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85);
          if (x != null) await store.addAttachmentFile(noteId, x.path, name: _stamp('Foto', 'jpg'));
        case 'scan':
          final scanner = DocumentScanner(
            options: DocumentScannerOptions(
              documentFormats: const {DocumentFormat.pdf},
              mode: ScannerMode.full,
              isGalleryImport: true,
              pageLimit: 50,
            ),
          );
          try {
            final res = await scanner.scanDocument();
            final pdf = res.pdf?.uri;
            if (pdf != null) {
              final path = pdf.startsWith('file://') ? Uri.parse(pdf).toFilePath() : pdf;
              await store.addAttachmentFile(noteId, path, name: _stamp('Tarama', 'pdf'));
            }
          } finally {
            await scanner.close();
          }
        case 'audio':
          if (!context.mounted) return;
          final path = await showModalBottomSheet<String>(
            context: context,
            isDismissible: false,
            builder: (_) => const _RecorderSheet(),
          );
          if (path != null) {
            final ext = path.toLowerCase().endsWith('.wav') ? 'wav' : 'm4a';
            await store.addAttachmentFile(noteId, path, name: _stamp('Ses kaydı', ext));
          }
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: Text('${l.attachFailed}\n${_short(e)}'),
      ));
    }
  }
}

/// Hatanın kısa açıklaması (sorunu bulabilmek için ekranda gösterilir).
String _short(Object e) {
  final t = e.toString().replaceAll('\n', ' ');
  return t.length > 160 ? '${t.substring(0, 160)}…' : t;
}

String _stamp(String prefix, String ext) {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '$prefix ${n.year}-${two(n.month)}-${two(n.day)} ${two(n.hour)}.${two(n.minute)}.$ext';
}

/// Ses kaydı penceresi: kaydı başlatır, süreyi gösterir, bitince dosya yolunu döndürür.
class _RecorderSheet extends StatefulWidget {
  const _RecorderSheet();

  @override
  State<_RecorderSheet> createState() => _RecorderSheetState();
}

class _RecorderSheetState extends State<_RecorderSheet> {
  final _rec = AudioRecorder();
  final _watch = Stopwatch();
  Timer? _tick;
  String? _error;
  String? _detail;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      if (!await _rec.hasPermission()) {
        setState(() => _error = 'izin');
        return;
      }
      final dir = await Directory.systemTemp.createTemp('karargah-ses');
      try {
        await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: '${dir.path}/kayit.m4a');
      } catch (_) {
        // Bazı cihazlarda AAC kodlayıcı açılamıyor; o zaman WAV olarak kaydet.
        await _rec.start(const RecordConfig(encoder: AudioEncoder.wav), path: '${dir.path}/kayit.wav');
      }
      _watch.start();
      _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
      setState(() => _started = true);
    } catch (e) {
      setState(() {
        _error = 'hata';
        _detail = _short(e);
      });
    }
  }

  Future<void> _finish(bool keep) async {
    _tick?.cancel();
    _watch.stop();
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pop(keep ? path : null);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _rec.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final e = _watch.elapsed;
    final time = '${e.inMinutes.toString().padLeft(2, '0')}:${(e.inSeconds % 60).toString().padLeft(2, '0')}';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mic, size: 40, color: _error == null ? c.accent : c.textMuted),
            const SizedBox(height: 12),
            Text(
              _error == 'izin'
                  ? l.attachMicDenied
                  : _error != null
                      ? l.attachFailed
                      : (_started ? time : '…'),
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            if (_detail != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _detail!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: c.textMuted),
                ),
              ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(onPressed: () => _finish(false), child: Text(l.cancel)),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _started ? () => _finish(true) : null,
                  icon: const Icon(Icons.stop),
                  label: Text(l.attachStopSave),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Notun altındaki ekler bölümü.
class AttachmentsSection extends StatelessWidget {
  const AttachmentsSection({super.key, required this.store, required this.note});

  final KarargahStore store;
  final Note note;

  @override
  Widget build(BuildContext context) {
    if (note.attachments.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final images = note.attachments.where((a) => a.kind == AttachmentKind.image).toList();
    final others = note.attachments.where((a) => a.kind != AttachmentKind.image).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${l.attachHeader} · ${note.attachments.length}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: c.textMuted,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
          ),
          const SizedBox(height: 8),
          if (images.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final a in images) _ImageThumb(store: store, note: note, a: a)],
            ),
          if (images.isNotEmpty && others.isNotEmpty) const SizedBox(height: 8),
          for (final a in others)
            a.kind == AttachmentKind.audio
                ? _AudioTile(store: store, note: note, a: a)
                : _FileTile(store: store, note: note, a: a),
        ],
      ),
    );
  }
}

String _size(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// Dosya cihazda varsa yolunu, yoksa (Drive'dan henüz inmediyse) null döndürür.
String? _localPath(KarargahStore store, Attachment a) {
  final p = store.attachmentPath(a);
  if (p == null) return null;
  return File(p).existsSync() ? p : null;
}

/// Eki kaldırır; birkaç saniye "Geri al" ile geri konabilir.
void removeAttachmentWithUndo(BuildContext context, KarargahStore store, Note note, Attachment a) {
  final l = AppLocalizations.of(context);
  final index = note.attachments.indexWhere((x) => x.id == a.id);
  store.removeAttachment(note.id, a.id);
  showUndoSnackBar(
    ScaffoldMessenger.of(context),
    l.attachRemoved,
    l.undo,
    () => store.restoreAttachment(note.id, a, index),
  );
}

/// Eki telefonun / bilgisayarın paylaşma menüsüyle gönderir.
Future<void> shareAttachment(BuildContext context, KarargahStore store, Attachment a) async {
  final l = AppLocalizations.of(context);
  final path = _localPath(store, a);
  if (path == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.attachNotYet)));
    return;
  }
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(ShareParams(
    files: [XFile(path, name: a.name)],
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  ));
}

/// Telefonda ek satırını kaydırma: sağa → paylaş, sola → sil.
Widget _swipe(BuildContext context, KarargahStore store, Note note, Attachment a, Widget child) {
  if (!_isAndroid) return child;
  final l = AppLocalizations.of(context);
  final c = KarargahColors.of(context);
  Widget bg(Color color, IconData icon, String text, Alignment align) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: align,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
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
    key: ValueKey('ek-${a.id}'),
    background: bg(c.accent, Icons.share_outlined, l.swipeShare, Alignment.centerLeft),
    secondaryBackground: bg(const Color(0xFFB3261E), Icons.delete_outline, l.attachRemove, Alignment.centerRight),
    confirmDismiss: (dir) async {
      if (dir == DismissDirection.startToEnd) {
        await shareAttachment(context, store, a);
        return false;
      }
      return true;
    },
    onDismissed: (_) => removeAttachmentWithUndo(context, store, note, a),
    child: child,
  );
}

Future<void> openAttachment(
  BuildContext context,
  KarargahStore store,
  Attachment a, {
  List<Attachment> gallery = const [],
}) async {
  final l = AppLocalizations.of(context);
  final path = _localPath(store, a);
  if (path == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.attachNotYet)));
    return;
  }
  if (a.kind == AttachmentKind.image) {
    final images = [
      for (final x in gallery.isEmpty ? [a] : gallery)
        if (_localPath(store, x) != null) x,
    ];
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _ImageViewer(
        store: store,
        images: images,
        initial: images.indexWhere((x) => x.id == a.id).clamp(0, images.length - 1),
      ),
    ));
    return;
  }
  if (_isAndroid) {
    await OpenFilex.open(path);
  } else {
    await launchUrl(Uri.file(path));
  }
}

Future<void> _menu(BuildContext context, Offset pos, KarargahStore store, Note note, Attachment a) async {
  final l = AppLocalizations.of(context);
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  final v = await showMenu<String>(
    context: context,
    position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & overlay.size),
    items: [
      PopupMenuItem(value: 'open', child: Text(l.open)),
      PopupMenuItem(value: 'share', child: Text(l.swipeShare)),
      PopupMenuItem(value: 'delete', child: Text(l.attachRemove)),
    ],
  );
  if (!context.mounted) return;
  final images = note.attachments.where((x) => x.kind == AttachmentKind.image).toList();
  switch (v) {
    case 'open':
      await openAttachment(context, store, a, gallery: images);
    case 'share':
      await shareAttachment(context, store, a);
    case 'delete':
      removeAttachmentWithUndo(context, store, note, a);
  }
}

class _ImageThumb extends StatelessWidget {
  const _ImageThumb({required this.store, required this.note, required this.a});

  final KarargahStore store;
  final Note note;
  final Attachment a;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final path = _localPath(store, a);
    return ContextMenuArea(
      onMenu: (p) => _menu(context, p, store, note, a),
      child: InkWell(
        onTap: () => openAttachment(
          context,
          store,
          a,
          gallery: note.attachments.where((x) => x.kind == AttachmentKind.image).toList(),
        ),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 120,
          height: 120,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.selected,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.border),
          ),
          child: path == null
              ? Icon(Icons.cloud_download_outlined, color: c.textMuted)
              : Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  cacheWidth: 360,
                  errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: c.textMuted),
                ),
        ),
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({required this.store, required this.note, required this.a});

  final KarargahStore store;
  final Note note;
  final Attachment a;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    final here = _localPath(store, a) != null;
    return _swipe(context, store, note, a, ContextMenuArea(
      onMenu: (p) => _menu(context, p, store, note, a),
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 6),
        color: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: c.border)),
        child: ListTile(
          dense: true,
          leading: Icon(
            a.kind == AttachmentKind.pdf ? Icons.picture_as_pdf_outlined : Icons.insert_drive_file_outlined,
            color: c.accent,
          ),
          title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(here ? _size(a.size) : '${_size(a.size)} · ${l.attachNotYetShort}'),
          trailing: here ? Icon(Icons.open_in_new, size: 18, color: c.textMuted) : null,
          onTap: () => openAttachment(context, store, a),
        ),
      ),
    ));
  }
}

class _AudioTile extends StatefulWidget {
  const _AudioTile({required this.store, required this.note, required this.a});

  final KarargahStore store;
  final Note note;
  final Attachment a;

  @override
  State<_AudioTile> createState() => _AudioTileState();
}

class _AudioTileState extends State<_AudioTile> {
  final _player = AudioPlayer();
  final _subs = <StreamSubscription<Object?>>[];
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _subs
      ..add(_player.onPositionChanged.listen((d) => setState(() => _pos = d)))
      ..add(_player.onDurationChanged.listen((d) => setState(() => _dur = d)))
      ..add(_player.onPlayerComplete.listen((_) => setState(() {
            _playing = false;
            _pos = Duration.zero;
          })));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final path = _localPath(widget.store, widget.a);
    if (path == null) {
      await openAttachment(context, widget.store, widget.a);
      return;
    }
    if (_playing) {
      await _player.pause();
    } else if (_pos > Duration.zero) {
      await _player.resume();
    } else {
      await _player.play(DeviceFileSource(path));
    }
    setState(() => _playing = !_playing);
  }

  String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final max = _dur.inMilliseconds.toDouble();
    return _swipe(context, widget.store, widget.note, widget.a, ContextMenuArea(
      onMenu: (p) => _menu(context, p, widget.store, widget.note, widget.a),
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 6),
        color: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: c.border)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              IconButton(
                icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle, color: c.accent, size: 32),
                onPressed: _toggle,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (max > 0)
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Slider(
                          value: _pos.inMilliseconds.clamp(0, max.toInt()).toDouble(),
                          max: max,
                          onChanged: (v) => _player.seek(Duration(milliseconds: v.toInt())),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  max > 0 ? '${_fmt(_pos)} / ${_fmt(_dur)}' : _size(widget.a.size),
                  style: TextStyle(fontSize: 12, color: c.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}

/// Tam ekran fotoğraf: kaydırarak diğer fotoğraflara geçilir, iki parmakla büyütülür.
class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.store, required this.images, required this.initial});

  final KarargahStore store;
  final List<Attachment> images;
  final int initial;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = widget.images[_index];
    final path = _localPath(widget.store, a);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.images.length > 1 ? '${_index + 1} / ${widget.images.length} · ${a.name}' : a.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: l.swipeShare,
            icon: const Icon(Icons.share_outlined),
            onPressed: () => shareAttachment(context, widget.store, a),
          ),
          if (path != null)
            IconButton(
              tooltip: l.attachOpenOutside,
              icon: const Icon(Icons.open_in_new),
              onPressed: () => _isAndroid ? OpenFilex.open(path) : launchUrl(Uri.file(path)),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) {
          final p = _localPath(widget.store, widget.images[i]);
          return InteractiveViewer(
            maxScale: 6,
            child: Center(
              child: p == null
                  ? const Icon(Icons.cloud_download_outlined, color: Colors.white54, size: 48)
                  : Image.file(File(p)),
            ),
          );
        },
      ),
    );
  }
}

/// Bilgisayarda Finder / Gezgin'den sürüklenen dosyaları nota ek olarak ekler.
class AttachmentDropTarget extends StatefulWidget {
  const AttachmentDropTarget({super.key, required this.store, required this.noteId, required this.child});

  final KarargahStore store;
  final String noteId;
  final Widget child;

  @override
  State<AttachmentDropTarget> createState() => _AttachmentDropTargetState();
}

class _AttachmentDropTargetState extends State<AttachmentDropTarget> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    if (!(Platform.isMacOS || Platform.isWindows)) return widget.child;
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    return DropTarget(
      onDragEntered: (_) => setState(() => _over = true),
      onDragExited: (_) => setState(() => _over = false),
      onDragDone: (details) async {
        setState(() => _over = false);
        final messenger = ScaffoldMessenger.of(context);
        for (final file in details.files) {
          try {
            if (file.path.isNotEmpty && File(file.path).existsSync()) {
              await widget.store.addAttachmentFile(widget.noteId, file.path, name: file.name);
            } else {
              await widget.store.addAttachmentBytes(widget.noteId, file.name, await file.readAsBytes());
            }
          } catch (e) {
            messenger.showSnackBar(SnackBar(content: Text('${l.attachFailed}\n${_short(e)}')));
          }
        }
      },
      child: Stack(
        children: [
          widget.child,
          if (_over)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.accentSoft.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.accent, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.file_download_outlined, size: 40, color: c.onAccentSoft),
                      const SizedBox(height: 8),
                      Text(l.dropHere, style: TextStyle(color: c.onAccentSoft, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
