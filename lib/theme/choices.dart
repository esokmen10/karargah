import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'karargah_colors.dart';

/// Seçilebilir bir tema.
class PaletteChoice {
  const PaletteChoice(this.id, this.colors, this.brightness);

  final String id;
  final KarargahColors colors;
  final Brightness brightness;

  String label(AppLocalizations l) => switch (id) {
        'day' => l.themeLight,
        'night' => l.themeDark,
        'ivory' => l.paletteIvory,
        'ink' => l.paletteInk,
        'sepia' => l.paletteSepia,
        'navyGold' => l.paletteNavyGold,
        'graphite' => l.paletteGraphite,
        'plum' => l.palettePlum,
        'sage' => l.paletteSage,
        'lavender' => l.paletteLavender,
        'rose' => l.paletteRose,
        'sky' => l.paletteSky,
        'midnight' => l.paletteMidnight,
        'ocean' => l.paletteOcean,
        'forest' => l.paletteForest,
        'espresso' => l.paletteEspresso,
        customPalette => l.paletteCustom,
        _ => id,
      };
}

/// "auto" = cihaz gündüzse Gündüz, geceyse Gece.
const autoPalette = 'auto';

/// Kullanıcının kendi yaptığı tema.
const customPalette = 'custom';

const paletteChoices = <PaletteChoice>[
  PaletteChoice('day', KarargahColors.day, Brightness.light),
  PaletteChoice('ivory', KarargahColors.ivory, Brightness.light),
  PaletteChoice('ink', KarargahColors.ink, Brightness.light),
  PaletteChoice('sepia', KarargahColors.sepia, Brightness.light),
  PaletteChoice('sage', KarargahColors.sage, Brightness.light),
  PaletteChoice('lavender', KarargahColors.lavender, Brightness.light),
  PaletteChoice('rose', KarargahColors.rose, Brightness.light),
  PaletteChoice('sky', KarargahColors.sky, Brightness.light),
  PaletteChoice('night', KarargahColors.night, Brightness.dark),
  PaletteChoice('navyGold', KarargahColors.navyGold, Brightness.dark),
  PaletteChoice('graphite', KarargahColors.graphite, Brightness.dark),
  PaletteChoice('plum', KarargahColors.plum, Brightness.dark),
  PaletteChoice('midnight', KarargahColors.midnight, Brightness.dark),
  PaletteChoice('ocean', KarargahColors.ocean, Brightness.dark),
  PaletteChoice('forest', KarargahColors.forest, Brightness.dark),
  PaletteChoice('espresso', KarargahColors.espresso, Brightness.dark),
];

PaletteChoice? paletteById(String id) {
  for (final p in paletteChoices) {
    if (p.id == id) return p;
  }
  return null;
}

/// Seçilebilir yazı tipleri. `null` aile = cihazın kendi yazısı.
class FontChoice {
  const FontChoice(this.id, this.family, this.name);

  final String id;
  final String? family;
  final String name;
}

const fontChoices = <FontChoice>[
  FontChoice('system', null, ''),
  FontChoice('times', 'Tinos', 'Times New Roman'),
  FontChoice('inter', 'Inter', 'Inter'),
  FontChoice('nunito', 'Nunito', 'Nunito'),
  FontChoice('lora', 'Lora', 'Lora'),
  FontChoice('sourceSerif', 'SourceSerif4', 'Source Serif'),
  FontChoice('plexMono', 'IBMPlexMono', 'IBM Plex Mono'),
];

String? fontFamilyFor(String id) {
  for (final f in fontChoices) {
    if (f.id == id) return f.family;
  }
  return null;
}

/// Yazı boyutu adımları.
const textScales = <double>[0.9, 1.0, 1.15, 1.3];

/// Kendi temanın üç ana rengi.
class CustomColors {
  const CustomColors({required this.background, required this.text, required this.accent});

  final Color background;
  final Color text;
  final Color accent;

  static const initial = CustomColors(
    background: Color(0xFFF6F5F1),
    text: Color(0xFF1D1D1B),
    accent: Color(0xFF0F6B5C),
  );

  KarargahColors get colors =>
      KarargahColors.derive(background: background, text: text, accent: accent);

  Brightness get brightness =>
      KarargahColors.isDarkColor(background) ? Brightness.dark : Brightness.light;

  PaletteChoice get choice => PaletteChoice(customPalette, colors, brightness);

  CustomColors copyWith({Color? background, Color? text, Color? accent}) => CustomColors(
        background: background ?? this.background,
        text: text ?? this.text,
        accent: accent ?? this.accent,
      );

  Map<String, Object?> toJson() => {
        'background': background.toARGB32(),
        'text': text.toARGB32(),
        'accent': accent.toARGB32(),
      };

  static CustomColors fromJson(Object? j) {
    if (j is! Map) return initial;
    Color c(String k, Color d) {
      final v = j[k];
      return v is int ? Color(v) : d;
    }

    return CustomColors(
      background: c('background', initial.background),
      text: c('text', initial.text),
      accent: c('accent', initial.accent),
    );
  }
}
