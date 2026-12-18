import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../platform/spell.dart';
import '../attachments/recording.dart';
import 'text_align.dart';
import '../export/docx_export.dart';
import '../../settings/app_settings.dart' show SettingsScope;
import '../../theme/karargah_colors.dart';
import 'dialogs.dart';
import 'context_menu.dart';
import '../export/pdf_export.dart';
import 'list_formatter.dart';
import 'lists.dart' show DueChip;
import 'markdown_text.dart';
import 'markdown_toolbar.dart';
import '../attachments/attachments.dart';
import 'history_sheet.dart';
import 'formatting.dart';

/// Not düzenleyici: başlık, metin ve yapılacaklar. Değişiklikler otomatik kaydedilir.
class NoteEditor extends StatefulWidget {
  const NoteEditor({
    super.key,
    required this.store,
    required this.noteId,
    this.showToolbar = true,
    this.onDeleted,
    this.onClose,
  });

  final KarargahStore store;
  final String noteId;

  /// Yan yana açılan ikinci notta "Kapat" düğmesi.
  final VoidCallback? onClose;

  /// Bilgisayarda üstte araç çubuğu gösterilir; telefonda işlemler AppBar'dadır.
  final bool showToolbar;
  final VoidCallback? onDeleted;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final TextEditingController _title;
  late final MarkdownController _body;
  final _newTask = TextEditingController();
  final _newTaskFocus = FocusNode();
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();

  // Not içinde arama
  bool _finding = false;
  final _find = TextEditingController();
  final _findFocus = FocusNode();
  final _bodyKey = GlobalKey();

  void _openFind() {
    setState(() => _finding = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _findFocus.requestFocus();
      _find.selection = TextSelection(baseOffset: 0, extentOffset: _find.text.length);
    });
  }

  void _closeFind() {
    setState(() {
      _finding = false;
      _body
        ..matches = const []
        ..currentMatch = -1;
    });
    _bodyFocus.requestFocus();
  }

  void _search(String q, {int? go}) {
    final m = MarkdownController.findAll(_body.text, q);
    var cur = m.isEmpty ? -1 : (go ?? 0) % m.length;
    if (cur < 0) cur += m.length;
    setState(() {
      _body
        ..matches = m
        ..matchLength = q.trim().length
        ..currentMatch = cur;
    });
    // Değişikliği metin alanına bildir (yeniden çizilsin) ve bulunan yere kaydır.
    _body.refresh();
    if (cur >= 0) WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(m[cur]));
  }

  void _step(int delta) {
    if (_body.matches.isEmpty) return;
    _search(_find.text, go: _body.currentMatch + delta);
  }

  /// Bulunan yeri ekranda görünür yap.
  void _reveal(int offset) {
    RenderEditable? editable;
    void visit(RenderObject r) {
      if (editable != null) return;
      if (r is RenderEditable) {
        editable = r;
        return;
      }
      r.visitChildren(visit);
    }

    final root = _bodyKey.currentContext?.findRenderObject();
    if (root == null) return;
    visit(root);
    final e = editable;
    if (e == null) return;
    final rect = e.getLocalRectForCaret(TextPosition(offset: offset));
    e.showOnScreen(rect: rect.inflate(60), duration: const Duration(milliseconds: 200));
  }

  Note? get _note => widget.store.noteById(widget.noteId);

  @override
  void initState() {
    super.initState();
    final n = _note;
    _title = TextEditingController(text: n?.title ?? '');
    _body = MarkdownController(text: n?.body ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSpell());
  }

  // ── Yazım denetimi ──
  Timer? _spellTimer;
  int _spellGen = 0;

  String get _spellLang => Localizations.localeOf(context).languageCode == 'en' ? 'en' : 'tr';

  void _scheduleSpell() {
    _spellTimer?.cancel();
    _spellTimer = Timer(const Duration(milliseconds: 700), _runSpell);
  }

  Future<void> _runSpell() async {
    if (!mounted) return;
    final text = _body.text;
    final lang = _spellLang;
    final gen = ++_spellGen;
    final found = await SpellService.instance.check(text, lang, SettingsScope.of(context).userWords);
    if (!mounted || gen != _spellGen || _body.text != text) return;
    _body.misspelled = found;
    _body.refresh();
    // Sağ tık menüsünde hemen çıksın diye önerileri önceden al.
    final words = {for (final (a, b) in found.take(40)) text.substring(a, a + b)};
    for (final w in words) {
      unawaited(SpellService.instance.suggest(w, lang));
    }
  }

  /// Yazarken eski işaretler kaymasın: imlecin önündekileri bırak, gerisini yeniden denetle.
  void _onBodyEdited() {
    final at = _body.selection.baseOffset;
    if (_body.misspelled.isNotEmpty) {
      _body.misspelled = [for (final r in _body.misspelled) if (r.$1 + r.$2 < at - 1) r];
    }
    _scheduleSpell();
  }

  /// İmlecin olduğu yere "18.12.2026 20:31" yazar.
  void _insertDateTime() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${two(now.day)}.${two(now.month)}.${now.year} ${two(now.hour)}:${two(now.minute)}';
    final v = _body.value;
    final sel = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    _body.value = v.replaced(TextRange(start: sel.start, end: sel.end), stamp).copyWith(
          selection: TextSelection.collapsed(offset: sel.start + stamp.length),
        );
    widget.store.updateNoteText(widget.noteId, body: _body.text);
    _bodyFocus.requestFocus();
  }

  /// Alt+↑ / Alt+↓: imlecin olduğu satırı (ya da seçili satırları) yukarı/aşağı taşır.
  void _moveLine(int dir) {
    final v = _body.value;
    final text = v.text;
    final sel = v.selection;
    if (!sel.isValid) return;
    final start = sel.start == 0 ? 0 : text.lastIndexOf('\n', sel.start - 1) + 1;
    var end = text.indexOf('\n', sel.end);
    if (end < 0) end = text.length;
    final block = text.substring(start, end);
    if (dir < 0) {
      if (start == 0) return;
      final prevStart = start - 1 == 0 ? 0 : text.lastIndexOf('\n', start - 2) + 1;
      final prev = text.substring(prevStart, start - 1);
      final next = text.replaceRange(prevStart, end, '$block\n$prev');
      final shift = -(prev.length + 1);
      _body.value = TextEditingValue(
        text: next,
        selection: TextSelection(baseOffset: sel.baseOffset + shift, extentOffset: sel.extentOffset + shift),
      );
    } else {
      if (end >= text.length) return;
      var nextEnd = text.indexOf('\n', end + 1);
      if (nextEnd < 0) nextEnd = text.length;
      final after = text.substring(end + 1, nextEnd);
      final next = text.replaceRange(start, nextEnd, '$after\n$block');
      final shift = after.length + 1;
      _body.value = TextEditingValue(
        text: next,
        selection: TextSelection(baseOffset: sel.baseOffset + shift, extentOffset: sel.extentOffset + shift),
      );
    }
    widget.store.updateNoteText(widget.noteId, body: _body.text);
    _scheduleSpell();
  }

  (int, int)? _misspellAt(int offset) {
    for (final r in _body.misspelled) {
      if (offset >= r.$1 && offset <= r.$1 + r.$2) return r;
    }
    return null;
  }

  Widget _contextMenu(BuildContext context, EditableTextState state) {
    final l = AppLocalizations.of(context);
    final items = <ContextMenuButtonItem>[];
    final hit = _misspellAt(state.textEditingValue.selection.baseOffset);
    if (hit != null) {
      final (start, len) = hit;
      final word = _body.text.substring(start, start + len);
      final suggestions = SpellService.instance.cachedSuggestions(word, _spellLang) ?? const <String>[];
      for (final sug in suggestions.take(5)) {
        items.add(ContextMenuButtonItem(
          label: sug,
          onPressed: () {
            state.hideToolbar();
            final v = _body.value.replaced(TextRange(start: start, end: start + len), sug);
            _body.value = v.copyWith(selection: TextSelection.collapsed(offset: start + sug.length));
            widget.store.updateNoteText(widget.noteId, body: _body.text);
            _body.misspelled = [for (final r in _body.misspelled) if (r != hit) r];
            _scheduleSpell();
          },
        ));
      }
      items.add(ContextMenuButtonItem(
        label: l.spellAddToDictionary,
        onPressed: () {
          state.hideToolbar();
          SettingsScope.of(context).addUserWord(lowerTr(word));
          _runSpell();
        },
      ));
    }
    items.addAll(state.contextMenuButtonItems);
    return AdaptiveTextSelectionToolbar.buttonItems(anchors: state.contextMenuAnchors, buttonItems: items);
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _newTask.dispose();
    _newTaskFocus.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    _find.dispose();
    _findFocus.dispose();
    _spellTimer?.cancel();
    super.dispose();
  }

  /// Not başka yerden değiştiyse (başka cihaz, eski sürüme dönme) alanları güncelle;
  /// kullanıcı o alanda yazıyorsa dokunma.
  void _syncControllers(Note n) {
    if (!_titleFocus.hasFocus && _title.text != n.title) _title.text = n.title;
    if (!_bodyFocus.hasFocus && _body.text != n.body) {
      _body.text = n.body;
      _body.misspelled = const [];
      _scheduleSpell();
    }
  }

  void _addTask(String text) {
    if (widget.store.addTask(widget.noteId, text) != null) {
      _newTask.clear();
      _newTaskFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final text = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final n = _note;
        if (n == null || n.isDeleted) {
          return Center(
            child: Text(l.noNoteSelected, style: TextStyle(color: c.textMuted)),
          );
        }
        _syncControllers(n);
        final path = widget.store.pathLabel(n.parentId);
        return AttachmentDropTarget(
          store: widget.store,
          noteId: n.id,
          child: ListView(
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 40),
          children: [
            if (widget.showToolbar) ...[
              NoteToolbar(store: widget.store, note: n, onDeleted: widget.onDeleted, onClose: widget.onClose),
              const SizedBox(height: 16),
            ] else if (path.isNotEmpty) ...[
              Text(path, style: text.bodySmall?.copyWith(color: c.textMuted)),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _title,
              focusNode: _titleFocus,
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: c.text),
              decoration: InputDecoration(
                hintText: l.titleHint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
              maxLines: null,
              textInputAction: TextInputAction.next,
              onChanged: (v) => widget.store.updateNoteText(n.id, title: v),
            ),
            const SizedBox(height: 6),
            Text(
              l.lastEdited(formatWhen(context, n.updatedAt)),
              style: text.bodySmall?.copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 10),
            MarkdownToolbar(
              controller: _body,
              onChanged: (v) => widget.store.updateNoteText(n.id, body: v),
              trailing: [
                PopupMenuButton<String>(
                  tooltip: l.alignLabel,
                  icon: Icon(alignIcon(n.align), size: 20, color: n.align == 'left' ? c.textMuted : c.accent),
                  initialValue: n.align,
                  onSelected: (v) => widget.store.setNoteAlign(n.id, v),
                  itemBuilder: (_) => [
                    for (final (v, label) in [
                      ('left', l.alignLeft),
                      ('center', l.alignCenter),
                      ('right', l.alignRight),
                      ('justify', l.alignJustify),
                    ])
                      PopupMenuItem(
                        value: v,
                        child: ListTile(leading: Icon(alignIcon(v)), title: Text(label), dense: true),
                      ),
                  ],
                ),
                AttachButton(store: widget.store, noteId: n.id),
                IconButton(
                  tooltip: l.insertDateTime,
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  color: c.textMuted,
                  icon: const Icon(Icons.event_note_outlined),
                  onPressed: _insertDateTime,
                ),
                ListenableBuilder(
                  listenable: RecordingController.instance,
                  builder: (context, _) {
                    final on = RecordingController.instance.isRecordingFor(n.id);
                    return IconButton(
                      tooltip: on ? l.attachStopSave : l.attachAudio,
                      visualDensity: VisualDensity.compact,
                      iconSize: 20,
                      color: on ? const Color(0xFFE5484D) : c.textMuted,
                      icon: Icon(on ? Icons.stop_circle_outlined : Icons.mic_none),
                      onPressed: () => recordAudioInto(context, widget.store, n.id),
                    );
                  },
                ),
                IconButton(
                  tooltip: l.findInNote,
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  color: _finding ? c.accent : c.textMuted,
                  icon: const Icon(Icons.manage_search),
                  onPressed: _finding ? _closeFind : _openFind,
                ),
              ],
            ),
            if (_finding)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): _closeFind,
                    const SingleActivator(LogicalKeyboardKey.enter, shift: true): () => _step(-1),
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _find,
                          focusNode: _findFocus,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: l.findInNote,
                            prefixIcon: const Icon(Icons.search, size: 18),
                          ),
                          onChanged: (v) => _search(v),
                          onSubmitted: (_) {
                            _step(1);
                            _findFocus.requestFocus();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _find.text.trim().isEmpty
                            ? ''
                            : _body.matches.isEmpty
                                ? l.findNone
                                : '${_body.currentMatch + 1} / ${_body.matches.length}',
                        style: TextStyle(color: c.textMuted, fontSize: 12),
                      ),
                      IconButton(
                        tooltip: l.findPrev,
                        icon: const Icon(Icons.keyboard_arrow_up),
                        onPressed: _body.matches.isEmpty ? null : () => _step(-1),
                      ),
                      IconButton(
                        tooltip: l.findNext,
                        icon: const Icon(Icons.keyboard_arrow_down),
                        onPressed: _body.matches.isEmpty ? null : () => _step(1),
                      ),
                      IconButton(
                        tooltip: l.closeSide,
                        icon: const Icon(Icons.close),
                        onPressed: _closeFind,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            CallbackShortcuts(
              bindings: {
                ...markdownShortcuts(_body, (v) => widget.store.updateNoteText(n.id, body: v)),
                const SingleActivator(LogicalKeyboardKey.keyF, control: true): _openFind,
                const SingleActivator(LogicalKeyboardKey.keyF, meta: true): _openFind,
                const SingleActivator(LogicalKeyboardKey.keyD, control: true, shift: true): _insertDateTime,
                const SingleActivator(LogicalKeyboardKey.keyD, meta: true, shift: true): _insertDateTime,
                const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () => _moveLine(-1),
                const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () => _moveLine(1),
              },
              child: TextField(
              key: _bodyKey,
              controller: _body..muted = c.textMuted..accent = c.accent,
              focusNode: _bodyFocus,
              textAlign: noteTextAlign(n.align),
              onTap: () {
                // "- [ ]" kutusuna dokununca işaretle/kaldır.
                final next = toggleCheckboxAt(_body.value, _body.selection.baseOffset);
                if (next != null) {
                  _body.value = next;
                  widget.store.updateNoteText(n.id, body: next.text);
                }
              },
              inputFormatters: [
                const ListContinuationFormatter(),
                const SentenceStartFormatter(),
                TimestampFormatter(() => RecordingController.instance.stampFor(widget.noteId)),
              ],
              textCapitalization: TextCapitalization.sentences,
              style: text.bodyLarge?.copyWith(height: 1.55, color: c.text),
              decoration: InputDecoration(
                hintText: l.bodyHint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
              keyboardType: TextInputType.multiline,
              minLines: 4,
              maxLines: null,
              contextMenuBuilder: _contextMenu,
              onChanged: (v) {
                widget.store.updateNoteText(n.id, body: v);
                _onBodyEdited();
                if (_finding) _search(_find.text, go: _body.currentMatch);
              },
              ),
            ),
            _StampPlayChip(controller: _body, store: widget.store, noteId: widget.noteId),
            _WordCount(controller: _body),
            AttachmentsSection(store: widget.store, note: n),
            const SizedBox(height: 24),
            Text(
              n.tasks.isEmpty
                  ? l.tasksHeader
                  : '${l.tasksHeader} · ${n.doneCount}/${n.tasks.length}',
              style: text.labelMedium?.copyWith(
                color: c.textMuted,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            for (final t in n.tasks)
              _TaskRow(
                key: ValueKey(t.id),
                store: widget.store,
                note: n,
                task: t,
              ),
            Row(
              children: [
                const SizedBox(width: 12),
                Icon(Icons.add, size: 20, color: c.textMuted),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _newTask,
                    focusNode: _newTaskFocus,
                    decoration: InputDecoration(
                      hintText: l.addTaskHint,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: _addTask,
                  ),
                ),
              ],
            ),
          ],
          ),
        );
      },
    );
  }
}

class _TaskRow extends StatefulWidget {
  const _TaskRow({super.key, required this.store, required this.note, required this.task});

  final KarargahStore store;
  final Note note;
  final TaskItem task;

  @override
  State<_TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<_TaskRow> {
  late final TextEditingController _c = TextEditingController(text: widget.task.text);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    final done = widget.task.done;
    return Row(
      children: [
        Checkbox(
          value: done,
          onChanged: (_) => widget.store.toggleTask(widget.note.id, widget.task.id),
        ),
        Expanded(
          child: TextField(
            controller: _c,
            style: TextStyle(
              color: done ? c.textMuted : c.text,
              decoration: done ? TextDecoration.lineThrough : null,
            ),
            decoration: const InputDecoration(
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
            ),
            onChanged: (v) => widget.store.editTask(widget.note.id, widget.task.id, v),
          ),
        ),
        DueChip(store: widget.store, note: widget.note, task: widget.task),
        IconButton(
          tooltip: l.delete,
          icon: Icon(Icons.close, size: 18, color: c.textMuted),
          onPressed: () => widget.store.removeTask(widget.note.id, widget.task.id),
        ),
      ],
    );
  }
}

/// Notun konumu ve işlemleri (sabitle, taşı, sil).
class NoteToolbar extends StatelessWidget {
  const NoteToolbar({super.key, required this.store, required this.note, this.onDeleted, this.onClose});

  final KarargahStore store;
  final Note note;
  final VoidCallback? onDeleted;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    final path = store.pathLabel(note.parentId);
    return Row(
      children: [
        Expanded(
          child: Text(
            path.isEmpty ? l.noLocation : path,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.textMuted),
          ),
        ),
        ...noteActions(context, store, note, onDeleted: onDeleted),
        if (onClose != null)
          IconButton(
            tooltip: l.closeSide,
            icon: const Icon(Icons.close),
            onPressed: onClose,
          ),
      ],
    );
  }
}

/// Sabitle / taşı / sil düğmeleri (bilgisayar araç çubuğu ve telefon AppBar'ı ortak kullanır).
List<Widget> noteActions(
  BuildContext context,
  KarargahStore store,
  Note note, {
  VoidCallback? onDeleted,
}) {
  final l = AppLocalizations.of(context);
  return [
    IconButton(
      tooltip: note.pinned ? l.unpin : l.pin,
      onPressed: () => store.togglePin(note.id),
      icon: Icon(note.pinned ? Icons.push_pin : Icons.push_pin_outlined),
    ),
    IconButton(
      tooltip: l.history,
      icon: const Icon(Icons.history),
      onPressed: () => showHistory(context, store, note.id),
    ),
    IconButton(
      tooltip: l.moveNote,
      icon: const Icon(Icons.drive_file_move_outlined),
      onPressed: () async {
        final target = await showMovePicker(context, store, note.parentId);
        if (target != null) store.moveNote(note.id, target.isEmpty ? null : target);
      },
    ),
    PopupMenuButton<String>(
      tooltip: l.moreActions,
      icon: const Icon(Icons.more_vert),
      onSelected: (v) async {
        switch (v) {
          case 'pdf':
            await exportNotePdf(context, store, note);
          case 'docx':
            await exportNoteDocx(context, store, note);
          case 'template':
            store.saveAsTemplate(note.id);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.savedAsTemplate)));
          case 'archive':
            archiveWithUndo(context, store, note, onArchived: onDeleted);
          case 'merge':
            await mergeNoteInteractive(context, store, note, onDeleted: onDeleted);
          case 'duplicate':
            store.duplicateNote(note.id);
          case 'widget':
            final settings = SettingsScope.of(context);
            final on = settings.widgetNoteId == note.id;
            settings.setWidgetNoteId(on ? null : note.id);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(on ? l.widgetNoteRemoved : l.widgetNoteSet),
            ));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'pdf', child: ListTile(leading: const Icon(Icons.picture_as_pdf_outlined), title: Text(l.exportPdf))),
        PopupMenuItem(value: 'docx', child: ListTile(leading: const Icon(Icons.description_outlined), title: Text(l.exportDocx))),
        PopupMenuItem(value: 'template', child: ListTile(leading: const Icon(Icons.bookmark_add_outlined), title: Text(l.saveAsTemplate))),
        PopupMenuItem(value: 'duplicate', child: ListTile(leading: const Icon(Icons.copy_outlined), title: Text(l.duplicateNote))),
        if (Platform.isAndroid)
          PopupMenuItem(
            value: 'widget',
            child: ListTile(
              leading: const Icon(Icons.widgets_outlined),
              title: Text(SettingsScope.of(context).widgetNoteId == note.id ? l.widgetNoteOff : l.widgetNoteOn),
            ),
          ),
        PopupMenuItem(value: 'merge', child: ListTile(leading: const Icon(Icons.call_merge), title: Text(l.mergeNote))),
        PopupMenuItem(
          value: 'archive',
          child: ListTile(
            leading: Icon(note.archived ? Icons.unarchive_outlined : Icons.archive_outlined),
            title: Text(note.archived ? l.unarchive : l.archive),
          ),
        ),
      ],
    ),
    IconButton(
      tooltip: l.moveToTrash,
      icon: const Icon(Icons.delete_outline),
      onPressed: () {
        final messenger = ScaffoldMessenger.of(context);
        store.trashNote(note.id);
        onDeleted?.call();
        showUndoSnackBar(messenger, l.movedToTrash, l.undo, () => store.restoreNote(note.id));
      },
    ),
  ];
}


/// İmleç bir zaman damgasının üstündeyse "▶ 12:40'tan çal" düğmesi.
class _StampPlayChip extends StatelessWidget {
  const _StampPlayChip({required this.controller, required this.store, required this.noteId});

  final TextEditingController controller;
  final KarargahStore store;
  final String noteId;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, v, _) {
        final sel = v.selection;
        if (!sel.isValid || !sel.isCollapsed) return const SizedBox.shrink();
        final hit = stampAt(v.text, sel.baseOffset);
        if (hit == null) return const SizedBox.shrink();
        final (k, at) = hit;
        final audios = store.noteById(noteId)?.attachments.where((a) => a.kind == AttachmentKind.audio).toList() ?? const [];
        if (k < 1 || k > audios.length) return const SizedBox.shrink();
        final l = AppLocalizations.of(context);
        final label = formatStamp(k, at).replaceAll(RegExp(r'^\[🎙\d+ |\]$'), '');
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: () => AudioJump.instance.request(audios[k - 1].id, at),
              icon: const Icon(Icons.play_arrow),
              label: Text(l.playFromStamp(label)),
            ),
          ),
        );
      },
    );
  }
}


/// Notun altında kelime ve karakter sayısı.
class _WordCount extends StatelessWidget {
  const _WordCount({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, v, _) {
        final t = v.text.trim();
        if (t.isEmpty) return const SizedBox.shrink();
        final words = RegExp(r"[\p{L}\p{N}][\p{L}\p{N}'’\-]*", unicode: true).allMatches(t).length;
        final chars = t.replaceAll(RegExp(r'\s'), '').length;
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              l.wordCount(words, chars),
              style: TextStyle(color: c.textMuted, fontSize: 11.5),
            ),
          ),
        );
      },
    );
  }
}
