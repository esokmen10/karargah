import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/karargah_colors.dart';
import '../common/list_formatter.dart' show formatStamp;
import 'capture.dart';

enum RecordingPhase { idle, starting, recording, saving, error }

/// Arka planda süren ses kaydı. Kayıt sürerken not yazmaya devam edilebilir;
/// ekranın altındaki kayıt çubuğu her sayfada görünür kalır.
class RecordingController extends ChangeNotifier {
  RecordingController._();
  static final instance = RecordingController._();

  AudioRecorder? _rec;
  final _watch = Stopwatch();
  Timer? _tick;
  KarargahStore? _store;

  RecordingPhase phase = RecordingPhase.idle;
  String? noteId;

  /// Bu kaydın nottaki sırası (notun kaçıncı ses kaydı olacağı).
  int recordingNumber = 1;

  /// Kayıt sürüyorsa [forNote] için şu anki zaman damgası.
  String? stampFor(String forNote) =>
      phase == RecordingPhase.recording && noteId == forNote ? formatStamp(recordingNumber, elapsed) : null;

  /// Hata açıklaması: 'izin' ya da kısa hata metni.
  String? error;

  Duration get elapsed => _watch.elapsed;

  /// Kaydın ekleneceği notun adı.
  String get noteTitle {
    final id = noteId;
    return id == null ? '' : (_store?.noteById(id)?.title.trim() ?? '');
  }
  bool get isActive => phase != RecordingPhase.idle;
  bool isRecordingFor(String id) => isActive && noteId == id;

  Future<void> start(KarargahStore store, String forNote) async {
    if (phase == RecordingPhase.recording || phase == RecordingPhase.starting) return;
    _store = store;
    noteId = forNote;
    recordingNumber =
        (store.noteById(forNote)?.attachments.where((a) => a.kind == AttachmentKind.audio).length ?? 0) + 1;
    error = null;
    phase = RecordingPhase.starting;
    notifyListeners();
    final rec = _rec = AudioRecorder();
    try {
      if (!await rec.hasPermission()) {
        _fail('izin');
        return;
      }
      final dir = await Directory.systemTemp.createTemp('karargah-ses');
      try {
        await rec.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: '${dir.path}/kayit.m4a');
      } catch (_) {
        // Bazı cihazlarda AAC kodlayıcı açılamıyor; o zaman WAV olarak kaydet.
        await rec.start(const RecordConfig(encoder: AudioEncoder.wav), path: '${dir.path}/kayit.wav');
      }
      _watch
        ..reset()
        ..start();
      _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => notifyListeners());
      phase = RecordingPhase.recording;
      notifyListeners();
      _android('kayitBasladi');
    } catch (e) {
      final t = e.toString().replaceAll('\n', ' ');
      _fail(t.length > 140 ? '${t.substring(0, 140)}…' : t);
    }
  }

  void _fail(String why) {
    error = why;
    phase = RecordingPhase.error;
    _cleanup();
    notifyListeners();
  }

  /// Kaydı bitirir; [keep] ise nota ek olarak ekler.
  Future<void> stop({required bool keep}) async {
    if (phase == RecordingPhase.error) {
      dismiss();
      return;
    }
    if (phase != RecordingPhase.recording) return;
    phase = RecordingPhase.saving;
    notifyListeners();
    _tick?.cancel();
    _watch.stop();
    String? path;
    try {
      path = await _rec?.stop();
    } catch (_) {}
    final store = _store, id = noteId;
    if (keep && path != null && store != null && id != null && store.noteById(id) != null) {
      final ext = path.toLowerCase().endsWith('.wav') ? 'wav' : 'm4a';
      try {
        await store.addAttachmentFile(id, path, name: stampedName('Ses kaydı', ext));
      } catch (e) {
        _fail(e.toString());
        return;
      }
    }
    _cleanup();
    phase = RecordingPhase.idle;
    noteId = null;
    notifyListeners();
  }

  void dismiss() {
    _cleanup();
    phase = RecordingPhase.idle;
    noteId = null;
    error = null;
    notifyListeners();
  }

  /// Android: kayıt sürerken uygulamayı ön planda tutan bildirim servisi.
  static const _channel = MethodChannel('karargah/paylas');
  void _android(String method) {
    if (!Platform.isAndroid) return;
    unawaited(_channel.invokeMethod<void>(method).catchError((_) {}));
  }

  void _cleanup() {
    _android('kayitBitti');
    _tick?.cancel();
    _tick = null;
    _watch.stop();
    final r = _rec;
    _rec = null;
    if (r != null) unawaited(r.dispose());
  }
}

/// Uygulamanın en üstünde, her sayfada görünen kayıt çubuğu.
class RecordingOverlay extends StatelessWidget {
  const RecordingOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rc = RecordingController.instance;
    return Stack(
      children: [
        child,
        ListenableBuilder(
          listenable: rc,
          builder: (context, _) {
            if (!rc.isActive) return const SizedBox.shrink();
            final mq = MediaQuery.of(context);
            return Positioned(
              left: 0,
              right: 0,
              // Klavye açıksa onun hemen üstünde dur.
              bottom: mq.viewInsets.bottom + mq.padding.bottom + 12,
              child: const Center(child: _RecordingBar()),
            );
          },
        ),
      ],
    );
  }
}

class _RecordingBar extends StatelessWidget {
  const _RecordingBar();

  @override
  Widget build(BuildContext context) {
    final rc = RecordingController.instance;
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final e = rc.elapsed;
    final time = '${e.inMinutes.toString().padLeft(2, '0')}:${(e.inSeconds % 60).toString().padLeft(2, '0')}';
    final title = rc.noteTitle;
    const red = Color(0xFFE5484D);

    final String label;
    switch (rc.phase) {
      case RecordingPhase.error:
        label = rc.error == 'izin' ? l.attachMicDenied : '${l.attachFailed} ${rc.error ?? ''}';
      case RecordingPhase.starting:
        label = '…';
      case RecordingPhase.saving:
        label = l.recordingSaving;
      default:
        label = title.isEmpty ? time : '$time · $title';
    }

    return Material(
      elevation: 6,
      color: c.surface,
      shape: StadiumBorder(side: BorderSide(color: c.border)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                rc.phase == RecordingPhase.error ? Icons.mic_off : Icons.fiber_manual_record,
                size: 16,
                color: rc.phase == RecordingPhase.recording && e.inSeconds.isOdd ? red.withValues(alpha: 0.35) : red,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              if (rc.phase == RecordingPhase.recording)
                TextButton(
                  onPressed: () => rc.stop(keep: false),
                  child: Text(l.cancel),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white),
                onPressed: switch (rc.phase) {
                  RecordingPhase.recording => () => rc.stop(keep: true),
                  RecordingPhase.error => rc.dismiss,
                  _ => null,
                },
                icon: Icon(rc.phase == RecordingPhase.error ? Icons.close : Icons.stop, size: 18),
                label: Text(rc.phase == RecordingPhase.error ? l.close : l.attachStopSave),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Zaman damgasına dokununca ilgili ses kaydını o andan çaldırmak için.
class AudioJump extends ChangeNotifier {
  AudioJump._();
  static final instance = AudioJump._();

  String? attachmentId;
  Duration position = Duration.zero;

  void request(String id, Duration at) {
    attachmentId = id;
    position = at;
    notifyListeners();
  }
}
