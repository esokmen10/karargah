import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../sync/sync_controller.dart';
import '../../theme/karargah_colors.dart';
import '../common/drive_actions.dart';
import '../common/formatting.dart';

/// İlk açılış: henüz proje yokken.
class Welcome extends StatelessWidget {
  const Welcome({super.key, required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppMark(size: 72),
                const SizedBox(height: 20),
                Text(
                  l.emptyTitle,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: c.text),
                ),
                const SizedBox(height: 8),
                Text(
                  l.emptyBody,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: c.textMuted, height: 1.5),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add),
                  label: Text(l.createFirstProject),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Uygulama logosu: nane zeminde yumuşak bir kalem.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  static const _mint = Color(0xFFCFEDE4);
  static const _teal = Color(0xFF0A4A40);
  static const _mid = Color(0xFFE58C7C);
  static const _light = Color(0xFFEADFD2);
  static const _lead = Color(0xFF1C2622);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 64, 64), const Radius.circular(16)),
      Paint()..color = _mint,
    );
    // Kalemi ortalayıp biraz büyüt (simge dosyalarıyla aynı oran).
    canvas.translate(33, 31);
    canvas.scale(1.35);
    canvas.translate(-33, -31);
    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);
    canvas.drawPath(
      poly(const [Offset(38.5, 18.5), Offset(45.5, 25.5), Offset(27.5, 43.5), Offset(20.5, 36.5)]),
      Paint()..color = _teal,
    );
    canvas.drawPath(
      poly(const [Offset(20.5, 36.5), Offset(27.5, 43.5), Offset(18, 46)]),
      Paint()..color = _light,
    );
    canvas.drawPath(
      poly(const [Offset(18.9, 42.6), Offset(18, 46), Offset(21.4, 44.9)]),
      Paint()..color = _lead,
    );
    final eraser = Path()
      ..moveTo(38.5, 18.5)
      ..lineTo(45.5, 25.5)
      ..lineTo(48, 23)
      ..arcToPoint(const Offset(48, 18.8), radius: const Radius.circular(3), clockwise: false)
      ..lineTo(45.2, 16)
      ..arcToPoint(const Offset(41, 16), radius: const Radius.circular(3), clockwise: false)
      ..close();
    canvas.drawPath(eraser, Paint()..color = _mid);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Uygulama adı ve logosu (sol menünün üstü).
class Brand extends StatelessWidget {
  const Brand({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(
      children: [
        const AppMark(size: 32),
        const SizedBox(width: 10),
        Text(
          l.appTitle,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Eşitleme durumu: Drive'a bağlı değilse "Notlar bu cihazda".
class SyncStatus extends StatelessWidget {
  const SyncStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KarargahColors.of(context);
    final l = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final sync = SyncScope.maybeOf(context);
    final phase = sync?.phase ?? SyncPhase.disconnected;

    final (IconData icon, String title, String detail) = switch (phase) {
      SyncPhase.disconnected => (
          Icons.devices_outlined,
          l.syncLocalOnly,
          sync != null && sync.canSignIn ? l.driveTapToConnect : l.syncLocalOnlyDetail,
        ),
      SyncPhase.syncing => (Icons.sync, l.syncing, ''),
      SyncPhase.idle => (
          Icons.cloud_done_outlined,
          l.syncedAt,
          sync?.lastSyncedAt == null ? '' : formatWhen(context, sync!.lastSyncedAt!),
        ),
      SyncPhase.error => (
          Icons.cloud_off_outlined,
          l.syncFailed,
          sync != null && sync.needsReconnect ? l.syncReconnectDetail : l.syncFailedDetail,
        ),
    };

    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: sync == null
            ? null
            : sync.isConnected
                ? (sync.needsReconnect ? () => connectGoogle(context, sync) : sync.syncNow)
                : sync.canSignIn && !sync.signingIn
                    ? () => connectGoogle(context, sync)
                    : null,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: phase == SyncPhase.error ? Theme.of(context).colorScheme.error : c.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: c.text),
                    ),
                    if (detail.isNotEmpty)
                      Text(detail, style: textTheme.bodySmall?.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
