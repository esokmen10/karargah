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

  static final linePrefix = RegExp(r'^\s*(([-*•]\s)?\[[ xX]\]\s|[-*•]\s|\d{1,3}[.)]\s|[a-zA-Z][.)]\s)?$');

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
    if (!linePrefix.hasMatch(before)) return newValue;
    return newValue.copyWith(text: text.replaceRange(at - 1, at, up));
  }
}


/// Ses kaydı sürerken yeni bir satıra yazmaya başlanınca satırın başına kaydın
/// o anki zamanını ekler: "[🎙1 12:40] ". [stamp] kayıt yoksa null döndürür.
class TimestampFormatter extends TextInputFormatter {
  const TimestampFormatter(this.stamp);

  final String? Function() stamp;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    final sel = newValue.selection;
    if (!sel.isValid || !sel.isCollapsed) return newValue;
    final at = sel.baseOffset;
    if (text.length != oldValue.text.length + 1 || at < 1) return newValue;
    if (text.substring(0, at - 1) + text.substring(at) != oldValue.text) return newValue;
    if (text[at - 1].trim().isEmpty) return newValue;
    final lineStart = at < 2 ? 0 : text.lastIndexOf('\n', at - 2) + 1;
    final before = text.substring(lineStart, at - 1);
    if (!SentenceStartFormatter.linePrefix.hasMatch(before)) return newValue;
    final st = stamp();
    if (st == null) return newValue;
    final tag = '$st ';
    return TextEditingValue(
      text: text.replaceRange(at - 1, at - 1, tag),
      selection: TextSelection.collapsed(offset: at + tag.length),
    );
  }
}

/// Zaman damgası: "[🎙2 1:02:05]" → (2. ses kaydı, 1 sa 2 dk 5 sn).
final audioStamp = RegExp(r'\[🎙(\d+) (\d{1,2}):(\d{2})(?::(\d{2}))?\]');

String formatStamp(int recording, Duration d) {
  String two(int v) => v.toString().padLeft(2, '0');
  final t = d.inHours > 0
      ? '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}'
      : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
  return '[🎙$recording $t]';
}

/// [offset] bir zaman damgasının içindeyse (kayıt sırası, zaman).
(int, Duration)? stampAt(String text, int offset) {
  for (final m in audioStamp.allMatches(text)) {
    if (offset < m.start || offset > m.end) continue;
    final k = int.parse(m.group(1)!);
    final a = int.parse(m.group(2)!), b = int.parse(m.group(3)!);
    final c = m.group(4);
    final d = c == null
        ? Duration(minutes: a, seconds: b)
        : Duration(hours: a, minutes: b, seconds: int.parse(c));
    return (k, d);
  }
  return null;
}
