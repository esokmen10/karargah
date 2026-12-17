import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;

import 'data/store.dart';
import 'features/attachments/recording.dart';
import 'features/home/home_screen.dart';
import 'l10n/app_localizations.dart';
import 'settings/app_settings.dart';
import 'sync/sync_controller.dart';
import 'theme/app_theme.dart';
import 'theme/choices.dart';
import 'platform/incoming.dart';
import 'update/updater.dart';

class KarargahApp extends StatelessWidget {
  const KarargahApp({
    super.key,
    required this.settings,
    required this.store,
    required this.sync,
    this.updater,
    this.incoming,
  });

  final AppSettings settings;
  final KarargahStore store;
  final SyncController sync;
  final UpdateController? updater;
  final Incoming? incoming;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final font = fontFamilyFor(settings.font);
        final chosen = settings.chosenPalette;
        final ThemeData light;
        final ThemeData dark;
        final ThemeMode mode;
        if (chosen == null) {
          light = AppTheme.light(fontFamily: font);
          dark = AppTheme.dark(fontFamily: font);
          mode = ThemeMode.system;
        } else {
          light = dark = AppTheme.build(chosen.colors, chosen.brightness, fontFamily: font);
          mode = chosen.brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light;
        }
        final Widget app = SyncScope(
          controller: sync,
          child: MaterialApp(
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          theme: light,
          darkTheme: dark,
          themeMode: mode,
          // Ayarlardaki yazı boyutu, cihazın kendi yazı boyutunun üstüne eklenir.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final base = mq.textScaler.scale(100) / 100;
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(base * settings.textScale)),
              child: RecordingOverlay(child: child!),
            );
          },
          locale: settings.locale,
          supportedLocales: AppSettings.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          localeListResolutionCallback: (deviceLocales, _) =>
              AppSettings.resolve(deviceLocales),
          home: HomeScreen(settings: settings, store: store, incoming: incoming),
          ),
        );
        // Ayarlar gibi açılır pencereler de görebilsin diye en dışta.
        final scoped = SettingsScope(settings: settings, child: app);
        return updater == null ? scoped : UpdateScope(controller: updater!, child: scoped);
      },
    );
  }
}
