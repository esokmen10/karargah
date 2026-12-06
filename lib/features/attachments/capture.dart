import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';

/// Kamerayla fotoğraf çeker; dosya yolunu döndürür (vazgeçilirse null).
Future<String?> capturePhoto() async {
  final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85);
  return x?.path;
}

/// Belge tarayıcıyı açar; taranan PDF'in yolunu döndürür (vazgeçilirse null).
Future<String?> scanDocument() async {
  final scanner = DocumentScanner(
    options: DocumentScannerOptions(
      documentFormats: const {DocumentFormat.pdf},
      mode: ScannerMode.full,
      isGalleryImport: true,
      pageLimit: 50,
    ),
  );
  try {
    final res = await scanner.scanDocument();
    final pdf = res.pdf?.uri;
    if (pdf == null) return null;
    return pdf.startsWith('file://') ? Uri.parse(pdf).toFilePath() : pdf;
  } finally {
    await scanner.close();
  }
}

/// "Foto 2026-12-06 12.30.jpg" gibi zaman damgalı ad.
String stampedName(String prefix, String ext) {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '$prefix ${n.year}-${two(n.month)}-${two(n.day)} ${two(n.hour)}.${two(n.minute)}.$ext';
}
