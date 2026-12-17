import 'package:material_ui/material_ui.dart';

import '../theme/choices.dart';

/// Uygulama ayarları: tema, yazı tipi, yazı boyutu ve dil.
/// Değiştikçe cihaza kaydedilir.
class AppSettings extends ChangeNotifier {
  AppSettings({
    String palette = autoPalette,
    String font = 'times',
    double textScale = 1.0,
    CustomColors custom = CustomColors.initial,
    String sort = 'updated',
    double sidebarWidth = 270,
    double listWidth = 330,
    bool sidebarCollapsed = false,
    bool listCollapsed = false,
    String? lockPinHash,
    String? widgetNoteId,
    Set<String>? userWords,
    Locale? locale,
  })  : _palette = palette,
        _userWords = userWords ?? <String>{},
        _widgetNoteId = widgetNoteId,
        _lockPinHash = lockPinHash,
        _sidebarWidth = sidebarWidth,
        _listWidth = listWidth,
        _sidebarCollapsed = sidebarCollapsed,
        _listCollapsed = listCollapsed,
        _sort = sort,
        _custom = custom,
        _font = font,
        _textScale = textScale,
        _locale = locale;

  factory AppSettings.fromJson(Map<String, Object?>? j) {
    // Eski sürümler sadece "theme": light/dark/system tutuyordu.
    var palette = j?['palette'] as String? ??
        switch (j?['theme']) {
          'light' => 'day',
          'dark' => 'night',
          _ => autoPalette,
        };
    if (palette != autoPalette && palette != customPalette && paletteById(palette) == null) {
      palette = autoPalette;
    }
    // 1.1.4: yazı tipi bir kereliğine Times New Roman'a geçer (sonra istenen seçilebilir).
    var font = j?['fontTimes'] == true ? (j?['font'] as String? ?? 'times') : 'times';
    if (!fontChoices.any((f) => f.id == font)) font = 'system';
    final scale = (j?['textScale'] as num?)?.toDouble() ?? 1.0;
    final lang = j?['language'];
    return AppSettings(
      palette: palette,
      font: font,
      textScale: textScales.contains(scale) ? scale : 1.0,
      custom: CustomColors.fromJson(j?['custom']),
      sort: j?['sort'] as String? ?? 'updated',
      sidebarWidth: ((j?['sidebarWidth'] as num?)?.toDouble() ?? 270).clamp(minSidebar, maxSidebar),
      listWidth: ((j?['listWidth'] as num?)?.toDouble() ?? 330).clamp(minList, maxList),
      sidebarCollapsed: j?['sidebarCollapsed'] as bool? ?? false,
      listCollapsed: j?['listCollapsed'] as bool? ?? false,
      lockPinHash: j?['lockPin'] as String?,
      widgetNoteId: j?['widgetNote'] as String?,
      userWords: {...((j?['userWords'] as List?) ?? const []).whereType<String>()},
      locale: lang is String && supportedLocales.any((l) => l.languageCode == lang)
          ? Locale(lang)
          : null,
    );
  }

  Map<String, Object?> toJson() => {
        'palette': _palette,
        'font': _font,
        'fontTimes': true,
        'textScale': _textScale,
        'custom': _custom.toJson(),
        'sort': _sort,
        'sidebarWidth': _sidebarWidth,
        'listWidth': _listWidth,
        'sidebarCollapsed': _sidebarCollapsed,
        'listCollapsed': _listCollapsed,
        if (_lockPinHash != null) 'lockPin': _lockPinHash,
        if (_widgetNoteId != null) 'widgetNote': _widgetNoteId,
        if (_userWords.isNotEmpty) 'userWords': _userWords.toList()..sort(),
        'language': _locale?.languageCode,
      };

  static const supportedLocales = <Locale>[Locale('tr'), Locale('en')];

  String _palette;
  String _font;
  double _textScale;
  CustomColors _custom;
  String _sort;
  double _sidebarWidth;
  double _listWidth;
  bool _sidebarCollapsed;
  bool _listCollapsed;
  String? _lockPinHash;
  String? _widgetNoteId;
  final Set<String> _userWords;

  /// Yazım denetiminin işaretlemeyeceği kelimeler ("Sözlüğe ekle"; küçük harfle).
  Set<String> get userWords => _userWords;

  void addUserWord(String w) {
    if (_userWords.add(w)) notifyListeners();
  }
  Locale? _locale;

  /// Android ana ekranındaki "Sabit not" widget'ında gösterilen not (sadece bu cihazda).
  String? get widgetNoteId => _widgetNoteId;

  void setWidgetNoteId(String? v) {
    if (v == _widgetNoteId) return;
    _widgetNoteId = v;
    notifyListeners();
  }

  /// Cihaz kilidi yoksa kilitli klasör için kullanılan şifrenin özeti (sadece bu cihazda).
  String? get lockPinHash => _lockPinHash;

  void setLockPinHash(String? v) {
    _lockPinHash = v;
    notifyListeners();
  }

  // Bilgisayardaki bölmelerin genişlikleri ve daraltılmış hâlleri.
  static const minSidebar = 200.0, maxSidebar = 440.0, minList = 240.0, maxList = 560.0;
  double get sidebarWidth => _sidebarWidth;
  double get listWidth => _listWidth;
  bool get sidebarCollapsed => _sidebarCollapsed;
  bool get listCollapsed => _listCollapsed;

  void setSidebarWidth(double w) {
    _sidebarWidth = w.clamp(minSidebar, maxSidebar);
    notifyListeners();
  }

  void setListWidth(double w) {
    _listWidth = w.clamp(minList, maxList);
    notifyListeners();
  }

  void setSidebarCollapsed(bool v) {
    _sidebarCollapsed = v;
    notifyListeners();
  }

  void setListCollapsed(bool v) {
    _listCollapsed = v;
    notifyListeners();
  }

  /// Not listelerinin sırası: updated / created / title.
  String get sort => _sort;

  void setSort(String v) {
    if (v == _sort) return;
    _sort = v;
    notifyListeners();
  }

  /// Kendi temanın renkleri.
  CustomColors get custom => _custom;

  /// Seçili tema; "auto" ise null.
  PaletteChoice? get chosenPalette =>
      _palette == customPalette ? _custom.choice : paletteById(_palette);

  /// Kendi temanı kaydet ve seç.
  void setCustom(CustomColors c) {
    _custom = c;
    _palette = customPalette;
    notifyListeners();
  }

  /// Seçili tema kimliği; "auto" = cihaza göre Gündüz/Gece.
  String get palette => _palette;

  /// Seçili yazı tipi kimliği ("system" = cihazın yazısı).
  String get font => _font;

  /// Yazı boyutu çarpanı (cihazın kendi ayarının üstüne uygulanır).
  double get textScale => _textScale;

  /// `null` = cihazın diline uy.
  Locale? get locale => _locale;

  void setPalette(String id) {
    if (id == _palette) return;
    _palette = id;
    notifyListeners();
  }

  void setFont(String id) {
    if (id == _font) return;
    _font = id;
    notifyListeners();
  }

  void setTextScale(double scale) {
    if (scale == _textScale) return;
    _textScale = scale;
    notifyListeners();
  }

  void setLocale(Locale? locale) {
    if (locale == _locale) return;
    _locale = locale;
    notifyListeners();
  }

  /// Cihaz dili desteklenmiyorsa Türkçe'ye düşer.
  static Locale resolve(List<Locale>? deviceLocales) {
    for (final device in deviceLocales ?? const <Locale>[]) {
      for (final supported in supportedLocales) {
        if (supported.languageCode == device.languageCode) return supported;
      }
    }
    return supportedLocales.first;
  }
}


/// Ayarlara ağacın her yerinden (açılan sayfalar dahil) ulaşmak için.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({super.key, required AppSettings settings, required super.child})
      : super(notifier: settings);

  static AppSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;
}
