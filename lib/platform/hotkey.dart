import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:window_manager/window_manager.dart' show Window, WindowManager;

/// Bilgisayarda her yerden hızlı not: Ctrl+Alt+N (Mac'te Cmd+Option+N).
/// Uygulama açıkken (simge durumunda da) çalışır; pencereyi öne getirir ve
/// küçük hızlı not kutusunu açtırır.
class GlobalQuickNote {
  final _requests = StreamController<void>.broadcast();
  Stream<void> get requests => _requests.stream;

  Window? _window;

  /// Uygulamanın penceresi. Windows "şu anki pencere" olarak yalnız öndeki pencereyi
  /// verdiği için açılışta (pencere öndeyken) bulunup saklanır.
  Window? _findWindow() {
    try {
      final m = WindowManager.instance;
      final w = m.getCurrent();
      if (w != null) return w;
      final all = m.getAll();
      return all.isEmpty ? null : all.first;
    } catch (_) {
      return null;
    }
  }

  Future<void> start() async {
    if (!(Platform.isWindows || Platform.isMacOS)) return;
    try {
      _window = _findWindow();
      await hotKeyManager.unregisterAll();
      await hotKeyManager.register(
        HotKey(
          key: PhysicalKeyboardKey.keyN,
          modifiers: Platform.isMacOS
              ? [HotKeyModifier.meta, HotKeyModifier.alt]
              : [HotKeyModifier.control, HotKeyModifier.alt],
          scope: HotKeyScope.system,
        ),
        keyDownHandler: (_) => _trigger(),
      );
    } catch (_) {
      // Kısayol başka bir uygulamada kullanılıyorsa sessizce vazgeç.
    }
  }

  Future<void> _trigger() async {
    try {
      final w = _window ??= _findWindow();
      if (w != null) {
        if (w.isMinimized) w.restore();
        w.show();
        w.focus();
      }
    } catch (_) {}
    _requests.add(null);
  }
}
