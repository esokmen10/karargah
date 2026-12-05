import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/features/common/list_formatter.dart';

/// [before] metninde imleç sonda iken Enter'a basılır.
TextEditingValue enter(String before, {String after = ''}) {
  final old = TextEditingValue(
    text: before + after,
    selection: TextSelection.collapsed(offset: before.length),
  );
  final typed = TextEditingValue(
    text: '$before\n$after',
    selection: TextSelection.collapsed(offset: before.length + 1),
  );
  return const ListContinuationFormatter().formatEditUpdate(old, typed);
}

void main() {
  test('numara devam eder', () {
    final v = enter('Alışveriş\n1. süt');
    expect(v.text, 'Alışveriş\n1. süt\n2. ');
    expect(v.selection.baseOffset, v.text.length);
    expect(enter('9) bir').text, '9) bir\n10) ');
  });

  test('harf devam eder', () {
    expect(enter('a. elma').text, 'a. elma\nb. ');
    expect(enter('B) armut').text, 'B) armut\nC) ');
  });

  test('madde işareti ve girinti korunur', () {
    expect(enter('  - bir').text, '  - bir\n  - ');
    expect(enter('• iki').text, '• iki\n• ');
  });

  test('onay kutusu listesi boş kutuyla devam eder', () {
    expect(enter('- [x] süt').text, '- [x] süt\n- [ ] ');
  });

  test('boş maddede Enter listeyi bitirir', () {
    final v = enter('1. süt\n2. ');
    expect(v.text, '1. süt\n');
    expect(v.selection.baseOffset, v.text.length);
  });

  test('düz yazıya ve ortadaki satıra dokunmaz', () {
    expect(enter('Merhaba').text, 'Merhaba\n');
    expect(enter('1. süt', after: '\nsonra').text, '1. süt\n2. \nsonra');
    expect(enter('2026. yıl').text, '2026. yıl\n');
  });
}
