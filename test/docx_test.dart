import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/data/repository.dart';
import 'package:karargah/data/store.dart';
import 'package:karargah/features/export/docx_export.dart';

void main() {
  test('Word belgesi: başlık, biçim, hiza ve Türkçe karakterler', () async {
    final store = KarargahStore(MemoryRepository());
    await store.load();
    final n = store.createNote(title: 'Ders <1>');
    store.updateNoteText(n.id, body: '# Giriş\n**Kalın** ve *eğik* şğüİı\n- madde\n- [x] bitti');
    store.setNoteAlign(n.id, 'justify');
    final bytes = buildNoteDocx(store, store.noteById(n.id)!);
    final zip = ZipDecoder().decodeBytes(bytes);
    final doc = utf8.decode(zip.findFile('word/document.xml')!.content as List<int>);
    expect(doc, contains('Ders &lt;1&gt;'));
    expect(doc, contains('<w:pStyle w:val="Heading1"/>'));
    expect(doc, contains('<w:b/>'));
    expect(doc, contains('şğüİı'));
    expect(doc, contains('<w:jc w:val="both"/>'));
    expect(doc, contains('☑'));
    expect(zip.findFile('[Content_Types].xml'), isNotNull);
  });
}
