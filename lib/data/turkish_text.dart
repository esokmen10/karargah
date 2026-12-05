/// Türkçe'ye uygun küçük harfe çevirme, arama ve sıralama.
library;

/// Türkçe kurallarıyla küçük harf: I → ı, İ → i.
String trLower(String s) =>
    s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

const _fold = {
  'ç': 'c',
  'ğ': 'g',
  'ı': 'i',
  'ö': 'o',
  'ş': 's',
  'ü': 'u',
  'â': 'a',
  'î': 'i',
  'û': 'u',
};

/// Arama için sadeleştirir: küçük harf + Türkçe karakterleri düzleştirir.
/// Böylece "isik", "Işık" ve "IŞIK" aynı şekilde bulunur.
String searchKey(String s) {
  final lower = trLower(s);
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(_fold[ch] ?? ch);
  }
  return b.toString();
}

/// Sorgudaki her kelime metinde geçiyorsa `true`.
bool matchesQuery(String text, String query) {
  final words =
      searchKey(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final hay = searchKey(text);
  return words.every(hay.contains);
}

const _order = 'aâbcçdefgğhıiîjklmnoöprsştuûüvyzqwx';

/// Türk alfabesi sırasıyla karşılaştırır (ç c'den, ı i'den önce gelir).
int trCompare(String a, String b) {
  final x = trLower(a), y = trLower(b);
  final n = x.length < y.length ? x.length : y.length;
  for (var i = 0; i < n; i++) {
    final cx = x[i], cy = y[i];
    if (cx == cy) continue;
    final ix = _order.indexOf(cx), iy = _order.indexOf(cy);
    if (ix >= 0 && iy >= 0) return ix.compareTo(iy);
    return cx.compareTo(cy);
  }
  return x.length.compareTo(y.length);
}
