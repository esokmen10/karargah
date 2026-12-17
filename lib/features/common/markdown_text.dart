import 'package:material_ui/material_ui.dart';
import 'list_formatter.dart' show audioStamp;

/// Not metnindeki biçimlendirme işaretleri (Markdown):
///   **kalın**  *italik*  ~~üstü çizili~~  `kod`
///   # Başlık  ## Alt başlık  ### Küçük başlık
///   > alıntı
///   - [ ] yapılacak   - [x] yapıldı
///   - madde   1. numaralı
///
/// Metin olduğu gibi saklanır (Drive'daki .md kopyası da okunabilir kalır);
/// yazarken işaretler soluk, biçim ise canlı görünür.
class MarkdownController extends TextEditingController {
  MarkdownController({super.text});

  /// Soluk işaret, vurgu ve yazı renkleri (temaya göre her çizimde verilir).
  Color muted = const Color(0xFF8A8A85);
  Color accent = const Color(0xFF0F6B5C);

  /// Not içinde arama: bulunan yerlerin başlangıçları, uzunluk ve seçili olanın sırası.
  List<int> matches = const [];

  /// Yazım denetiminin işaretlediği kelimeler: (başlangıç, uzunluk).
  List<(int, int)> misspelled = const [];
  int matchLength = 0;
  int currentMatch = -1;

  /// Arama vurgusu değişti: metin alanı yeniden çizilsin.
  void refresh() => notifyListeners();

  /// [query] metinde geçtiği yerleri bulur (büyük/küçük harf ve Türkçe harf farkı gözetmez).
  static List<int> findAll(String text, String query) {
    final q = _fold(query.trim());
    if (q.isEmpty) return const [];
    final t = _fold(text);
    final out = <int>[];
    var i = t.indexOf(q);
    while (i >= 0) {
      out.add(i);
      i = t.indexOf(q, i + q.length);
    }
    return out;
  }

  /// Uzunluğu değiştirmeden küçük harfe çevirir (İ→i, I→ı dahil).
  static String _fold(String s) {
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final low = switch (ch) {
        'İ' => 'i',
        'I' => 'ı',
        _ => ch.toLowerCase(),
      };
      b.write(low.length == ch.length ? low : ch);
    }
    return b.toString();
  }

  static final heading = RegExp(r'^(#{1,3}) ');
  static final quote = RegExp(r'^> ?');
  static final checkbox = RegExp(r'^(\s*)([-*]) \[( |x|X)\] ');
  static final listMarker = RegExp(r'^(\s*)([-*•]|\d{1,3}[.)]|[a-zA-Z][.)]) ');
  static final _inline = RegExp(
    r'(\*\*)(?=\S)(.+?)(?<=\S)\*\*'
    r'|(~~)(?=\S)(.+?)(?<=\S)~~'
    r'|(`)([^`\n]+)`'
    r'|(?<![\*\w])(\*)(?=[^\s*])(.+?)(?<=[^\s*])\*(?![\*\w])'
    r'|(?<![_\w])(_)(?=[^\s_])(.+?)(?<=[^\s_])_(?![_\w])',
  );

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    // Klavye henüz kelimeyi tamamlamadıysa (telefonda alt çizgili hâl) düz göster.
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    }
    final base = style ?? const TextStyle();
    final children = <InlineSpan>[];
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      _line(lines[i], base, children);
      if (i < lines.length - 1) children.add(TextSpan(text: '\n', style: base));
    }
    final stamped = _stamps(children, text, base);
    final underlined = misspelled.isEmpty ? stamped : _underline(stamped);
    return TextSpan(style: base, children: matches.isEmpty ? underlined : _highlight(underlined));
  }

  /// Arama sonuçlarını sarı (seçili olanı turuncu) zeminle boyar.
  /// Arama sonuçlarını sarı (seçili olanı turuncu) zeminle boyar.
  List<InlineSpan> _highlight(List<InlineSpan> spans) {
    const other = Color(0x66FFD54F);
    const current = Color(0xCCFF9800);
    return _decorate(spans, [
      for (var k = 0; k < matches.length; k++)
        (matches[k], matches[k] + matchLength,
            (TextStyle st) => st.copyWith(backgroundColor: k == currentMatch ? current : other)),
    ]);
  }

  /// Ses kaydı zaman damgalarını ("[🎙1 12:40]") vurgu renginde gösterir.
  List<InlineSpan> _stamps(List<InlineSpan> spans, String text, TextStyle base) {
    final ranges = [
      for (final m in audioStamp.allMatches(text))
        (m.start, m.end, (TextStyle st) => st.copyWith(color: accent, fontWeight: FontWeight.w700)),
    ];
    return ranges.isEmpty ? spans : _decorate(spans, ranges);
  }

  /// Yazım hatalarının altını kırmızı dalgalı çizgiyle çizer.
  List<InlineSpan> _underline(List<InlineSpan> spans) {
    TextStyle wavy(TextStyle st) => st.copyWith(
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.wavy,
          decorationColor: const Color(0xFFE5484D),
          decorationThickness: 1.4,
        );
    return _decorate(spans, [for (final (a, b) in misspelled) (a, a + b, wavy)]);
  }

  /// Düz metin parçalarını verilen aralıklarda böler ve o aralıklara stil uygular.
  static List<InlineSpan> _decorate(
      List<InlineSpan> spans, List<(int, int, TextStyle Function(TextStyle))> ranges) {
    if (ranges.isEmpty) return spans;
    final out = <InlineSpan>[];
    var offset = 0;
    for (final sp in spans) {
      if (sp is! TextSpan || sp.text == null) {
        out.add(sp);
        continue;
      }
      final t = sp.text!;
      final start = offset, end = offset + t.length;
      var cut = 0;
      for (final (rs, re, fn) in ranges) {
        if (re <= start || rs >= end) continue;
        final a = (rs - start).clamp(cut, t.length), b = (re - start).clamp(cut, t.length);
        if (b <= a) continue;
        if (a > cut) out.add(TextSpan(text: t.substring(cut, a), style: sp.style));
        out.add(TextSpan(text: t.substring(a, b), style: fn(sp.style ?? const TextStyle())));
        cut = b;
      }
      if (cut < t.length) out.add(TextSpan(text: t.substring(cut), style: sp.style));
      offset = end;
    }
    return out;
  }

  void _line(String line, TextStyle base, List<InlineSpan> out) {
    final markStyle = base.copyWith(color: muted.withValues(alpha: 0.75));
    var style = base;
    var rest = line;

    final h = heading.firstMatch(line);
    final q = h == null ? quote.firstMatch(line) : null;
    final cb = h == null && q == null ? checkbox.firstMatch(line) : null;
    final lm = h == null && q == null && cb == null ? listMarker.firstMatch(line) : null;

    if (h != null) {
      final level = h[1]!.length;
      final size = (base.fontSize ?? 16) * const [1.6, 1.35, 1.15][level - 1];
      style = base.copyWith(fontSize: size, fontWeight: FontWeight.w700, height: 1.3);
      out.add(TextSpan(text: h[0], style: markStyle.copyWith(fontSize: size, height: 1.3)));
      rest = line.substring(h.end);
    } else if (q != null) {
      style = base.copyWith(fontStyle: FontStyle.italic, color: muted);
      out.add(TextSpan(text: q[0], style: markStyle.copyWith(color: accent, fontWeight: FontWeight.w700)));
      rest = line.substring(q.end);
    } else if (cb != null) {
      final done = cb[3] != ' ';
      out.add(TextSpan(
        text: cb[0],
        style: base.copyWith(color: accent, fontWeight: FontWeight.w700),
      ));
      if (done) style = base.copyWith(color: muted, decoration: TextDecoration.lineThrough);
      rest = line.substring(cb.end);
    } else if (lm != null) {
      out.add(TextSpan(text: lm[0], style: base.copyWith(color: accent, fontWeight: FontWeight.w600)));
      rest = line.substring(lm.end);
    }
    _inlineSpans(rest, style, markStyle, out);
  }

  void _inlineSpans(String s, TextStyle style, TextStyle markStyle, List<InlineSpan> out) {
    var pos = 0;
    for (final m in _inline.allMatches(s)) {
      if (m.start > pos) out.add(TextSpan(text: s.substring(pos, m.start), style: style));
      final (marker, inner) = _groups(m);
      final TextStyle innerStyle = switch (marker) {
        '**' => style.copyWith(fontWeight: FontWeight.w700),
        '~~' => style.copyWith(decoration: TextDecoration.lineThrough),
        '`' => style.copyWith(
            fontFamily: 'IBMPlexMono',
            backgroundColor: muted.withValues(alpha: 0.15),
          ),
        _ => style.copyWith(fontStyle: FontStyle.italic),
      };
      out
        ..add(TextSpan(text: marker, style: markStyle))
        ..add(TextSpan(text: inner, style: innerStyle))
        ..add(TextSpan(text: marker, style: markStyle));
      pos = m.end;
    }
    if (pos < s.length) out.add(TextSpan(text: s.substring(pos), style: style));
  }

  static (String, String) _groups(RegExpMatch m) {
    for (var g = 1; g < m.groupCount; g += 2) {
      if (m[g] != null) return (m[g]!, m[g + 1]!);
    }
    return ('', m[0]!);
  }
}

// ───────────── Araç çubuğu işlemleri (saf fonksiyonlar; testlerle doğrulanır) ─────────────

/// Seçili yazıyı [marker] ile sarar; zaten sarılıysa kaldırır.
/// Seçim yoksa iki işaret koyup imleci araya alır.
TextEditingValue toggleWrap(TextEditingValue v, String marker) {
  final t = v.text;
  final sel = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: t.length);
  final start = sel.start;
  final end = sel.end;
  final n = marker.length;
  if (start == end) {
    final out = t.substring(0, start) + marker + marker + t.substring(end);
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: start + n));
  }
  final before = start >= n ? t.substring(start - n, start) : '';
  final after = end + n <= t.length ? t.substring(end, end + n) : '';
  if (before == marker && after == marker) {
    final out = t.substring(0, start - n) + t.substring(start, end) + t.substring(end + n);
    return TextEditingValue(
      text: out,
      selection: TextSelection(baseOffset: start - n, extentOffset: end - n),
    );
  }
  final out = t.substring(0, start) + marker + t.substring(start, end) + marker + t.substring(end);
  return TextEditingValue(
    text: out,
    selection: TextSelection(baseOffset: start + n, extentOffset: end + n),
  );
}

/// Satır başı biçimleri; birini koymak diğerini kaldırır.
enum LineStyle { none, h1, h2, h3, quote, checkbox, bullet, numbered }

String _prefixOf(LineStyle s, int index) => switch (s) {
      LineStyle.none => '',
      LineStyle.h1 => '# ',
      LineStyle.h2 => '## ',
      LineStyle.h3 => '### ',
      LineStyle.quote => '> ',
      LineStyle.checkbox => '- [ ] ',
      LineStyle.bullet => '- ',
      LineStyle.numbered => '${index + 1}. ',
    };

/// Satırın mevcut biçimi ve işaretin uzunluğu.
(LineStyle, int) lineStyleOf(String line) {
  final h = MarkdownController.heading.firstMatch(line);
  if (h != null) return ([LineStyle.h1, LineStyle.h2, LineStyle.h3][h[1]!.length - 1], h.end);
  final q = MarkdownController.quote.firstMatch(line);
  if (q != null) return (LineStyle.quote, q.end);
  final cb = MarkdownController.checkbox.firstMatch(line);
  if (cb != null) return (LineStyle.checkbox, cb.end);
  final lm = MarkdownController.listMarker.firstMatch(line);
  if (lm != null) {
    final isNum = RegExp(r'^\d').hasMatch(lm[2]!);
    return (isNum ? LineStyle.numbered : LineStyle.bullet, lm.end);
  }
  return (LineStyle.none, 0);
}

/// Seçimdeki satırlara [style] uygular; hepsi zaten o biçimdeyse kaldırır.
TextEditingValue toggleLineStyle(TextEditingValue v, LineStyle style) {
  final t = v.text;
  final sel = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: t.length);
  final firstLine = _lineStart(t, sel.start);
  var lastEnd = t.indexOf('\n', sel.end);
  if (lastEnd < 0) lastEnd = t.length;
  final lines = t.substring(firstLine, lastEnd).split('\n');
  final allSame = lines.every((l) => lineStyleOf(l).$1 == style);
  final target = allSame ? LineStyle.none : style;
  final out = <String>[];
  for (var i = 0; i < lines.length; i++) {
    final (_, len) = lineStyleOf(lines[i]);
    out.add(_prefixOf(target, i) + lines[i].substring(len));
  }
  final replaced = out.join('\n');
  final text = t.substring(0, firstLine) + replaced + t.substring(lastEnd);
  final delta = replaced.length - (lastEnd - firstLine);
  final selection = sel.isCollapsed
      ? TextSelection.collapsed(
          offset: (sel.start + (out.first.length - lines.first.length)).clamp(firstLine, text.length))
      : TextSelection(baseOffset: firstLine, extentOffset: lastEnd + delta);
  return TextEditingValue(text: text, selection: selection);
}

/// Başlık düğmesi: yok → # → ## → ### → yok.
TextEditingValue cycleHeading(TextEditingValue v) {
  final t = v.text;
  final offset = v.selection.isValid ? v.selection.start : t.length;
  final lineStart = _lineStart(t, offset);
  var lineEnd = t.indexOf('\n', lineStart);
  if (lineEnd < 0) lineEnd = t.length;
  final current = lineStyleOf(t.substring(lineStart, lineEnd)).$1;
  final next = switch (current) {
    LineStyle.h1 => LineStyle.h2,
    LineStyle.h2 => LineStyle.h3,
    LineStyle.h3 => LineStyle.none,
    _ => LineStyle.h1,
  };
  return next == LineStyle.none ? toggleLineStyle(v, current) : toggleLineStyle(v, next);
}

/// İmleç "- [ ]" kutusunun üzerindeyse işaretler/kaldırır. Değişmezse null.
TextEditingValue? toggleCheckboxAt(TextEditingValue v, int offset) {
  final t = v.text;
  if (offset < 0 || offset > t.length) return null;
  final lineStart = _lineStart(t, offset);
  var lineEnd = t.indexOf('\n', lineStart);
  if (lineEnd < 0) lineEnd = t.length;
  final m = MarkdownController.checkbox.firstMatch(t.substring(lineStart, lineEnd));
  if (m == null) return null;
  final boxStart = lineStart + m[1]!.length + 2; // "[" konumu
  if (offset < boxStart || offset > boxStart + 3) return null;
  final mark = boxStart + 1;
  final done = t[mark] != ' ';
  final out = t.substring(0, mark) + (done ? ' ' : 'x') + t.substring(mark + 1);
  return TextEditingValue(text: out, selection: v.selection);
}

int _lineStart(String t, int offset) => offset <= 0 ? 0 : t.lastIndexOf('\n', offset - 1) + 1;
