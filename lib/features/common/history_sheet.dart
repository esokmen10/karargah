import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/karargah_colors.dart';
import 'formatting.dart';

/// Notun eski sürümlerini listeler; birine dokununca önizleme ve "Bu sürüme dön".
Future<void> showHistory(BuildContext context, KarargahStore store, String noteId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _HistorySheet(store: store, noteId: noteId),
  );
}

class _HistorySheet extends StatelessWidget {
  const _HistorySheet({required this.store, required this.noteId});

  final KarargahStore store;
  final String noteId;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Text(l.historyTitle, style: Theme.of(context).textTheme.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(l.historyInfo, style: TextStyle(color: c.textMuted, fontSize: 12)),
            ),
            Flexible(
              child: FutureBuilder<List<NoteVersion>>(
                future: store.historyOf(noteId),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final versions = snap.data!;
                  if (versions.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                      child: Text(l.historyEmpty, style: TextStyle(color: c.textMuted)),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: versions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, i) {
                      final v = versions[i];
                      final snippet = v.body.trim().replaceAll(RegExp(r'\s+'), ' ');
                      return Card(
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: c.border),
                        ),
                        child: ListTile(
                          leading: Icon(Icons.history, color: c.textMuted),
                          title: Text(
                            '${formatWhen(context, v.at)} · ${v.title.trim().isEmpty ? l.untitledNote : v.title.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            [
                              if (snippet.isNotEmpty) snippet,
                              if (v.tasks.isNotEmpty) l.versionTasks(v.tasks.length),
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.textMuted),
                          ),
                          onTap: () => _preview(context, v),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _preview(BuildContext context, NoteVersion v) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(v.title.trim().isEmpty ? l.untitledNote : v.title.trim()),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatWhen(ctx, v.at), style: Theme.of(ctx).textTheme.bodySmall),
                const SizedBox(height: 12),
                SelectableText(v.body),
                if (v.tasks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (final t in v.tasks)
                    Row(children: [
                      Icon(t.done ? Icons.check_box : Icons.check_box_outline_blank, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t.text)),
                    ]),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.close)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.restoreVersion)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    store.restoreVersion(noteId, v);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.versionRestored)));
  }
}
