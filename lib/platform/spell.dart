import 'dart:io';

import 'package:flutter/services.dart';

/// Yazım denetimi: her cihazın kendi sözlüğü (Android'de klavyenin denetleyicisi,
/// Mac'te macOS, Windows'ta Windows). Sözlük yoksa sessizce hiçbir şey işaretlemez.
class SpellService {
  SpellService._();
  static final instance = SpellService._();

  static const _channel = MethodChannel('karargah/yazim');
  final _suggestions = <String, List<String>>{};

  bool get _supportedPlatform => Platform.isAndroid || Platform.isMacOS || Platform.isWindows;

  /// Yanlış yazılmış kelimeler: (başlangıç, uzunluk). [ignore] içindeki kelimeler
  /// (kullanıcının sözlüğü) atlanır.
  Future<List<(int, int)>> check(String text, String lang, Set<String> ignore) async {
    if (!_supportedPlatform || text.trim().isEmpty) return const [];
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('denetle', {
        'metin': text,
        'dil': _code(lang),
      });
      final out = <(int, int)>[];
      final list = raw ?? const [];
      for (var i = 0; i + 1 < list.length; i += 2) {
        final start = (list[i] as num).toInt(), len = (list[i + 1] as num).toInt();
        if (start < 0 || len <= 0 || start + len > text.length) continue;
        final word = text.substring(start, start + len);
        if (shouldSkip(word, ignore)) continue;
        out.add((start, len));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Öneriler (önbellekli).
  Future<List<String>> suggest(String word, String lang) async {
    final key = '$lang|$word';
    final cached = _suggestions[key];
    if (cached != null) return cached;
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('oner', {'kelime': word, 'dil': _code(lang)});
      final list = [for (final s in raw ?? const []) if (s is String && s != word) s];
      _suggestions[key] = list;
      return list;
    } catch (_) {
      return const [];
    }
  }

  List<String>? cachedSuggestions(String word, String lang) => _suggestions['$lang|$word'];

  /// Windows "tr-TR" ister; diğerleri "tr" ile çalışır.
  String _code(String lang) {
    if (!Platform.isWindows) return lang;
    return lang == 'en' ? 'en-US' : 'tr-TR';
  }

  /// Kısaltmalar (NATO), sayı içerenler, adresler ve kullanıcının sözlüğündekiler işaretlenmez.
  static bool shouldSkip(String word, Set<String> ignore) {
    if (word.length < 2) return true;
    if (RegExp(r'\d').hasMatch(word)) return true;
    if (word.contains('/') || word.contains('@') || word.contains('_')) return true;
    // "NATO'da" gibi: kesme işaretinden önceki kısma bak.
    final stem = word.split(RegExp("['’]")).first;
    final letters = stem.replaceAll(RegExp(r'[^A-Za-zÇĞİÖŞÜçğıöşüÂâÎîÛû]'), '');
    if (letters.length >= 2 && letters == upperTr(letters)) return true;
    return ignore.contains(lowerTr(word));
  }
}

String lowerTr(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
String upperTr(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
