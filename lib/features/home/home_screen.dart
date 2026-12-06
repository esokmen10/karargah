import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../l10n/app_localizations.dart';
import '../common/dialogs.dart' show showQuickNoteDialog;
import '../../platform/incoming.dart';
import '../settings/settings_page.dart';
import '../../settings/app_settings.dart';
import '../../sync/sync_controller.dart';
import '../../update/update_ui.dart';
import '../../update/updater.dart';
import 'desktop_layout.dart';
import 'home_controller.dart';
import 'mobile_layout.dart';

/// Ana ekran. Genişlik 900 pikselin üzerindeyse bilgisayar düzeni,
/// altındaysa telefon düzeni gösterilir.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.settings, required this.store, this.incoming});

  final AppSettings settings;
  final KarargahStore store;
  final Incoming? incoming;

  static const double wideBreakpoint = 900;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final HomeController _home = HomeController(widget.store);
  StreamSubscription<String>? _incoming;
  StreamSubscription<void>? _quick;
  bool _quickOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final inc = widget.incoming;
    if (inc != null) {
      _incoming = inc.openNote.listen(_openNote);
      _quick = inc.quickNoteRequests.listen((_) => _quickNote());
      if (inc.pendingQuickNote) {
        inc.pendingQuickNote = false;
        WidgetsBinding.instance.addPostFrameCallback((_) => _quickNote());
      }
      final first = inc.pendingNoteId;
      if (first != null) {
        inc.pendingNoteId = null;
        WidgetsBinding.instance.addPostFrameCallback((_) => _openNote(first));
      }
    }
  }

  bool get _wide => MediaQuery.sizeOf(context).width >= HomeScreen.wideBreakpoint;

  /// Paylaşılan içerik, hızlı not ya da kısayolla açılan not.
  void _openNote(String id) {
    if (!mounted) return;
    if (_wide) {
      _home.selectNote(id);
    } else {
      final nav = Navigator.of(context);
      nav.popUntil((r) => r.isFirst);
      nav.push(MaterialPageRoute<void>(builder: (_) => NoteEditorPage(store: widget.store, noteId: id)));
    }
  }

  /// Genel kısayolla açılan küçük hızlı not kutusu; Hızlı Notlar'a kaydeder.
  Future<void> _quickNote() async {
    if (!mounted || _quickOpen) return;
    _quickOpen = true;
    final saved = await showQuickNoteDialog(context, widget.store);
    _quickOpen = false;
    if (saved && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).quickNoteSaved), duration: const Duration(seconds: 2)),
      );
    }
  }

  void _newNote() {
    final parent =
        _wide && _home.view == HomeView.folder ? _home.folderId : widget.store.defaultNoteParent;
    _openNote(widget.store.createNote(parentId: parent).id);
  }

  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    void search() {
      if (_wide) {
        if (_home.view != HomeView.folder && _home.view != HomeView.allNotes && _home.view != HomeView.inbox) {
          _home.showAllNotes();
        }
        WidgetsBinding.instance.addPostFrameCallback((_) => _home.searchFocus.requestFocus());
      }
    }

    void settings() => showSettings(context, widget.settings);
    return {
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): _newNote,
      const SingleActivator(LogicalKeyboardKey.keyN, meta: true): _newNote,
      const SingleActivator(LogicalKeyboardKey.keyF, control: true): search,
      const SingleActivator(LogicalKeyboardKey.keyF, meta: true): search,
      const SingleActivator(LogicalKeyboardKey.comma, control: true): settings,
      const SingleActivator(LogicalKeyboardKey.comma, meta: true): settings,
    };
  }

  @override
  void dispose() {
    _incoming?.cancel();
    _quick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.store.flush();
    _home.dispose();
    super.dispose();
  }

  /// Arka plana alınırken kayıtları yaz ve eşitle; öne gelince Drive'dan yenilikleri al.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final sync = SyncScope.maybeOf(context);
    if (state == AppLifecycleState.resumed) {
      // Ana ekran widget'ında işaretlenen görevleri önce uygula, sonra eşitle.
      final w = widget.incoming?.widgets;
      if (w == null) {
        sync?.syncNow();
      } else {
        w.applyPendingToggles().whenComplete(() => sync?.syncNow());
      }
    } else {
      widget.store.flush();
      if (state == AppLifecycleState.paused) {
        sync?.syncNow();
        // Uygulama arka plana geçince kilitli klasörler yeniden kilitlenir.
        widget.store.lock();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = CallbackShortcuts(
      bindings: _shortcuts,
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= HomeScreen.wideBreakpoint) {
              return DesktopLayout(store: widget.store, home: _home, settings: widget.settings);
            }
            return MobileLayout(store: widget.store, settings: widget.settings);
          },
        ),
      ),
    );
    final update = UpdateScope.maybeOf(context);
    if (update == null || !update.bannerVisible) return layout;
    // Şerit üstteyken alttaki ekran durum çubuğu boşluğunu ikinci kez bırakmasın.
    return Column(
      children: [
        const UpdateBanner(),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: layout),
        ),
      ],
    );
  }
}
