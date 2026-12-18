import 'package:material_ui/material_ui.dart';

/// Notun hizası (models.dart'taki dizgi) → Flutter TextAlign.
TextAlign noteTextAlign(String a) => switch (a) {
      'center' => TextAlign.center,
      'right' => TextAlign.right,
      'justify' => TextAlign.justify,
      _ => TextAlign.left,
    };

IconData alignIcon(String a) => switch (a) {
      'center' => Icons.format_align_center,
      'right' => Icons.format_align_right,
      'justify' => Icons.format_align_justify,
      _ => Icons.format_align_left,
    };
