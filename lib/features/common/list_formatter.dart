import 'package:flutter/services.dart';

/// Word'deki gibi otomatik liste:
/// "1. ", "1) ", "a. ", "a) ", "- ", "* ", "• " ile başlayan satırda Enter'a
/// basılınca alt satıra sıradaki madde işareti gelir. İçi boş maddede Enter'a
/// basılırsa işaret silinir ve liste biter.
class ListContinuationFormatter extends TextInputFormatter {
  const ListContinuationFormatter();

  static final _numbered = RegExp(r'^(\s*)(\d{1,3})([.)])\s(.*)$');
  static final _lettered = RegExp(r'^(\s*)([a-zA-Z])([.)])\s(.*)$');
  static final _checkbox = RegExp(r'^(\s*)([-*]) \[( |x|X)\]\s(.*)$');
  static final _bullet = RegExp(r'^(\s*)([-*•])\s(.*)$');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    final sel = newValue.selection;
    if (!sel.isValid || !sel.isCollapsed) return newValue;
    final at = sel.baseOffset;
    // Sadece tek bir Enter eklendiyse devreye gir.
    if (text.length != oldValue.text.length + 1 || at < 1 || text[at - 1] != '\n') return newValue;
    if (text.substring(0, at - 1) + text.substring(at) != oldValue.text) return newValue;

    final lineStart = at < 2 ? 0 : text.lastIndexOf('\n', at - 2) + 1;
    final line = text.substring(lineStart, at - 1);

    String? indent;
    String? next;
    String rest = '';
    var m = _checkbox.firstMatch(line);
    if (m != null) {
      indent = m[1]!;
      next = '${m[2]} [ ] ';
      rest = m[4]!;
    } else if ((m = _numbered.firstMatch(line)) != null) {
      indent = m![1]!;
      next = '${int.parse(m[2]!) + 1}${m[3]} ';
      rest = m[4]!;
    } else if ((m = _lettered.firstMatch(line)) != null) {
      indent = m![1]!;
      final ch = m[2]!;
      rest = m[4]!;
      if (ch == 'z' || ch == 'Z') {
        next = null;
      } else {
        next = '${String.fromCharCode(ch.codeUnitAt(0) + 1)}${m[3]} ';
      }
      if (next == null && rest.trim().isNotEmpty) return newValue;
    } else if ((m = _bullet.firstMatch(line)) != null) {
      indent = m![1]!;
      next = '${m[2]} ';
      rest = m[3]!;
    }
    if (indent == null) return newValue;

    if (rest.trim().isEmpty) {
      // Boş maddede Enter: işareti sil, listeyi bitir.
      final out = text.substring(0, lineStart) + text.substring(at);
      return TextEditingValue(
        text: out,
        selection: TextSelection.collapsed(offset: lineStart),
      );
    }
    final insert = '$indent$next';
    final out = text.substring(0, at) + insert + text.substring(at);
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: at + insert.length),
    );
  }
}


/// Satır başında yazılan ilk harfi büyütür (Enter'dan sonra, notun başında ve
/// "- ", "1. ", "- [ ] " gibi madde işaretlerinden sonra). Türkçe i → İ.
class SentenceStartFormatter extends TextInputFormatter {
  const SentenceStartFormatter();

  static final _prefix = RegExp(r'^\s*(([-*•]\s)?\[[ xX]\]\s|[-*•]\s|\d{1,3}[.)]\s|[a-zA-Z][.)]\s)?$');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    final sel = newValue.selection;
    if (!sel.isValid || !sel.isCollapsed) return newValue;
    final at = sel.baseOffset;
    if (text.length != oldValue.text.length + 1 || at < 1) return newValue;
    if (text.substring(0, at - 1) + text.substring(at) != oldValue.text) return newValue;
    final ch = text[at - 1];
    final up = switch (ch) {
      'i' => 'İ',
      'ı' => 'I',
      _ => ch.toUpperCase(),
    };
    if (up == ch || up.length != 1) return newValue;
    final lineStart = at < 2 ? 0 : text.lastIndexOf('\n', at - 2) + 1;
    final before = text.substring(lineStart, at - 1);
    if (!_prefix.hasMatch(before)) return newValue;
    return newValue.copyWith(text: text.replaceRange(at - 1, at, up));
  }
}
