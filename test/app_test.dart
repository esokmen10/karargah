import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/app.dart';
import 'package:karargah/data/models.dart';
import 'package:karargah/data/repository.dart';
import 'package:karargah/data/store.dart';
import 'package:karargah/settings/app_settings.dart';
import 'package:karargah/sync/sync_controller.dart';
import 'package:karargah/theme/karargah_colors.dart';
import 'package:material_ui/material_ui.dart';

Future<KarargahStore> _store() async {
  final s = KarargahStore(MemoryRepository());
  await s.load();
  return s;
}

KarargahApp _app(KarargahStore store, AppSettings settings) => KarargahApp(
      settings: settings,
      store: store,
      sync: SyncController(store: store, repo: MemoryRepository()),
    );

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Boş uygulama telefonda karşılama ekranını gösterir', (tester) async {
    _size(tester, const Size(390, 844));
    final store = await _store();
    await tester.pumpWidget(
      _app(store, AppSettings(locale: const Locale('tr'))),
    );
    await tester.pumpAndSettle();

    expect(find.text("Karargâh'a hoş geldin"), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('Bilgisayarda kitaplık ağacı ve not açılır', (tester) async {
    _size(tester, const Size(1280, 800));
    final store = await _store();
    final p = store.createFolder(kind: NodeKind.project, name: 'Kişisel');
    final lib = store.createFolder(kind: NodeKind.folder, name: 'Okumalar', parentId: p.id);
    store.createNote(parentId: lib.id, title: 'Okuma notu');

    await tester.pumpWidget(
      _app(store, AppSettings(locale: const Locale('tr'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('KİTAPLIKLAR'), findsOneWidget);
    expect(find.text('Kişisel'), findsWidgets);

    await tester.tap(find.text('Okuma notu').first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Okuma notu'), findsOneWidget);
  });

  testWidgets('Telefonda proje sekmesinden klasöre girilir', (tester) async {
    _size(tester, const Size(390, 844));
    final store = await _store();
    final p = store.createFolder(kind: NodeKind.project, name: 'İş Projeleri');
    store.createFolder(kind: NodeKind.folder, name: '1. Hafta', parentId: p.id);

    await tester.pumpWidget(
      _app(store, AppSettings(locale: const Locale('tr'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kitaplıklar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('İş Projeleri'));
    await tester.pumpAndSettle();
    expect(find.text('1. Hafta'), findsOneWidget);
  });

  testWidgets('İngilizceye geçilebilir', (tester) async {
    _size(tester, const Size(390, 844));
    final store = await _store();
    final settings = AppSettings(locale: const Locale('tr'));
    await tester.pumpWidget(_app(store, settings));
    settings.setLocale(const Locale('en'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Karargâh'), findsOneWidget);
  });

  test('Ayarlar kaydedilip geri okunur', () {
    final s = AppSettings(
      palette: 'navyGold',
      font: 'lora',
      textScale: 1.15,
      locale: const Locale('en'),
    );
    final back = AppSettings.fromJson(s.toJson());
    expect(back.palette, 'navyGold');
    expect(back.font, 'lora');
    expect(back.textScale, 1.15);
    expect(back.locale, const Locale('en'));
    final empty = AppSettings.fromJson(null);
    expect(empty.palette, 'auto');
    expect(empty.font, 'times');
    expect(empty.textScale, 1.0);
    // Eski sürümün kaydı
    expect(AppSettings.fromJson({'theme': 'dark'}).palette, 'night');
    expect(AppSettings.fromJson({'palette': 'yok', 'font': 'yok', 'fontTimes': true}).font, 'system');
    // 1.1.4'e geçişte bir kereliğine Times New Roman
    expect(AppSettings.fromJson({'font': 'inter'}).font, 'times');
    expect(AppSettings.fromJson({'font': 'inter', 'fontTimes': true}).font, 'inter');
  });

  test("Desteklenmeyen cihaz dili Türkçe'ye düşer", () {
    expect(AppSettings.resolve(const [Locale('de')]), const Locale('tr'));
    expect(AppSettings.resolve(const [Locale('en', 'US')]), const Locale('en'));
  });

  test('Gündüz paleti sabit kalır', () {
    expect(KarargahColors.day.background, const Color(0xFFF6F5F1));
    expect(KarargahColors.day.text, const Color(0xFF1D1D1B));
    expect(KarargahColors.day.accent, const Color(0xFF0F6B5C));
  });
}
