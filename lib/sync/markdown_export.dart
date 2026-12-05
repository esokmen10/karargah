import '../data/models.dart';

/// Notun Drive'daki okunabilir kopyasının adı: "Başlık [kimlik].md".
/// Kimlik adda durur; böylece her cihaz aynı dosyayı bulur, başlık değişince
/// dosyanın sadece adı güncellenir.
String readableFileName(Note n) {
  var title = n.title.trim().isEmpty ? 'Başlıksız not' : n.title.trim();
  title = title.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (title.length > 80) title = '${title.substring(0, 80).trim()}…';
  return '$title [${n.id}].md';
}

/// "Başlık [abc123].md" → "abc123"
String? noteIdOfReadable(String fileName) =>
    RegExp(r'\[([A-Za-z0-9]+)\]\.md$').firstMatch(fileName)?.group(1);

/// Notu düz Markdown metnine çevirir. Aynı not her cihazda aynı metni üretir.
String noteToMarkdown(Note n, {required String location}) {
  final b = StringBuffer();
  final title = n.title.trim().isEmpty ? 'Başlıksız not' : n.title.trim();
  b.writeln('# $title');
  b.writeln();
  if (location.isNotEmpty) b.writeln('> Konum: $location  ');
  b.writeln('> Son düzenleme: ${_date(n.updatedAt)}');
  b.writeln();
  if (n.body.trim().isNotEmpty) {
    b.writeln(n.body.trimRight());
    b.writeln();
  }
  if (n.tasks.isNotEmpty) {
    b.writeln('## Görevler');
    b.writeln();
    for (final t in n.tasks) {
      b.writeln('- [${t.done ? 'x' : ' '}] ${t.text}');
    }
    b.writeln();
  }
  if (n.attachments.isNotEmpty) {
    b.writeln('## Ekler');
    b.writeln();
    for (final a in n.attachments) {
      b.writeln('- ${a.name} (Ekler klasöründe: ${a.fileName})');
    }
    b.writeln();
  }
  return b.toString();
}

String _date(DateTime d) {
  final l = d.toUtc();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)} (UTC)';
}
