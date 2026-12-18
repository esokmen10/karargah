import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:url_launcher/url_launcher.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../common/markdown_text.dart';

/// Notu PDF yapar. Telefonda paylaşma menüsü açılır; bilgisayarda İndirilenler
/// klasörüne kaydedilip açılır.
Future<void> exportNotePdf(BuildContext context, KarargahStore store, Note note) async {
  final l = AppLocalizations.of(context);
  await deliverExport(
    context,
    build: () => buildNotePdf(store, note),
    name: '${safeFileName(note.title.trim().isEmpty ? l.untitledNote : note.title)}.pdf',
    mime: 'application/pdf',
  );
}

/// Dışa aktarılan dosyayı teslim eder: telefonda paylaşma menüsü, bilgisayarda
/// İndirilenler'e kaydedip açar.
Future<void> deliverExport(
  BuildContext context, {
  required Future<List<int>> Function() build,
  required String name,
  required String mime,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final box = context.findRenderObject() as RenderBox?;
  final dot = name.lastIndexOf('.');
  final stem = name.substring(0, dot), ext = name.substring(dot);
  try {
    final bytes = await build();
    if (Platform.isAndroid) {
      final dir = await Directory.systemTemp.createTemp('karargah-disa');
      final f = File('${dir.path}/$name');
      await f.writeAsBytes(bytes);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(f.path, name: name, mimeType: mime)],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } else {
      final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
      var f = File('${dir.path}/$name');
      var i = 2;
      while (await f.exists()) {
        f = File('${dir.path}/$stem ($i)$ext');
        i++;
      }
      await f.writeAsBytes(bytes);
      messenger.showSnackBar(SnackBar(content: Text(l.pdfSaved(f.path))));
      await launchUrl(Uri.file(f.path));
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('${l.pdfFailed}\n$e')));
  }
}

String safeFileName(String s) {
  final t = s.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > 80 ? t.substring(0, 80).trim() : t;
}

Future<pw.Font> _font(String file) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$file'));

const _ink = PdfColor.fromInt(0xFF1D1D1B);
const _muted = PdfColor.fromInt(0xFF6B6B66);
const _accent = PdfColor.fromInt(0xFF0F6B5C);

Future<List<int>> buildNotePdf(KarargahStore store, Note note) async {
  final regular = await _font('Inter-Regular.ttf');
  final bold = await _font('Inter-Bold.ttf');
  final mono = await _font('IBMPlexMono-Regular.ttf');
  final doc = pw.Document(title: note.title, creator: 'Karargâh');
  final base = pw.TextStyle(font: regular, fontBold: bold, fontSize: 11, color: _ink, lineSpacing: 2);

  final body = <pw.Widget>[];
  for (final line in note.body.split('\n')) {
    body.add(_line(line, base, bold, mono, _pdfAlign(note.align)));
  }

  final images = <pw.Widget>[];
  final files = <String>[];
  for (final a in note.attachments) {
    final path = store.attachmentPath(a);
    if (a.kind == AttachmentKind.image && path != null && File(path).existsSync()) {
      try {
        final img = pw.MemoryImage(await File(path).readAsBytes());
        images.add(pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 10),
          child: pw.Image(img, height: 320, fit: pw.BoxFit.contain),
        ));
        continue;
      } catch (_) {}
    }
    files.add(a.name);
  }

  final path = store.pathLabel(note.parentId);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(48, 48, 48, 48),
    theme: pw.ThemeData.withFont(base: regular, bold: bold, italic: regular, boldItalic: bold),
    footer: (ctx) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}', style: base.copyWith(fontSize: 8, color: _muted)),
    ),
    build: (ctx) => [
      pw.Text(
        note.title.trim().isEmpty ? ' ' : note.title.trim(),
        style: base.copyWith(font: bold, fontSize: 20),
      ),
      pw.SizedBox(height: 4),
      pw.Text(
        [if (path.isNotEmpty) path, _date(note.updatedAt)].join('  ·  '),
        style: base.copyWith(fontSize: 9, color: _muted),
      ),
      pw.Divider(color: PdfColors.grey300, height: 18),
      ...body,
      if (note.tasks.isNotEmpty) ...[
        pw.SizedBox(height: 14),
        pw.Text('Yapılacaklar', style: base.copyWith(font: bold, fontSize: 13)),
        pw.SizedBox(height: 6),
        for (final t in note.tasks)
          _check(t.done, [
            pw.TextSpan(text: t.text),
            if (t.due != null) pw.TextSpan(text: '   (${_day(t.due!)})', style: base.copyWith(color: _muted)),
          ], base),
      ],
      if (images.isNotEmpty) ...[pw.SizedBox(height: 14), ...images],
      if (files.isNotEmpty) ...[
        pw.SizedBox(height: 14),
        pw.Text('Ekler', style: base.copyWith(font: bold, fontSize: 13)),
        for (final f in files) pw.Bullet(text: f, style: base),
      ],
    ],
  ));
  return doc.save();
}

String _date(DateTime d) {
  final l = d.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(l.day)}.${two(l.month)}.${l.year} ${two(l.hour)}:${two(l.minute)}';
}

String _day(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

pw.Widget _check(bool done, List<pw.InlineSpan> spans, pw.TextStyle base) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 3),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: 9,
          height: 9,
          margin: const pw.EdgeInsets.only(top: 2, right: 8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _accent, width: 1),
            color: done ? _accent : null,
          ),
        ),
        pw.Expanded(
          child: pw.RichText(
            text: pw.TextSpan(
              style: done ? base.copyWith(color: _muted, decoration: pw.TextDecoration.lineThrough) : base,
              children: spans,
            ),
          ),
        ),
      ],
    ),
  );
}

final _inline = RegExp(
  r'(\*\*)(?=\S)(.+?)(?<=\S)\*\*'
  r'|(~~)(?=\S)(.+?)(?<=\S)~~'
  r'|(`)([^`\n]+)`'
  r'|(?<![\*\w])(\*)(?=[^\s*])(.+?)(?<=[^\s*])\*(?![\*\w])'
  r'|(?<![_\w])(_)(?=[^\s_])(.+?)(?<=[^\s_])_(?![_\w])',
);

/// Satırdaki **kalın**, *italik*, ~~çizili~~ ve `kod` işaretlerini PDF biçimine çevirir.
List<pw.InlineSpan> _spans(String s, pw.TextStyle style, pw.Font bold, pw.Font mono) {
  final out = <pw.InlineSpan>[];
  var pos = 0;
  for (final m in _inline.allMatches(s)) {
    if (m.start > pos) out.add(pw.TextSpan(text: s.substring(pos, m.start), style: style));
    String marker = '', inner = m[0]!;
    for (var g = 1; g < m.groupCount; g += 2) {
      if (m[g] != null) {
        marker = m[g]!;
        inner = m[g + 1]!;
        break;
      }
    }
    out.add(pw.TextSpan(
      text: inner,
      style: switch (marker) {
        '**' => style.copyWith(font: bold),
        '~~' => style.copyWith(decoration: pw.TextDecoration.lineThrough),
        '`' => style.copyWith(font: mono, background: const pw.BoxDecoration(color: PdfColors.grey200)),
        _ => style.copyWith(fontStyle: pw.FontStyle.italic, color: _muted),
      },
    ));
    pos = m.end;
  }
  if (pos < s.length) out.add(pw.TextSpan(text: s.substring(pos), style: style));
  return out;
}

pw.TextAlign _pdfAlign(String a) => switch (a) {
      'center' => pw.TextAlign.center,
      'right' => pw.TextAlign.right,
      'justify' => pw.TextAlign.justify,
      _ => pw.TextAlign.left,
    };

pw.Widget _line(String line, pw.TextStyle base, pw.Font bold, pw.Font mono, [pw.TextAlign align = pw.TextAlign.left]) {
  if (line.trim().isEmpty) return pw.SizedBox(height: 6);
  final (kind, len) = lineStyleOf(line);
  final rest = line.substring(len);
  pw.Widget rich(pw.TextStyle st) => pw.SizedBox(
        width: double.infinity,
        child: pw.RichText(textAlign: align, text: pw.TextSpan(style: st, children: _spans(rest, st, bold, mono))),
      );
  switch (kind) {
    case LineStyle.h1:
    case LineStyle.h2:
    case LineStyle.h3:
      final size = switch (kind) { LineStyle.h1 => 17.0, LineStyle.h2 => 14.5, _ => 12.5 };
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8, bottom: 3),
        child: rich(base.copyWith(font: bold, fontSize: size)),
      );
    case LineStyle.quote:
      return pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 2),
        padding: const pw.EdgeInsets.only(left: 8),
        decoration: const pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: _accent, width: 2))),
        child: rich(base.copyWith(color: _muted)),
      );
    case LineStyle.checkbox:
      final m = MarkdownController.checkbox.firstMatch(line)!;
      return _check(m[3] != ' ', _spans(rest, base, bold, mono), base);
    case LineStyle.bullet:
    case LineStyle.numbered:
      final marker = line.substring(0, len).trim();
      final indent = line.length - line.trimLeft().length;
      return pw.Padding(
        padding: pw.EdgeInsets.only(left: 6.0 + indent * 4, bottom: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 18,
              child: pw.Text(kind == LineStyle.bullet ? '•' : marker, style: base.copyWith(color: _accent)),
            ),
            pw.Expanded(child: rich(base)),
          ],
        ),
      );
    case LineStyle.none:
      return pw.Padding(padding: const pw.EdgeInsets.only(bottom: 2), child: rich(base));
  }
}
