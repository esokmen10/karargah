import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../common/markdown_text.dart';
import 'pdf_export.dart' show deliverExport, safeFileName;

/// Notu Word (.docx) belgesi olarak dışa aktarır.
Future<void> exportNoteDocx(BuildContext context, KarargahStore store, Note note) async {
  final l = AppLocalizations.of(context);
  await deliverExport(
    context,
    build: () async => buildNoteDocx(store, note, untitled: l.untitledNote),
    name: '${safeFileName(note.title.trim().isEmpty ? l.untitledNote : note.title)}.docx',
    mime: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  );
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    // XML 1.0'da geçersiz denetim karakterlerini at.
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

final _inline = RegExp(
  r'(\*\*)(?=\S)(.+?)(?<=\S)\*\*'
  r'|(~~)(?=\S)(.+?)(?<=\S)~~'
  r'|(`)([^`\n]+)`'
  r'|(?<![\*\w])(\*)(?=[^\s*])(.+?)(?<=[^\s*])\*(?![\*\w])'
  r'|(?<![_\w])(_)(?=[^\s_])(.+?)(?<=[^\s_])_(?![_\w])',
);

String _run(String text, {bool b = false, bool i = false, bool strike = false, bool code = false, String? color}) {
  if (text.isEmpty) return '';
  final props = StringBuffer();
  if (b) props.write('<w:b/>');
  if (i) props.write('<w:i/>');
  if (strike) props.write('<w:strike/>');
  if (code) props.write('<w:rFonts w:ascii="Consolas" w:hAnsi="Consolas" w:cs="Consolas"/><w:shd w:val="clear" w:fill="EEEEEE"/>');
  if (color != null) props.write('<w:color w:val="$color"/>');
  final rpr = props.isEmpty ? '' : '<w:rPr>$props</w:rPr>';
  return '<w:r>$rpr<w:t xml:space="preserve">${_esc(text)}</w:t></w:r>';
}

/// **kalın**, *italik*, ~~çizili~~ ve `kod` işaretlerini Word biçimine çevirir.
String _runs(String s, {bool bold = false, String? color}) {
  final out = StringBuffer();
  var pos = 0;
  for (final m in _inline.allMatches(s)) {
    if (m.start > pos) out.write(_run(s.substring(pos, m.start), b: bold, color: color));
    String marker = '', inner = m[0]!;
    for (var g = 1; g < m.groupCount; g += 2) {
      if (m[g] != null) {
        marker = m[g]!;
        inner = m[g + 1]!;
        break;
      }
    }
    out.write(switch (marker) {
      '**' => _run(inner, b: true, color: color),
      '~~' => _run(inner, b: bold, strike: true, color: color),
      '`' => _run(inner, b: bold, code: true, color: color),
      _ => _run(inner, b: bold, i: true, color: color),
    });
    pos = m.end;
  }
  if (pos < s.length) out.write(_run(s.substring(pos), b: bold, color: color));
  return out.toString();
}

String _jc(String align) => switch (align) {
      'center' => 'center',
      'right' => 'right',
      'justify' => 'both',
      _ => 'left',
    };

String _para(String runs, {String? style, String align = 'left', int indentTwips = 0, int hangingTwips = 0}) {
  final ppr = StringBuffer();
  if (style != null) ppr.write('<w:pStyle w:val="$style"/>');
  if (indentTwips > 0) ppr.write('<w:ind w:left="$indentTwips" w:hanging="$hangingTwips"/>');
  ppr.write('<w:jc w:val="${_jc(align)}"/>');
  return '<w:p><w:pPr>$ppr</w:pPr>$runs</w:p>';
}

/// Word belgesinin baytları (test edilebilsin diye ayrı).
List<int> buildNoteDocx(KarargahStore store, Note note, {String untitled = 'Adsız not'}) {
  final align = note.align;
  final body = StringBuffer();
  final title = note.title.trim().isEmpty ? untitled : note.title.trim();
  body.write(_para(_run(title), style: 'Title', align: align));
  final path = store.pathLabel(note.parentId);
  if (path.isNotEmpty) body.write(_para(_run(path, color: '6B6B66'), align: align));

  for (final line in note.body.split('\n')) {
    if (line.trim().isEmpty) {
      body.write('<w:p/>');
      continue;
    }
    final (kind, len) = lineStyleOf(line);
    final rest = line.substring(len);
    final indent = line.length - line.trimLeft().length;
    switch (kind) {
      case LineStyle.h1:
        body.write(_para(_runs(rest), style: 'Heading1', align: align));
      case LineStyle.h2:
        body.write(_para(_runs(rest), style: 'Heading2', align: align));
      case LineStyle.h3:
        body.write(_para(_runs(rest), style: 'Heading3', align: align));
      case LineStyle.quote:
        body.write(_para(_runs(rest, color: '6B6B66'), style: 'Quote', align: align));
      case LineStyle.checkbox:
        final m = MarkdownController.checkbox.firstMatch(line)!;
        final done = m[3] != ' ';
        body.write(_para('${_run(done ? '☑\t' : '☐\t')}${_runs(rest)}',
            align: align, indentTwips: 360 + indent * 180, hangingTwips: 360));
      case LineStyle.bullet:
        body.write(_para('${_run('•\t')}${_runs(rest)}', align: align, indentTwips: 360 + indent * 180, hangingTwips: 360));
      case LineStyle.numbered:
        final marker = line.substring(0, len).trim();
        body.write(_para('${_run('$marker\t')}${_runs(rest)}',
            align: align, indentTwips: 420 + indent * 180, hangingTwips: 420));
      case LineStyle.none:
        body.write(_para(_runs(line), align: align));
    }
  }

  if (note.tasks.isNotEmpty) {
    body.write(_para(_run('Yapılacaklar'), style: 'Heading2', align: align));
    for (final t in note.tasks) {
      body.write(_para(_run('${t.done ? '☑' : '☐'}\t${t.text}', strike: t.done),
          align: align, indentTwips: 360, hangingTwips: 360));
    }
  }
  if (note.attachments.isNotEmpty) {
    body.write(_para(_run('Ekler'), style: 'Heading2', align: align));
    for (final a in note.attachments) {
      body.write(_para(_run('•\t${a.name}'), align: align, indentTwips: 360, hangingTwips: 360));
    }
  }

  const ns = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"';
  final document = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document $ns><w:body>$body'
      '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1417" w:right="1417" w:bottom="1417" w:left="1417" w:header="708" w:footer="708" w:gutter="0"/>'
      '</w:sectPr></w:body></w:document>';

  String heading(String id, String name, int size) => '<w:style w:type="paragraph" w:styleId="$id">'
      '<w:name w:val="$name"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:keepNext/><w:spacing w:before="240" w:after="80"/></w:pPr>'
      '<w:rPr><w:b/><w:sz w:val="$size"/><w:szCs w:val="$size"/></w:rPr></w:style>';
  final styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles $ns>'
      '<w:docDefaults><w:rPrDefault><w:rPr>'
      '<w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman" w:cs="Times New Roman" w:eastAsia="Times New Roman"/>'
      '<w:sz w:val="24"/><w:szCs w:val="24"/><w:lang w:val="tr-TR"/></w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:spacing w:after="80" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault>'
      '</w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
      '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/>'
      '<w:next w:val="Normal"/><w:qFormat/><w:pPr><w:spacing w:after="120"/></w:pPr>'
      '<w:rPr><w:b/><w:sz w:val="36"/><w:szCs w:val="36"/></w:rPr></w:style>'
      '${heading('Heading1', 'heading 1', 32)}${heading('Heading2', 'heading 2', 28)}${heading('Heading3', 'heading 3', 26)}'
      '<w:style w:type="paragraph" w:styleId="Quote"><w:name w:val="Quote"/><w:basedOn w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:ind w:left="567"/><w:pBdr><w:left w:val="single" w:sz="12" w:space="8" w:color="0F6B5C"/></w:pBdr></w:pPr>'
      '<w:rPr><w:i/></w:rPr></w:style>'
      '</w:styles>';

  const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '</Types>';
  const rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="word/document.xml"/></Relationships>';
  const docRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
      'Target="styles.xml"/></Relationships>';

  final archive = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('[Content_Types].xml', contentTypes);
  add('_rels/.rels', rels);
  add('word/document.xml', document);
  add('word/styles.xml', styles);
  add('word/_rels/document.xml.rels', docRels);
  final List<int>? zip = ZipEncoder().encode(archive);
  return zip ?? const <int>[];
}
