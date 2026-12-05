import 'package:material_ui/material_ui.dart';

/// Karargâh'ın renk paleti.
///
/// Gündüz paleti kesinleşmiştir; değiştirilmemelidir. Yeni temalar bu sınıfın
/// yeni bir örneği olarak eklenir.
@immutable
class KarargahColors extends ThemeExtension<KarargahColors> {
  const KarargahColors({
    required this.background,
    required this.sidebar,
    required this.surface,
    required this.border,
    required this.selected,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.onAccentSoft,
  });

  /// Uygulamanın genel zemini.
  final Color background;

  /// Sol menü zemini.
  final Color sidebar;

  /// Kartlar ve not alanı.
  final Color surface;

  /// İnce çizgiler ve kenarlar.
  final Color border;

  /// Seçili satır zemini.
  final Color selected;

  /// Ana yazı rengi.
  final Color text;

  /// İkincil (soluk) yazı rengi.
  final Color textMuted;

  /// Ana renk (petrol yeşili).
  final Color accent;

  /// Ana rengin üzerindeki yazı.
  final Color onAccent;

  /// Ana rengin açık tonu (rozetler, vurgular).
  final Color accentSoft;

  /// Açık ton üzerindeki yazı.
  final Color onAccentSoft;

  /// Gündüz teması — kesin palet.
  static const KarargahColors day = KarargahColors(
    background: Color(0xFFF6F5F1),
    sidebar: Color(0xFFEEEDE7),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE2E0D8),
    selected: Color(0xFFE0DED6),
    text: Color(0xFF1D1D1B),
    textMuted: Color(0xFF5F5E58),
    accent: Color(0xFF0F6B5C),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDDEFEA),
    onAccentSoft: Color(0xFF0A4F44),
  );

  /// Gece teması.
  static const KarargahColors night = KarargahColors(
    background: Color(0xFF181A18),
    sidebar: Color(0xFF1B1D1B),
    surface: Color(0xFF1F221F),
    border: Color(0xFF343834),
    selected: Color(0xFF2A2D2A),
    text: Color(0xFFECEBE6),
    textMuted: Color(0xFFA3A29B),
    accent: Color(0xFF3FB8A1),
    onAccent: Color(0xFF0B1A17),
    accentSoft: Color(0xFF173A33),
    onAccentSoft: Color(0xFF8FE0CF),
  );

  /// Fildişi — krem kâğıt, bordo vurgu.
  static const KarargahColors ivory = KarargahColors(
    background: Color(0xFFF7F3EA),
    sidebar: Color(0xFFEFE9DC),
    surface: Color(0xFFFFFDF8),
    border: Color(0xFFE3DACA),
    selected: Color(0xFFE6DDCC),
    text: Color(0xFF2A2321),
    textMuted: Color(0xFF6B605A),
    accent: Color(0xFF7A1F2B),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFF1DEDF),
    onAccentSoft: Color(0xFF5A1520),
  );

  /// Mürekkep — beyaz kâğıt, lacivert mürekkep.
  static const KarargahColors ink = KarargahColors(
    background: Color(0xFFF4F5F7),
    sidebar: Color(0xFFEBEDF1),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFDDE1E7),
    selected: Color(0xFFD9DEE6),
    text: Color(0xFF1A1F2B),
    textMuted: Color(0xFF5A6273),
    accent: Color(0xFF1F3A68),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDCE4F2),
    onAccentSoft: Color(0xFF152A4D),
  );

  /// Sepya — eski kitap sayfası, kahve vurgu.
  static const KarargahColors sepia = KarargahColors(
    background: Color(0xFFF3ECDF),
    sidebar: Color(0xFFEBE2D1),
    surface: Color(0xFFFAF5EC),
    border: Color(0xFFDDD1BC),
    selected: Color(0xFFE2D6C1),
    text: Color(0xFF3B2F23),
    textMuted: Color(0xFF75674F),
    accent: Color(0xFF8A5A2B),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFEEDFC9),
    onAccentSoft: Color(0xFF5E3B19),
  );

  /// Lacivert — gece mavisi zemin, altın vurgu.
  static const KarargahColors navyGold = KarargahColors(
    background: Color(0xFF12161F),
    sidebar: Color(0xFF151A24),
    surface: Color(0xFF1A202B),
    border: Color(0xFF2C3443),
    selected: Color(0xFF232A37),
    text: Color(0xFFE8E6E0),
    textMuted: Color(0xFF9CA3AF),
    accent: Color(0xFFD4AF5A),
    onAccent: Color(0xFF1A1408),
    accentSoft: Color(0xFF3A321C),
    onAccentSoft: Color(0xFFF0D89A),
  );

  /// Grafit — kömür grisi zemin, bakır vurgu.
  static const KarargahColors graphite = KarargahColors(
    background: Color(0xFF1A1A1A),
    sidebar: Color(0xFF1E1E1E),
    surface: Color(0xFF232323),
    border: Color(0xFF383838),
    selected: Color(0xFF2D2D2D),
    text: Color(0xFFEDEBE8),
    textMuted: Color(0xFFA5A19B),
    accent: Color(0xFFD08A5B),
    onAccent: Color(0xFF1F1208),
    accentSoft: Color(0xFF3D2A1E),
    onAccentSoft: Color(0xFFF2C3A2),
  );

  /// Mürdüm — koyu mor zemin, lila vurgu.
  static const KarargahColors plum = KarargahColors(
    background: Color(0xFF18141C),
    sidebar: Color(0xFF1C1720),
    surface: Color(0xFF211B26),
    border: Color(0xFF382F40),
    selected: Color(0xFF2A2231),
    text: Color(0xFFECE6F0),
    textMuted: Color(0xFFA79CB0),
    accent: Color(0xFFB79CE0),
    onAccent: Color(0xFF1A1024),
    accentSoft: Color(0xFF33284A),
    onAccentSoft: Color(0xFFDCCCF5),
  );

  /// Adaçayı — yumuşak yeşil.
  static const KarargahColors sage = KarargahColors(
    background: Color(0xFFF2F4EF),
    sidebar: Color(0xFFE8ECE4),
    surface: Color(0xFFFBFCF9),
    border: Color(0xFFD9DFD2),
    selected: Color(0xFFDCE3D4),
    text: Color(0xFF1F261F),
    textMuted: Color(0xFF5D685C),
    accent: Color(0xFF4F6F52),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE1EBDF),
    onAccentSoft: Color(0xFF34503A),
  );

  /// Lavanta — açık mor.
  static const KarargahColors lavender = KarargahColors(
    background: Color(0xFFF5F3F8),
    sidebar: Color(0xFFECE8F2),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFDED8E8),
    selected: Color(0xFFE1DAEC),
    text: Color(0xFF231F2B),
    textMuted: Color(0xFF655E72),
    accent: Color(0xFF5B4B8A),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE6E0F3),
    onAccentSoft: Color(0xFF3E3266),
  );

  /// Gül kurusu — pembe-kahve.
  static const KarargahColors rose = KarargahColors(
    background: Color(0xFFF8F2F1),
    sidebar: Color(0xFFF0E7E6),
    surface: Color(0xFFFFFCFB),
    border: Color(0xFFE6D7D5),
    selected: Color(0xFFEBDCD9),
    text: Color(0xFF2B2122),
    textMuted: Color(0xFF6E5E60),
    accent: Color(0xFFA0525C),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFF3DFE1),
    onAccentSoft: Color(0xFF74343D),
  );

  /// Gökyüzü — açık mavi.
  static const KarargahColors sky = KarargahColors(
    background: Color(0xFFF1F6F9),
    sidebar: Color(0xFFE6EEF3),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFD5E2EA),
    selected: Color(0xFFD7E5EE),
    text: Color(0xFF17242C),
    textMuted: Color(0xFF576873),
    accent: Color(0xFF1F6E9C),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDBEBF5),
    onAccentSoft: Color(0xFF134D70),
  );

  /// Gece yarısı — tam siyah (OLED ekranda pil dostu).
  static const KarargahColors midnight = KarargahColors(
    background: Color(0xFF000000),
    sidebar: Color(0xFF0A0A0A),
    surface: Color(0xFF111111),
    border: Color(0xFF262626),
    selected: Color(0xFF1C1C1C),
    text: Color(0xFFF2F2F2),
    textMuted: Color(0xFF9A9A9A),
    accent: Color(0xFF4FC3F7),
    onAccent: Color(0xFF001F2B),
    accentSoft: Color(0xFF0F2A36),
    onAccentSoft: Color(0xFFA6E3FF),
  );

  /// Okyanus — koyu deniz mavisi.
  static const KarargahColors ocean = KarargahColors(
    background: Color(0xFF0E1B22),
    sidebar: Color(0xFF112129),
    surface: Color(0xFF142730),
    border: Color(0xFF263F4B),
    selected: Color(0xFF1B323D),
    text: Color(0xFFE3EEF2),
    textMuted: Color(0xFF93AAB4),
    accent: Color(0xFF4DB6C9),
    onAccent: Color(0xFF06222A),
    accentSoft: Color(0xFF163A45),
    onAccentSoft: Color(0xFF9FE0EC),
  );

  /// Orman — koyu yeşil.
  static const KarargahColors forest = KarargahColors(
    background: Color(0xFF121A14),
    sidebar: Color(0xFF152018),
    surface: Color(0xFF19261C),
    border: Color(0xFF2B3D2F),
    selected: Color(0xFF213024),
    text: Color(0xFFE5ECE5),
    textMuted: Color(0xFF9AAD9C),
    accent: Color(0xFF8FBF6A),
    onAccent: Color(0xFF15240B),
    accentSoft: Color(0xFF263A1E),
    onAccentSoft: Color(0xFFC6E6AE),
  );

  /// Kahve — koyu kahve, karamel vurgu.
  static const KarargahColors espresso = KarargahColors(
    background: Color(0xFF1C1612),
    sidebar: Color(0xFF211A15),
    surface: Color(0xFF261E18),
    border: Color(0xFF3E322A),
    selected: Color(0xFF30261F),
    text: Color(0xFFF0E8E0),
    textMuted: Color(0xFFADA093),
    accent: Color(0xFFD9A066),
    onAccent: Color(0xFF2A1806),
    accentSoft: Color(0xFF41301F),
    onAccentSoft: Color(0xFFF3CFA6),
  );

  /// Kullanıcının seçtiği üç renkten (zemin, yazı, vurgu) tam palet üretir.
  factory KarargahColors.derive({
    required Color background,
    required Color text,
    required Color accent,
  }) {
    final dark = isDarkColor(background);
    Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
    const white = Color(0xFFFFFFFF);
    const black = Color(0xFF000000);
    return KarargahColors(
      background: background,
      sidebar: mix(background, text, 0.035),
      surface: dark ? mix(background, text, 0.05) : mix(background, white, 0.6),
      border: mix(background, text, 0.13),
      selected: mix(background, text, 0.09),
      text: text,
      textMuted: mix(text, background, 0.38),
      accent: accent,
      onAccent: accent.computeLuminance() > 0.45 ? const Color(0xFF141414) : white,
      accentSoft: mix(background, accent, dark ? 0.22 : 0.15),
      onAccentSoft: dark ? mix(accent, white, 0.45) : mix(accent, black, 0.35),
    );
  }

  /// Zemin koyu mu? (Koyu zeminde koyu tema kuralları kullanılır.)
  static bool isDarkColor(Color c) => c.computeLuminance() < 0.3;

  static KarargahColors of(BuildContext context) =>
      Theme.of(context).extension<KarargahColors>() ?? day;

  @override
  KarargahColors copyWith({
    Color? background,
    Color? sidebar,
    Color? surface,
    Color? border,
    Color? selected,
    Color? text,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? onAccentSoft,
  }) {
    return KarargahColors(
      background: background ?? this.background,
      sidebar: sidebar ?? this.sidebar,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      selected: selected ?? this.selected,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccentSoft: onAccentSoft ?? this.onAccentSoft,
    );
  }

  @override
  KarargahColors lerp(ThemeExtension<KarargahColors>? other, double t) {
    if (other is! KarargahColors) return this;
    return KarargahColors(
      background: Color.lerp(background, other.background, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      selected: Color.lerp(selected, other.selected, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccentSoft: Color.lerp(onAccentSoft, other.onAccentSoft, t)!,
    );
  }
}
