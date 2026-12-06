import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/repository.dart';
import 'data/store.dart';
import 'settings/app_settings.dart';
import 'sync/google_auth.dart';
import 'sync/sync_controller.dart';
import 'platform/home_widgets.dart';
import 'platform/hotkey.dart';
import 'platform/incoming.dart';
import 'update/updater.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final base = await getApplicationSupportDirectory();
  final dataDir = Directory('${base.path}/Karargah');
  if (Platform.isMacOS) await _moveOutOfSandbox(dataDir);
  final repo = FileRepository(dataDir);
  final store = KarargahStore(repo);
  await store.load();
  final sync = SyncController(store: store, repo: repo, auth: GoogleAuth.forPlatform(dataDir));
  // Önceki Google oturumu varsa arka planda bağlan (açılışı bekletmez).
  sync.restoreSession();
  final settings = AppSettings.fromJson(store.loadedSettings);
  void applySort() => store.sort =
      NoteSort.values.firstWhere((s) => s.name == settings.sort, orElse: () => NoteSort.updated);
  applySort();
  Timer? saveLater;
  settings.addListener(() {
    applySort();
    // Bölme genişliği sürüklenirken her piksel için diske yazmayalım.
    saveLater?.cancel();
    saveLater = Timer(const Duration(milliseconds: 400), () => store.saveSettings(settings.toJson()));
  });
  store.ensureQuickNotes();
  unawaited(store.cleanUnusedAttachments());
  final incoming = Incoming(store);
  await incoming.start();
  final updater = UpdateController(beforeRestart: store.flush)..start();
  final quick = GlobalQuickNote();
  unawaited(quick.start());
  quick.requests.listen((_) => incoming.requestQuickNote());
  final widgets = HomeWidgets(store, settings)..start();
  unawaited(widgets.applyPendingToggles());
  incoming.widgets = widgets;
  runApp(KarargahApp(settings: settings, store: store, sync: sync, updater: updater, incoming: incoming));
}

/// macOS'ta eski sürümler "kum havuzu" içinde çalışıyordu ve notlarını
/// ~/Library/Containers/... altında tutuyordu. Kendini güncelleyebilmek için
/// kum havuzu kaldırıldı; ilk açılışta eski notlar yeni yerine kopyalanır.
/// (Eski klasör silinmez, yedek olarak kalır.)
Future<void> _moveOutOfSandbox(Directory dataDir) async {
  try {
    if (await dataDir.exists()) return;
    final home = Platform.environment['HOME'];
    if (home == null) return;
    final bundle = dataDir.parent.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final old = Directory(
      '$home/Library/Containers/$bundle/Data/Library/Application Support/$bundle/Karargah',
    );
    if (old.path == dataDir.path || !await old.exists()) return;
    await for (final e in old.list(recursive: true, followLinks: false)) {
      final rel = e.path.substring(old.path.length);
      if (e is Directory) {
        await Directory('${dataDir.path}$rel').create(recursive: true);
      } else if (e is File) {
        final target = File('${dataDir.path}$rel');
        await target.parent.create(recursive: true);
        await e.copy(target.path);
      }
    }
  } catch (_) {
    // Taşıma olmazsa uygulama boş açılır; Drive bağlanınca notlar geri gelir.
  }
}
