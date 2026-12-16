import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/repository.dart';
import '../data/store.dart';
import 'drive_remote_store.dart';
import 'google_auth.dart';
import 'remote_store.dart';
import 'sync_engine.dart';

enum SyncPhase { disconnected, idle, syncing, error }

/// Eşitlemenin ne zaman çalışacağını yönetir: değişiklikten kısa süre sonra,
/// düzenli aralıklarla ve elle. Durumu arayüze bildirir.
class SyncController extends ChangeNotifier {
  SyncController({
    required this.store,
    required this.repo,
    this.auth,
    this.debounce = const Duration(seconds: 3),
    this.interval = const Duration(minutes: 2),
  });

  final KarargahStore store;
  final Repository repo;

  /// Google girişi (testlerde ve kimliksiz derlemelerde `null`).
  final GoogleAuth? auth;
  final Duration debounce;
  final Duration interval;

  RemoteStore? _remote;
  SyncPhase phase = SyncPhase.disconnected;
  DateTime? lastSyncedAt;
  Object? lastError;
  SyncReport? lastReport;

  Timer? _debounceTimer;
  Timer? _periodic;
  bool _running = false;
  bool _again = false;
  int _seenRevision = 0;

  bool get isConnected => _remote != null;

  /// Bu sürümde Google ile bağlanmak mümkün mü?
  bool get canSignIn => auth?.isConfigured ?? false;

  /// Bağlı Google hesabının e-postası.
  String? accountEmail;
  bool signingIn = false;

  /// Uygulama açılırken önceki Google oturumunu sessizce geri yükler.
  Future<void> restoreSession() async {
    final a = auth;
    if (a == null || !a.isConfigured) return;
    try {
      final client = await a.restore();
      if (client == null) return;
      await _prepareState(a.email);
      accountEmail = a.email;
      connect(DriveRemoteStore(client));
    } catch (e) {
      debugPrint('Oturum geri yüklenemedi: $e');
    }
  }

  /// Kullanıcıdan izin isteyip Drive'a bağlanır. Hata olursa fırlatır.
  Future<void> signIn() async {
    final a = auth;
    if (a == null || !a.isConfigured) throw StateError('Google bağlantısı yapılandırılmamış');
    signingIn = true;
    notifyListeners();
    try {
      final client = await a.signIn();
      await _prepareState(a.email);
      accountEmail = a.email;
      connect(DriveRemoteStore(client));
    } finally {
      signingIn = false;
      notifyListeners();
    }
  }

  /// Google oturumunun süresi dolmuş ya da izin geri alınmış: yeniden bağlanmak gerekir.
  bool get needsReconnect {
    if (phase != SyncPhase.error || lastError == null) return false;
    final e = '$lastError'.toLowerCase();
    return const [
      'invalid_grant',
      'invalid_token',
      'unauthorized',
      'unauthenticated',
      'status: 401',
      'statuscode: 401',
      'refresh',
      'access was denied',
      'token has been expired',
    ].any(e.contains);
  }

  /// Kullanıcıya gösterilecek kısa hata açıklaması.
  String? get errorSummary {
    final e = lastError;
    if (phase != SyncPhase.error || e == null) return null;
    final s = '$e'.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s.length > 180 ? '${s.substring(0, 180)}…' : s;
  }

  Future<void> signOut() async {
    disconnect();
    await auth?.signOut();
    accountEmail = null;
    // Başka bir hesapla bağlanınca eski hesabın durumu karışmasın.
    await repo.saveSyncState({});
    notifyListeners();
  }

  /// Önceki eşitleme durumu başka bir hesaba aitse sıfırlar
  /// (aksi hâlde yeni hesapta olmayan notlar "silinmiş" sanılabilirdi).
  Future<void> _prepareState(String? email) async {
    final state = await repo.loadSyncState();
    final previous = state?['account'] as String?;
    if (state == null || (email != null && previous != email)) {
      await repo.saveSyncState({'version': 1, 'account': email, 'hashes': {}, 'fileIds': {}});
    }
  }

  void connect(RemoteStore remote) {
    _remote = remote;
    phase = SyncPhase.idle;
    _seenRevision = store.localRevision;
    store.addListener(_onStoreChanged);
    _periodic?.cancel();
    _periodic = Timer.periodic(interval, (_) => syncNow());
    notifyListeners();
    syncNow();
  }

  void disconnect() {
    store.removeListener(_onStoreChanged);
    _debounceTimer?.cancel();
    _periodic?.cancel();
    _remote = null;
    phase = SyncPhase.disconnected;
    notifyListeners();
  }

  void _onStoreChanged() {
    if (store.localRevision == _seenRevision) return; // Drive'dan gelen değişiklik
    _seenRevision = store.localRevision;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, syncNow);
  }

  /// Drive'da kaplanan alan (bağlı değilse null).
  Future<DriveUsage?> usage() async {
    final remote = _remote;
    if (remote == null) return null;
    try {
      return await remote.usage();
    } catch (_) {
      return null;
    }
  }

  /// Drive'daki "Ekler" klasöründe hiçbir notun (çöptekiler dahil) kullanmadığı
  /// dosyaları siler. Önce eşitler ki başka cihazdan gelen notlar da hesaba katılsın.
  /// Silinen dosya sayısını döndürür; bağlı değilse ya da eşitleme olmadıysa null.
  Future<int?> cleanUnusedAttachments() async {
    final remote = _remote;
    if (remote == null) return null;
    await syncNow();
    if (phase == SyncPhase.error || store.allNotesCount == 0) return null;
    final used = {for (final a in store.allAttachments) a.fileName};
    var deleted = 0;
    for (final e in await remote.list(folder: attachmentsFolder)) {
      if (used.contains(e.name)) continue;
      try {
        await remote.delete(e.id);
        deleted++;
      } catch (_) {}
    }
    return deleted;
  }

  Future<void> syncNow() async {
    final remote = _remote;
    if (remote == null) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    phase = SyncPhase.syncing;
    notifyListeners();
    try {
      lastReport = await SyncEngine(store: store, remote: remote, repo: repo).run();
      _seenRevision = store.localRevision;
      lastSyncedAt = DateTime.now();
      lastError = null;
      phase = SyncPhase.idle;
    } catch (e) {
      lastError = e;
      phase = SyncPhase.error;
      debugPrint('Eşitleme hatası: $e');
    } finally {
      _running = false;
      notifyListeners();
    }
    if (_again && _remote != null) {
      _again = false;
      await syncNow();
    }
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}

/// Eşitleme durumunu ağaçtaki widget'lara ulaştırır.
class SyncScope extends InheritedNotifier<SyncController> {
  const SyncScope({super.key, required SyncController controller, required super.child})
      : super(notifier: controller);

  static SyncController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SyncScope>()?.notifier;
}
