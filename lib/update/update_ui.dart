import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'updater.dart';

/// Ekranın üstünde çıkan ince güncelleme şeridi. Güncelleme yoksa yer kaplamaz.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final u = UpdateScope.maybeOf(context);
    if (u == null || !u.bannerVisible) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final version = u.info?.version ?? '';
    final (String text, Widget? action) = u.installFailed
        ? (u.platform == 'macos' ? l.updateInstallFailedMac : l.updateInstallFailed, null)
        : switch (u.phase) {
      UpdatePhase.downloading => (
          l.updateDownloading(version, (u.progress * 100).round()),
          null,
        ),
      UpdatePhase.ready when u.isDesktop => (
          l.updateReadyDesktop(version),
          FilledButton(onPressed: u.install, child: Text(l.updateRestart)),
        ),
      UpdatePhase.ready => (
          l.updateAvailable(version),
          FilledButton(onPressed: u.install, child: Text(l.updateInstall)),
        ),
      _ => (
          l.updateAvailable(version),
          FilledButton(onPressed: u.download, child: Text(l.updateDownload)),
        ),
    };
    return Material(
      color: scheme.primaryContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          child: Row(
            children: [
              Icon(Icons.system_update_alt, size: 20, color: scheme.onPrimaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: TextStyle(color: scheme.onPrimaryContainer)),
                    if (!u.installFailed && u.phase == UpdatePhase.downloading)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, right: 8),
                        child: LinearProgressIndicator(value: u.progress),
                      ),
                  ],
                ),
              ),
              ?action,
              if (u.installFailed || u.phase != UpdatePhase.downloading)
                TextButton(
                  onPressed: u.dismissBanner,
                  child: Text(l.updateLater),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ayarlar'daki "Güncellemeler" bölümü.
class UpdateSection extends StatelessWidget {
  const UpdateSection({super.key});

  @override
  Widget build(BuildContext context) {
    final u = UpdateScope.maybeOf(context);
    if (u == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final String status;
    Widget? button;
    if (!u.isSupported) {
      status = l.updateDevBuild;
    } else {
      switch (u.phase) {
        case UpdatePhase.checking:
          status = l.updateChecking;
        case UpdatePhase.upToDate:
          status = l.updateUpToDate;
          button = OutlinedButton(onPressed: u.check, child: Text(l.updateCheck));
        case UpdatePhase.available:
          status = l.updateAvailable(u.info!.version);
          button = FilledButton(onPressed: u.download, child: Text(l.updateDownload));
        case UpdatePhase.downloading:
          status = l.updateDownloading(u.info?.version ?? '', (u.progress * 100).round());
        case UpdatePhase.ready:
          status = u.isDesktop ? l.updateReadyDesktop(u.info!.version) : l.updateAvailable(u.info!.version);
          button = FilledButton(
            onPressed: u.install,
            child: Text(u.isDesktop ? l.updateRestart : l.updateInstall),
          );
        case UpdatePhase.failed:
          status = l.updateFailed;
          button = OutlinedButton(onPressed: u.check, child: Text(l.updateCheck));
        case UpdatePhase.idle:
          status = '';
          button = OutlinedButton(onPressed: u.check, child: Text(l.updateCheck));
      }
    }
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.updateSection, style: textTheme.titleSmall),
          const SizedBox(height: 8),
          Text(l.updateCurrent(u.currentVersion.isEmpty ? '–' : u.currentVersion)),
          if (status.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(status, style: TextStyle(color: muted, fontSize: 12)),
          ],
          if (u.phase == UpdatePhase.downloading)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(value: u.progress),
            ),
          if (button != null) ...[const SizedBox(height: 8), button],
        ],
      ),
    );
  }
}
