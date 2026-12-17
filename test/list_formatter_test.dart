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

  group('Satır başı büyük harf', () {
    const f = SentenceStartFormatter();
    TextEditingValue type(String before, String ch) {
      final old = TextEditingValue(text: before, selection: TextSelection.collapsed(offset: before.length));
      final nv = TextEditingValue(text: before + ch, selection: TextSelection.collapsed(offset: before.length + 1));
      return f.formatEditUpdate(old, nv);
    }

    test('Enter sonrası ilk harf büyür, Türkçe i → İ', () {
      expect(type('Merhaba\n', 'd').text, 'Merhaba\nD');
      expect(type('Merhaba\n', 'i').text, 'Merhaba\nİ');
      expect(type('', 'a').text, 'A');
    });
    test('Madde işaretinden sonra da büyür', () {
      expect(type('- ', 'e').text, '- E');
      expect(type('2. ', 'ş').text, '2. Ş');
      expect(type('- [ ] ', 'a').text, '- [ ] A');
    });
    test('Satır ortasında dokunmaz', () {
      expect(type('Merhaba d', 'u').text, 'Merhaba du');
      expect(type('Merhaba\n', '1').text, 'Merhaba\n1');
    });
  });

  group('Zaman damgası', () {
    TextEditingValue type(TimestampFormatter f, String before, String ch) {
      final old = TextEditingValue(text: before, selection: TextSelection.collapsed(offset: before.length));
      final nv = TextEditingValue(text: before + ch, selection: TextSelection.collapsed(offset: before.length + 1));
      return f.formatEditUpdate(old, nv);
    }

    test('Kayıt sürerken yeni satırın başına zaman eklenir', () {
      final f = TimestampFormatter(() => formatStamp(1, const Duration(minutes: 12, seconds: 40)));
      expect(type(f, 'Ders\n', 'A').text, 'Ders\n[🎙1 12:40] A');
      expect(type(f, '- ', 'B').text, '- [🎙1 12:40] B');
      expect(type(f, 'Ders d', 'e').text, 'Ders de');
    });
    test('Kayıt yoksa dokunmaz', () {
      final f = TimestampFormatter(() => null);
      expect(type(f, 'Ders\n', 'A').text, 'Ders\nA');
    });
    test('Damga okunur', () {
      const t = 'x [🎙2 1:02:05] y';
      expect(stampAt(t, 4), (2, const Duration(hours: 1, minutes: 2, seconds: 5)));
      expect(stampAt(t, 0), isNull);
    });
  });
}
