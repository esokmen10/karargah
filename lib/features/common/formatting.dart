import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';

/// Proje renkleri (ilk renk = uygulamanın ana rengi).
const projectColors = <Color>[
  Color(0xFF0F6B5C),
  Color(0xFF2B59C3),
  Color(0xFFC2410C),
  Color(0xFF7C3AED),
  Color(0xFFB45309),
  Color(0xFFBE185D),
  // Sonradan eklenenler (eski renklerin sırası değişmesin diye sonda)
  Color(0xFF4B5320), // zeytin
  Color(0xFF8B1E2B), // bordo
  Color(0xFF1F3A68), // lacivert
  Color(0xFFC9A227), // pirinç
  Color(0xFF0E7490), // petrol
  Color(0xFF15803D), // yeşil
  Color(0xFF65A30D), // fıstık
  Color(0xFFDC2626), // kırmızı
  Color(0xFFEA580C), // turuncu
  Color(0xFFCA8A04), // hardal
  Color(0xFF9D174D), // mürdüm
  Color(0xFFDB2777), // pembe
  Color(0xFF6D28D9), // mor
  Color(0xFF4F46E5), // çivit
  Color(0xFF0284C7), // gök mavisi
  Color(0xFF0D9488), // turkuaz
  Color(0xFF78716C), // taş
  Color(0xFF475569), // arduvaz
  Color(0xFF7C2D12), // kahve
  Color(0xFF3F3F46), // füme
];

Color projectColor(int index) =>
    projectColors[index.clamp(0, projectColors.length - 1).toInt()];

String _two(int v) => v.toString().padLeft(2, '0');

/// "Bugün 14:20", "Dün 09:05" veya "28.11.2026".
String formatWhen(BuildContext context, DateTime when) {
  final l = AppLocalizations.of(context);
  final local = when.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final time = '${_two(local.hour)}:${_two(local.minute)}';
  final diff = today.difference(day).inDays;
  if (diff == 0) return l.today(time);
  if (diff == 1) return l.yesterday(time);
  return '${_two(local.day)}.${_two(local.month)}.${local.year}';
}

/// Liste için kısa tarih: bugünse saat ("14:20"), bu yıl ise "6 Ara", değilse "06.12.2025".
String formatWhenShort(BuildContext context, DateTime when) {
  final local = when.toLocal();
  final now = DateTime.now();
  if (local.year == now.year && local.month == now.month && local.day == now.day) {
    return '${_two(local.hour)}:${_two(local.minute)}';
  }
  if (local.year == now.year) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    const tr = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    const enM = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final m = (en ? enM : tr)[local.month - 1];
    return en ? '$m ${local.day}' : '${local.day} $m';
  }
  return '${_two(local.day)}.${_two(local.month)}.${local.year}';
}

String noteTitle(BuildContext context, Note n) => n.title.trim().isEmpty
    ? AppLocalizations.of(context).untitledNote
    : n.title.trim();

String kindLabel(BuildContext context, NodeKind k) {
  final l = AppLocalizations.of(context);
  switch (k) {
    case NodeKind.project:
      return l.kindProject;
    case NodeKind.folder:
      return l.kindFolder;
  }
}

/// Kitaplık = renkli kare, klasör = klasör simgesi.
class FolderGlyph extends StatelessWidget {
  const FolderGlyph({super.key, required this.folder, this.size = 18});

  final Folder folder;
  final double size;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    if (folder.locked) {
      return Icon(
        Icons.lock_outline,
        size: size,
        color: folder.kind == NodeKind.project ? projectColor(folder.colorIndex) : muted,
      );
    }
    switch (folder.kind) {
      case NodeKind.project:
        return SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Container(
              width: size * 0.6,
              height: size * 0.6,
              decoration: BoxDecoration(
                color: projectColor(folder.colorIndex),
                borderRadius: BorderRadius.circular(size * 0.18),
              ),
            ),
          ),
        );
      case NodeKind.folder:
        return Icon(Icons.folder_outlined, size: size, color: muted);
    }
  }
}
