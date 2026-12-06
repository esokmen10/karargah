import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter/services.dart';

import '../data/store.dart';
import '../settings/app_settings.dart';
import '../theme/choices.dart';

/// Android ana ekran widget'larına veri gönderir: tema renkleri, bugünün görevleri
/// ve "Sabit not". Widget'ta işaretlenen görevleri de uygulamaya işler.
///
/// Kilitli klasörlerdeki notlar ve görevler ana ekranda asla gösterilmez.
class HomeWidgets {
  HomeWidgets(this.store, this.settings);

  final KarargahStore store;
  final AppSettings settings;
  static const _channel = MethodChannel('karargah/paylas');
  Timer? _debounce;
  String? _last;

  void start() {
    if (!Platform.isAndroid) return;
    store.addListener(_schedule);
    settings.addListener(_schedule);
    _schedule();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), push);
  }

  /// Widget'ta işaretlenmiş görevleri uygular (uygulama açılınca ve öne gelince).
  Future<void> applyPendingToggles() async {
    if (!Platform.isAndroid) return;
    try {
      final list = await _channel.invokeMethod<List<Object?>>('widgetBekleyenler');
      for (final e in list ?? const <Object?>[]) {
        final parts = '$e'.split('|');
        if (parts.length != 2) continue;
        final note = store.noteById(parts[0]);
        final matches = note?.tasks.where((t) => t.id == parts[1]) ?? const [];
        if (matches.isNotEmpty && !matches.first.done) store.toggleTask(parts[0], parts[1]);
      }
    } catch (_) {}
  }

  Future<void> push() async {
    final data = jsonEncode(buildPayload(store, settings));
    if (data == _last) return;
    try {
      await _channel.invokeMethod<void>('widgetGuncelle', data);
      _last = data;
    } catch (_) {}
  }

  void dispose() {
    _debounce?.cancel();
    store.removeListener(_schedule);
    settings.removeListener(_schedule);
  }
}

/// Widget'lara giden veri (test edilebilsin diye ayrı).
Map<String, Object?> buildPayload(KarargahStore store, AppSettings settings) {
  final palette = settings.chosenPalette ?? paletteById('day')!;
  final c = palette.colors;
  int argb(Color x) => x.toARGB32();
  final english = settings.locale?.languageCode == 'en' ||
      (settings.locale == null && Platform.localeName.toLowerCase().startsWith('en'));

  final today = store.today;
  final tasks = <Map<String, Object?>>[];
  var more = 0;
  for (final r in store.allTasks(includeDone: false)) {
    if (store.isLockedFolder(r.note.parentId)) continue;
    final due = r.task.due;
    if (due == null || due.isAfter(today)) continue;
    if (tasks.length >= 5) {
      more++;
      continue;
    }
    tasks.add({
      'not': r.note.id,
      'gorev': r.task.id,
      'metin': r.task.text,
      'gecikti': due.isBefore(today),
    });
  }

  Map<String, Object?>? pinned;
  final n = store.noteById(settings.widgetNoteId);
  if (n != null && !n.isDeleted && !store.isLockedFolder(n.parentId)) {
    final lines = <String>[
      if (n.body.trim().isNotEmpty) n.body.trim(),
      for (final t in n.tasks) '${t.done ? '☑' : '☐'} ${t.text}',
    ];
    final body = lines.join('\n');
    pinned = {
      'id': n.id,
      'baslik': n.title.trim().isEmpty ? (english ? 'Untitled note' : 'Adsız not') : n.title.trim(),
      'metin': body.length > 1200 ? '${body.substring(0, 1200)}…' : body,
    };
  }

  return {
    'renk': {
      'vurgu': argb(c.accent),
      'vurguYazi': argb(c.onAccent),
      'zemin': argb(c.surface),
      'yazi': argb(c.text),
      'soluk': argb(c.textMuted),
      'kenar': argb(c.border),
    },
    'gorevler': tasks,
    'fazla': more,
    'sabit': pinned,
    'yazi': english
        ? {
            'bugun': 'Today',
            'bos': 'Nothing due today',
            'fazla': 'more',
            'sabitYok': 'Open a note › ⋯ › Show on home screen',
            'not': 'Note',
            'hizli': 'Quick',
            'foto': 'Photo',
            'tara': 'Scan',
            'yeni': 'New note',
          }
        : {
            'bugun': 'Bugün',
            'bos': 'Bugün için görev yok',
            'fazla': 'tane daha',
            'sabitYok': 'Bir not aç › ⋯ › Ana ekranda göster',
            'not': 'Not',
            'hizli': 'Hızlı',
            'foto': 'Fotoğraf',
            'tara': 'Tara',
            'yeni': 'Yeni not',
          },
  };
}
