import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../sync/sync_controller.dart';

/// "Google ile bağlan": masaüstünde tarayıcı açılacağını söyler, hata olursa bildirir.
Future<void> connectGoogle(BuildContext context, SyncController sync) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  if (!sync.canSignIn) {
    messenger.showSnackBar(SnackBar(content: Text(l.driveNotConfigured)));
    return;
  }
  if (!Platform.isAndroid) {
    messenger.showSnackBar(
      SnackBar(content: Text(l.driveDesktopHint), duration: const Duration(seconds: 8)),
    );
  }
  try {
    await sync.signIn();
    messenger.hideCurrentSnackBar();
  } catch (e) {
    debugPrint('Google girişi başarısız: $e');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.driveSignInFailed)));
  }
}
