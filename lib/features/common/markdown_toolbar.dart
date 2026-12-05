import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/karargah_colors.dart';
import 'markdown_text.dart';

/// Not metninin üstündeki küçük biçim çubuğu.
class MarkdownToolbar extends StatelessWidget {
  const MarkdownToolbar({super.key, required this.controller, required this.onChanged, this.trailing});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// Sağa eklenecek ek düğmeler (ör. ek ekle).
  final List<Widget>? trailing;

  void _apply(TextEditingValue Function(TextEditingValue) f) {
    final next = f(controller.value);
    controller.value = next;
    onChanged(next.text);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = KarargahColors.of(context);
    Widget btn(String tip, Widget icon, TextEditingValue Function(TextEditingValue) f) => IconButton(
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          color: c.textMuted,
          icon: icon,
          onPressed: () => _apply(f),
        );
    Widget letter(String s, {FontWeight? w, FontStyle? st, TextDecoration? d}) => Text(
          s,
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontSize: 16, fontWeight: w, fontStyle: st, decoration: d, color: c.textMuted),
        );
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            btn(l.fmtBold, letter('B', w: FontWeight.w800), (v) => toggleWrap(v, '**')),
            btn(l.fmtItalic, letter('I', st: FontStyle.italic, w: FontWeight.w600), (v) => toggleWrap(v, '*')),
            btn(l.fmtStrike, letter('S', d: TextDecoration.lineThrough, w: FontWeight.w600),
                (v) => toggleWrap(v, '~~')),
            btn(l.fmtHeading, letter('H', w: FontWeight.w800), cycleHeading),
            btn(l.fmtQuote, const Icon(Icons.format_quote), (v) => toggleLineStyle(v, LineStyle.quote)),
            btn(l.fmtCheckbox, const Icon(Icons.check_box_outlined),
                (v) => toggleLineStyle(v, LineStyle.checkbox)),
            btn(l.fmtBullet, const Icon(Icons.format_list_bulleted),
                (v) => toggleLineStyle(v, LineStyle.bullet)),
            btn(l.fmtNumbered, const Icon(Icons.format_list_numbered),
                (v) => toggleLineStyle(v, LineStyle.numbered)),
            btn(l.fmtCode, const Icon(Icons.code), (v) => toggleWrap(v, '`')),
            ...?trailing,
          ],
        ),
      ),
    );
  }
}

/// Metin alanında Ctrl/Cmd+B, Ctrl/Cmd+I, Ctrl/Cmd+Shift+X kısayolları.
Map<ShortcutActivator, VoidCallback> markdownShortcuts(
  TextEditingController controller,
  ValueChanged<String> onChanged,
) {
  void apply(TextEditingValue Function(TextEditingValue) f) {
    final next = f(controller.value);
    controller.value = next;
    onChanged(next.text);
  }

  return {
    const SingleActivator(LogicalKeyboardKey.keyB, control: true): () => apply((v) => toggleWrap(v, '**')),
    const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () => apply((v) => toggleWrap(v, '**')),
    const SingleActivator(LogicalKeyboardKey.keyI, control: true): () => apply((v) => toggleWrap(v, '*')),
    const SingleActivator(LogicalKeyboardKey.keyI, meta: true): () => apply((v) => toggleWrap(v, '*')),
    const SingleActivator(LogicalKeyboardKey.keyX, control: true, shift: true): () =>
        apply((v) => toggleWrap(v, '~~')),
    const SingleActivator(LogicalKeyboardKey.keyX, meta: true, shift: true): () =>
        apply((v) => toggleWrap(v, '~~')),
  };
}
