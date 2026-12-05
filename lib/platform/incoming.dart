import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../data/store.dart';

/// Android'den gelen istekler: başka uygulamadan "Paylaş › Karargâh" ve
/// ana ekrandaki "Hızlı not" kutusu. Her ikisi de bir not açtırır.
class Incoming {
  Incoming(this.store);

  final KarargahStore store;
  static const _channel = MethodChannel('karargah/paylas');

  /// Açılması gereken notların kimlikleri.
  final _open = StreamController<String>.broadcast();
  Stream<String> get openNote => _open.stream;

  /// Bilgisayarda genel kısayolla gelen "hızlı not" istekleri.
  Stream<void>? quickNoteRequests;

  /// Uygulama açılırken gelen istek (ekran hazır olunca okunur).
  String? pendingNoteId;

  Future<void> start() async {
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'yeni' && call.arguments is Map) {
        final id = await _handle((call.arguments as Map).cast<String, Object?>());
        if (id != null) _open.add(id);
      }
    });
    try {
      final first = await _channel.invokeMethod<Map<Object?, Object?>>('ilk');
      if (first != null) pendingNoteId = await _handle(first.cast<String, Object?>());
    } catch (_) {}
  }

  /// Gelen içerikten Gelen kutusunda bir not oluşturur; kimliğini döndürür.
  Future<String?> _handle(Map<String, Object?> data) async {
    final kind = data['tur'];
    if (kind == 'yeniNot') return store.createNote(parentId: store.defaultNoteParent).id;
    if (kind != 'paylas') return null;
    final text = (data['metin'] as String? ?? '').trim();
    final subject = (data['konu'] as String? ?? '').trim();
    final files = [
      for (final f in (data['dosyalar'] as List? ?? const []))
        if (f is Map) (path: '${f['yol']}', name: '${f['ad']}'),
    ];
    if (text.isEmpty && files.isEmpty) return null;
    final firstLine = text.split('\n').first.trim();
    final title = subject.isNotEmpty
        ? subject
        : firstLine.isNotEmpty && firstLine.length <= 80 && text.contains('\n')
            ? firstLine
            : files.isNotEmpty
                ? files.first.name
                : (firstLine.length > 60 ? '${firstLine.substring(0, 60)}…' : firstLine);
    final n = store.createNote(title: title);
    if (text.isNotEmpty && text != title) store.updateNoteText(n.id, body: text);
    for (final f in files) {
      try {
        await store.addAttachmentFile(n.id, f.path, name: f.name);
      } catch (_) {}
    }
    return n.id;
  }

  void dispose() => _open.close();
}
