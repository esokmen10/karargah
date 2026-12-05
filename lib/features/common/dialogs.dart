import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../data/templates.dart';
import '../../l10n/app_localizations.dart';
import 'formatting.dart';

/// "Yeni oluştur" penceresinin sonucu.
class CreateResult {
  CreateResult.folder(Folder this.folder) : note = null;
  CreateResult.note(Note this.note) : folder = null;
  final Folder? folder;
  final Note? note;
}

/// Ne oluşturulacağı: `null` = not.
Future<CreateResult?> showCreateDialog(
  BuildContext context,
  KarargahStore store, {
  NodeKind? kind,
  String? parentId,
}) {
  return showDialog<CreateResult>(
    context: context,
    builder: (_) => _CreateDialog(store: store, kind: kind, parentId: parentId),
  );
}

class _CreateDialog extends StatefulWidget {
  const _CreateDialog({required this.store, this.kind, this.parentId});

  final KarargahStore store;
  final NodeKind? kind;
  final String? parentId;

  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

/// `_noteKind` = "Not" seçeneği.
const _noteKind = 'note';

class _CreateDialogState extends State<_CreateDialog> {
  late String _kind = widget.kind?.name ?? _noteKind;
  // Not için yer verilmemişse varsayılan: Hızlı Notlar.
  late String? _parentId =
      widget.parentId ?? (widget.kind == null ? widget.store.defaultNoteParent : null);
  final _name = TextEditingController();
  int _color = 0;

  /// Seçili şablon: `b:kimlik` hazır şablon, `u:kimlik` kendi şablonun, null boş not.
  String? _template;

  KarargahStore get store => widget.store;

  NodeKind? get _nodeKind =>
      _kind == _noteKind ? null : NodeKind.values.byName(_kind);

  /// Seçili türe uygun konumlar.
  List<Folder> get _parents {
    final all = <Folder>[];
    void walk(String? pid) {
      for (final f in store.childFolders(pid)) {
        all.add(f);
        walk(f.id);
      }
    }

    walk(null);
    switch (_nodeKind) {
      case NodeKind.project:
        return const [];
      case NodeKind.folder:
      case null:
        return all;
    }
  }

  void _fixParent() {
    final options = _parents;
    final k = _nodeKind;
    if (k == NodeKind.project) {
      _parentId = null;
    } else if (k == null) {
      if (_parentId != null && options.every((f) => f.id != _parentId)) {
        _parentId = null;
      }
    } else if (options.every((f) => f.id != _parentId)) {
      _parentId = options.isEmpty ? null : options.first.id;
    }
  }

  @override
  void initState() {
    super.initState();
    _fixParent();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _canCreate {
    final k = _nodeKind;
    if (k == null) return true;
    if (_name.text.trim().isEmpty) return false;
    return store.canPlace(k, _parentId);
  }

  void _submit() {
    if (!_canCreate) return;
    final k = _nodeKind;
    if (k == null) {
      final typed = _name.text.trim();
      final t = _template;
      final Note n;
      if (t == null) {
        n = store.createNote(parentId: _parentId, title: typed);
      } else {
        final now = store.today;
        final String title, body;
        List<String> tasks = const [];
        if (t.startsWith('b:')) {
          final b = builtInTemplates.firstWhere((x) => 'b:${x.id}' == t);
          title = fillTemplate(b.title, now);
          body = fillTemplate(b.body, now);
          tasks = b.tasks;
        } else {
          final u = store.noteById(t.substring(2))!;
          title = fillTemplate(u.title, now);
          body = fillTemplate(u.body, now);
          tasks = [for (final x in u.tasks) x.text];
        }
        n = store.createFromTemplate(
          parentId: _parentId,
          title: typed.isEmpty ? title : typed,
          body: body,
          tasks: tasks,
        );
      }
      Navigator.pop(context, CreateResult.note(n));
    } else {
      final f = store.createFolder(
        kind: k,
        name: _name.text,
        parentId: _parentId,
        colorIndex: _color,
      );
      Navigator.pop(context, CreateResult.folder(f));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final k = _nodeKind;
    final parents = _parents;
    final blocked = k != null && k != NodeKind.project && parents.isEmpty;

    return AlertDialog(
      title: Text(l.createTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: NodeKind.project.name, label: Text(l.kindProject)),
                  ButtonSegment(value: NodeKind.folder.name, label: Text(l.kindFolder)),
                  ButtonSegment(value: _noteKind, label: Text(l.kindNote)),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() {
                  _kind = s.first;
                  _fixParent();
                }),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: k == null ? l.noteTitleLabel : l.nameLabel,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              ),
              if (k == null) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: _template,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l.templateLabel),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(l.templateNone)),
                    for (final u in store.userTemplates)
                      DropdownMenuItem<String?>(
                        value: 'u:${u.id}',
                        child: Text('★ ${u.title.trim().isEmpty ? l.untitledNote : u.title}',
                            overflow: TextOverflow.ellipsis),
                      ),
                    for (final b in builtInTemplates)
                      DropdownMenuItem<String?>(value: 'b:${b.id}', child: Text(b.name)),
                  ],
                  onChanged: (v) => setState(() => _template = v),
                ),
              ],
              if (k != NodeKind.project) ...[
                const SizedBox(height: 16),
                if (blocked)
                  Text(
                    l.folderNeedsParent,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  )
                else ...[
                  if (k == null) _QuickPlaces(
                    store: store,
                    selected: _parentId,
                    onSelected: (id) => setState(() => _parentId = id),
                  ),
                  DropdownButtonFormField<String?>(
                    key: ValueKey('$_kind-$_parentId'),
                    initialValue: _parentId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l.whereLabel),
                    items: [
                      if (k == null)
                        DropdownMenuItem<String?>(value: null, child: Text(l.noLocation)),
                      for (final f in parents)
                        DropdownMenuItem<String?>(
                          value: f.id,
                          child: Text(
                            store.pathLabel(f.id),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _parentId = v),
                  ),
                ],
              ],
              if (k == NodeKind.project) ...[
                const SizedBox(height: 16),
                Text(l.colorLabel, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                ColorPicker(
                  selected: _color,
                  onSelected: (i) => setState(() => _color = i),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: _canCreate ? _submit : null,
          child: Text(l.create),
        ),
      ],
    );
  }
}

class ColorPicker extends StatelessWidget {
  const ColorPicker({super.key, required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < projectColors.length; i++)
          Semantics(
            button: true,
            selected: i == selected,
            label: '${i + 1}',
            child: InkWell(
              onTap: () => onSelected(i),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: projectColors[i],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: i == selected
                        ? Theme.of(context).colorScheme.onSurface
                        : Colors.transparent,
                    width: 2.5,
                  ),
                ),
                child: i == selected
                    ? const Icon(Icons.check, color: Colors.white, size: 18)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// Tek satırlık metin sorar (yeniden adlandırma).
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initial = '',
}) {
  final l = AppLocalizations.of(context);
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(labelText: l.nameLabel),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(l.save)),
      ],
    ),
  );
}

Future<int?> showColorPrompt(BuildContext context, int current) {
  final l = AppLocalizations.of(context);
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.changeColor),
      content: ColorPicker(
        selected: current,
        onSelected: (i) => Navigator.pop(ctx, i),
      ),
    ),
  );
}

Future<bool> showConfirm(BuildContext context, String message, {String? action}) async {
  final l = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action ?? l.deleteForever),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Notu başka bir konuma taşımak için seçim penceresi.
/// Dönen değer: `''` = konumsuz, aksi hâlde klasör kimliği; `null` = vazgeçildi.
Future<String?> showMovePicker(BuildContext context, KarargahStore store, String? current) {
  final l = AppLocalizations.of(context);
  final all = <Folder>[];
  void walk(String? pid) {
    for (final f in store.childFolders(pid)) {
      all.add(f);
      walk(f.id);
    }
  }

  walk(null);
  return showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(l.moveNote),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, ''),
          child: Row(children: [
            const Icon(Icons.inbox_outlined, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(l.noLocation)),
            if (current == null) const Icon(Icons.check, size: 18),
          ]),
        ),
        for (final f in all)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, f.id),
            child: Row(children: [
              SizedBox(width: 16.0 * (store.pathOf(f.id).length - 1)),
              FolderGlyph(folder: f),
              const SizedBox(width: 10),
              Expanded(child: Text(f.name, overflow: TextOverflow.ellipsis)),
              if (current == f.id) const Icon(Icons.check, size: 18),
            ]),
          ),
      ],
    ),
  );
}


/// Yeni not için tek dokunuşluk yer önerileri: Hızlı Notlar ve son kullanılan klasörler.
class _QuickPlaces extends StatelessWidget {
  const _QuickPlaces({required this.store, required this.selected, required this.onSelected});

  final KarargahStore store;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final places = <Folder>[?store.quickNotes, ...store.recentFolders()];
    if (places.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.quickPlaces, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in places)
                ChoiceChip(
                  label: Text(f.name, overflow: TextOverflow.ellipsis),
                  avatar: Icon(
                    f.id == KarargahStore.quickNotesId ? Icons.bolt : Icons.folder_outlined,
                    size: 16,
                  ),
                  selected: selected == f.id,
                  onSelected: (_) => onSelected(f.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}


/// Not seçme penceresi (aramalı). Seçilen notun kimliğini döndürür.
Future<String?> showNotePicker(BuildContext context, KarargahStore store, {String? exclude, required String title}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NotePicker(store: store, exclude: exclude, title: title),
  );
}

class _NotePicker extends StatefulWidget {
  const _NotePicker({required this.store, required this.exclude, required this.title});

  final KarargahStore store;
  final String? exclude;
  final String title;

  @override
  State<_NotePicker> createState() => _NotePickerState();
}

class _NotePickerState extends State<_NotePicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final notes = widget.store.search(_q).where((n) => n.id != widget.exclude).take(60).toList();
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        height: 420,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(hintText: l.searchHint, prefixIcon: const Icon(Icons.search)),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: notes.isEmpty
                  ? Center(child: Text(l.noResults))
                  : ListView.builder(
                      itemCount: notes.length,
                      itemBuilder: (_, i) {
                        final n = notes[i];
                        final path = widget.store.pathLabel(n.parentId);
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.description_outlined),
                          title: Text(n.title.trim().isEmpty ? l.untitledNote : n.title,
                              overflow: TextOverflow.ellipsis),
                          subtitle: path.isEmpty ? null : Text(path, overflow: TextOverflow.ellipsis),
                          onTap: () => Navigator.pop(context, n.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel))],
    );
  }
}


/// Küçük hızlı not kutusu: yazılanı Hızlı Notlar'a kaydeder. Kaydedildiyse true.
Future<bool> showQuickNoteDialog(BuildContext context, KarargahStore store) async {
  final ctrl = TextEditingController();
  final l = AppLocalizations.of(context);
  bool save(BuildContext ctx) {
    final text = ctrl.text.trim();
    if (text.isEmpty) return false;
    final lines = text.split('\n');
    final first = lines.first.trim();
    final title = first.length > 80 ? '${first.substring(0, 80)}…' : first;
    final n = store.createNote(parentId: store.defaultNoteParent, title: title);
    final rest = lines.length > 1 || first.length > 80 ? text : '';
    if (rest.isNotEmpty) store.updateNoteText(n.id, body: rest);
    Navigator.of(ctx).pop(true);
    return true;
  }

  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () => save(ctx),
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): () => save(ctx),
      },
      child: AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.bolt, size: 20),
            const SizedBox(width: 8),
            Text(l.quickNoteWindowTitle),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            minLines: 4,
            maxLines: 10,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(hintText: l.quickNoteHint),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => save(ctx), child: Text(l.quickNoteSave)),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return r ?? false;
}
