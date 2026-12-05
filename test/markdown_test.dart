import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/features/common/markdown_text.dart';

TextEditingValue sel(String text, int start, [int? end]) =>
    TextEditingValue(text: text, selection: TextSelection(baseOffset: start, extentOffset: end ?? start));

void main() {
  test('kalın: sar ve geri al', () {
    final v = toggleWrap(sel('merhaba dünya', 0, 7), '**');
    expect(v.text, '**merhaba** dünya');
    expect(v.selection.start, 2);
    expect(v.selection.end, 9);
    expect(toggleWrap(v, '**').text, 'merhaba dünya');
  });

  test('seçim yoksa iki işaret ve imleç ortada', () {
    final v = toggleWrap(sel('a ', 2), '*');
    expect(v.text, 'a **');
    expect(v.selection.baseOffset, 3);
  });

  test('satır biçimleri birbirinin yerine geçer', () {
    final cb = toggleLineStyle(sel('süt al', 2), LineStyle.checkbox);
    expect(cb.text, '- [ ] süt al');
    final q = toggleLineStyle(cb, LineStyle.quote);
    expect(q.text, '> süt al');
    expect(toggleLineStyle(q, LineStyle.quote).text, 'süt al');
  });

  test('çok satırlı numaralı liste', () {
    final v = toggleLineStyle(sel('bir\niki\nüç', 0, 10), LineStyle.numbered);
    expect(v.text, '1. bir\n2. iki\n3. üç');
  });

  test('başlık döngüsü', () {
    var v = sel('Başlık', 3);
    v = cycleHeading(v);
    expect(v.text, '# Başlık');
    v = cycleHeading(v);
    expect(v.text, '## Başlık');
    v = cycleHeading(cycleHeading(v));
    expect(v.text, 'Başlık');
  });

  test('onay kutusuna dokununca işaretlenir', () {
    const t = 'liste\n- [ ] süt';
    final v = toggleCheckboxAt(sel(t, 8), 8);
    expect(v!.text, 'liste\n- [x] süt');
    expect(toggleCheckboxAt(v, 8)!.text, t);
    expect(toggleCheckboxAt(sel(t, 13), 13), isNull);
  });

  test('satır biçimi tanıma', () {
    expect(lineStyleOf('## a').$1, LineStyle.h2);
    expect(lineStyleOf('- [x] a').$1, LineStyle.checkbox);
    expect(lineStyleOf('3) a').$1, LineStyle.numbered);
    expect(lineStyleOf('düz').$1, LineStyle.none);
  });
}
