import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// "#1F3A68" biçiminde yazar.
String hexOf(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Color? parseHex(String s) {
  final t = s.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(t)) return null;
  return Color(0xFF000000 | int.parse(t, radix: 16));
}

/// Hazır renkler (açık zeminler, koyu zeminler, yazılar, vurgular).
const _presets = <Color>[
  Color(0xFFFFFFFF), Color(0xFFF6F5F1), Color(0xFFF7F3EA), Color(0xFFF3ECDF),
  Color(0xFFF2F4EF), Color(0xFFF1F6F9), Color(0xFFF5F3F8), Color(0xFFF8F2F1),
  Color(0xFF000000), Color(0xFF12161F), Color(0xFF1A1A1A), Color(0xFF181A18),
  Color(0xFF0E1B22), Color(0xFF121A14), Color(0xFF1C1612), Color(0xFF18141C),
  Color(0xFF1D1D1B), Color(0xFF2A2321), Color(0xFF1A1F2B), Color(0xFF3B2F23),
  Color(0xFFECEBE6), Color(0xFFE8E6E0), Color(0xFFF0E8E0), Color(0xFFE3EEF2),
  Color(0xFF0F6B5C), Color(0xFF1F3A68), Color(0xFF7A1F2B), Color(0xFF8A5A2B),
  Color(0xFF4F6F52), Color(0xFF5B4B8A), Color(0xFFA0525C), Color(0xFF1F6E9C),
  Color(0xFF3FB8A1), Color(0xFFD4AF5A), Color(0xFFD08A5B), Color(0xFFB79CE0),
  Color(0xFF4FC3F7), Color(0xFF8FBF6A), Color(0xFFD9A066), Color(0xFFE57373),
];

/// Renk seçme penceresi: hazır renkler, ton/doygunluk/parlaklık sürgüleri ve kod.
Future<Color?> showColorPickerDialog(BuildContext context, {required String title, required Color initial}) {
  return showDialog<Color>(
    context: context,
    builder: (_) => _ColorPickerDialog(title: title, initial: initial),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.title, required this.initial});

  final String title;
  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: hexOf(widget.initial));

  Color get _color => _hsv.toColor();

  void _setColor(Color c, {bool updateHex = true}) {
    setState(() {
      // Gri renklerde ton kaybolmasın diye eski tonu koru.
      final next = HSVColor.fromColor(c);
      _hsv = next.saturation == 0 ? next.withHue(_hsv.hue) : next;
      if (updateHex) _hex.text = hexOf(c);
    });
  }

  void _setHsv(HSVColor h) {
    setState(() {
      _hsv = h;
      _hex.text = hexOf(h.toColor());
    });
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  Widget _slider(String label, double value, double max, ValueChanged<double> onChanged, List<Color> track) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        Container(
          height: 10,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            gradient: LinearGradient(colors: track),
          ),
        ),
        Slider(value: value, max: max, onChanged: onChanged),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in _presets)
                    InkWell(
                      onTap: () => _setColor(p),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: p,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.toARGB32() == _color.toARGB32() ? scheme.primary : scheme.outline,
                            width: p.toARGB32() == _color.toARGB32() ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _slider(
                l.colorHue,
                _hsv.hue,
                360,
                (v) => _setHsv(_hsv.withHue(v)),
                [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor()],
              ),
              _slider(
                l.colorSaturation,
                _hsv.saturation,
                1,
                (v) => _setHsv(_hsv.withSaturation(v)),
                [_hsv.withSaturation(0).toColor(), _hsv.withSaturation(1).toColor()],
              ),
              _slider(
                l.colorBrightness,
                _hsv.value,
                1,
                (v) => _setHsv(_hsv.withValue(v)),
                [const Color(0xFF000000), _hsv.withValue(1).toColor()],
              ),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _color,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outline),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _hex,
                      decoration: const InputDecoration(labelText: 'HEX'),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
                        LengthLimitingTextInputFormatter(7),
                      ],
                      onChanged: (v) {
                        final c = parseHex(v);
                        if (c != null) _setColor(c, updateHex: false);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.cancel)),
        FilledButton(onPressed: () => Navigator.of(context).pop(_color), child: Text(l.save)),
      ],
    );
  }
}
