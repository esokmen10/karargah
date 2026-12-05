import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

/// Uygulamanın sürüm numarası. Derleme sırasında pubspec.yaml'dan
/// `--dart-define=APP_VERSION=...` ile verilir. Boşsa (geliştirme derlemesi)
/// güncelleme denetlenmez.
const String appVersion = String.fromEnvironment('APP_VERSION');

/// Yeni sürümlerin yayımlandığı herkese açık depo (sadece kurulum dosyaları; kod yok).
const String releasesRepo = 'esokmen10/karargah-surumler';

/// "v0.3.1" ya da "0.3.1" → [0, 3, 1]. Okunamazsa boş liste.
List<int> parseVersion(String text) {
  final clean = text.trim().replaceFirst(RegExp('^[vV]'), '').split('+').first;
  final parts = clean.split('.');
  final out = <int>[];
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null) return const [];
    out.add(n);
  }
  return out;
}

/// [a] sürümü [b]'den yeniyse true.
bool isNewer(String a, String b) {
  final x = parseVersion(a);
  final y = parseVersion(b);
  if (x.isEmpty || y.isEmpty) return false;
  for (var i = 0; i < 3; i++) {
    final xi = i < x.length ? x[i] : 0;
    final yi = i < y.length ? y[i] : 0;
    if (xi != yi) return xi > yi;
  }
  return false;
}

/// Bu platform için indirilecek dosyanın adı.
String? assetNameFor(String platform) => switch (platform) {
      'android' => 'karargah-android.apk',
      'windows' => 'karargah-windows.zip',
      'macos' => 'karargah-macos.zip',
      _ => null,
    };

/// Windows'ta önce kurulum dosyası aranır (1.0.0'dan beri); yoksa zip.
const windowsSetupAsset = 'karargah-windows-setup.exe';

String currentPlatform() {
  if (Platform.isAndroid) return 'android';
  if (Platform.isWindows) return 'windows';
  if (Platform.isMacOS) return 'macos';
  return 'other';
}

class UpdateInfo {
  const UpdateInfo({required this.version, required this.url, required this.size, this.name = ''});

  /// İndirilecek dosyanın adı.
  final String name;
  final String version;
  final String url;
  final int size;
}

enum UpdatePhase { idle, checking, upToDate, available, downloading, ready, failed }

/// Yeni sürümü denetler, indirir ve kurar.
/// - Android: APK indirilir, Android'in kurulum ekranı açılır (bir dokunuş).
/// Yeni sürüm bulununca önce sorar; "İndir" denmeden hiçbir şey indirilmez.
/// - Windows / macOS: indirme bitince "Yeniden başlat" deyince
///   uygulama kapanır, yeni sürüm yerine kopyalanır ve yeniden açılır.
class UpdateController extends ChangeNotifier {
  UpdateController({
    http.Client? client,
    String? version,
    String? platform,
    Directory? workDir,
    this.beforeRestart,
  })  : _client = client ?? http.Client(),
        currentVersion = version ?? appVersion,
        platform = platform ?? currentPlatform(),
        _workDir = workDir;

  final http.Client _client;
  final String currentVersion;
  final String platform;
  final Directory? _workDir;

  /// Yeniden başlatmadan önce çağrılır (notları diske yazmak için).
  final Future<void> Function()? beforeRestart;

  UpdatePhase phase = UpdatePhase.idle;
  UpdateInfo? info;
  double progress = 0;
  File? _file;
  Timer? _timer;

  bool get isSupported => currentVersion.isNotEmpty && assetNameFor(platform) != null;
  bool get isDesktop => platform == 'windows' || platform == 'macos';

  String? _dismissed;

  /// Üstteki şerit görünsün mü? (Bilgisayarda indirme bitince, telefonda hemen.)
  bool get bannerVisible {
    if (installFailed) return true;
    final i = info;
    if (i == null || _dismissed == '${i.version}/${phase.name}') return false;
    return switch (phase) {
      UpdatePhase.available || UpdatePhase.downloading || UpdatePhase.ready => true,
      _ => false,
    };
  }

  /// "Sonra" → bu sürüm için şeridi gizle (Ayarlar'da durmaya devam eder).
  void dismissBanner() {
    if (installFailed) {
      installFailed = false;
      notifyListeners();
      return;
    }
    final i = info;
    if (i == null) return;
    _dismissed = '${i.version}/${phase.name}';
    notifyListeners();
  }

  /// Açılışta ve sonra 6 saatte bir denetle.
  void start() {
    if (!isSupported) return;
    if (isDesktop) {
      _previousAttemptFailed().then((failed) {
        if (failed) {
          installFailed = true;
          notifyListeners();
        }
      });
    }
    Timer(const Duration(seconds: 5), check);
    _timer = Timer.periodic(const Duration(hours: 6), (_) => check());
  }

  void _set(UpdatePhase p) {
    phase = p;
    notifyListeners();
  }

  Future<void> check() async {
    if (!isSupported) return;
    if (phase == UpdatePhase.checking ||
        phase == UpdatePhase.downloading ||
        phase == UpdatePhase.ready) {
      return;
    }
    _set(UpdatePhase.checking);
    try {
      final res = await _client.get(
        Uri.parse('https://api.github.com/repos/$releasesRepo/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        _set(res.statusCode == 404 ? UpdatePhase.upToDate : UpdatePhase.failed);
        return;
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = (json['tag_name'] as String?) ?? '';
      final wanted = assetNameFor(platform);
      Map<String, dynamic>? asset;
      for (final a in (json['assets'] as List? ?? const [])) {
        if (a is Map<String, dynamic> && a['name'] == wanted) asset ??= a;
        if (platform == 'windows' && a is Map<String, dynamic> && a['name'] == windowsSetupAsset) asset = a;
      }
      if (!isNewer(tag, currentVersion) || asset == null) {
        _set(UpdatePhase.upToDate);
        return;
      }
      info = UpdateInfo(
        version: tag.replaceFirst(RegExp('^[vV]'), ''),
        url: asset['browser_download_url'] as String,
        size: (asset['size'] as num?)?.toInt() ?? 0,
        name: asset['name'] as String? ?? '',
      );
      // Kendiliğinden indirmez; kullanıcı "İndir" deyince iner.
      _set(UpdatePhase.available);
    } catch (_) {
      _set(UpdatePhase.failed);
    }
  }

  Future<Directory> _dir() async {
    final base = _workDir ?? Directory('${Directory.systemTemp.path}/karargah-guncelleme');
    if (!await base.exists()) await base.create(recursive: true);
    return base;
  }

  Future<void> download() async {
    final i = info;
    if (i == null || phase == UpdatePhase.downloading) return;
    progress = 0;
    _set(UpdatePhase.downloading);
    try {
      final dir = await _dir();
      final file = File('${dir.path}/${i.name.isNotEmpty ? i.name : assetNameFor(platform)}');
      final res = await _client.send(http.Request('GET', Uri.parse(i.url)));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final total = res.contentLength ?? i.size;
      final sink = file.openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          progress = got / total;
          notifyListeners();
        }
      }
      await sink.close();
      _file = file;
      _set(UpdatePhase.ready);
      if (platform == 'android') await install();
    } catch (_) {
      _set(UpdatePhase.failed);
    }
  }

  /// İndirilen sürümü kurar.
  Future<void> install() async {
    final file = _file;
    if (file == null) return;
    switch (platform) {
      case 'android':
        await OpenFilex.open(file.path, type: 'application/vnd.android.package-archive');
      case 'windows':
        await beforeRestart?.call();
        await _installWindows(file);
      case 'macos':
        await beforeRestart?.call();
        await _installMac(file);
    }
  }

  Future<void> _installWindows(File zip) async {
    if (zip.path.toLowerCase().endsWith('.exe')) return _runWindowsSetup(zip);
    final installDir = File(Platform.resolvedExecutable).parent.path;
    final exe = Platform.resolvedExecutable;
    await _markAttempt();
    final script = File('${zip.parent.path}\\guncelle.ps1');
    await script.writeAsString('''
\$ErrorActionPreference = 'SilentlyContinue'
Wait-Process -Id $pid -Timeout 30
Start-Sleep -Milliseconds 500
Expand-Archive -LiteralPath '${zip.path}' -DestinationPath '$installDir' -Force
Start-Process -FilePath '$exe'
''');
    await Process.start(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', script.path],
      mode: ProcessStartMode.detached,
    );
    exit(0);
  }

  /// Kurulum dosyasını sessizce çalıştırır; kurulum bitince uygulamayı kendisi açar.
  Future<void> _runWindowsSetup(File setup) async {
    await _markAttempt();
    final script = File('${setup.parent.path}\\guncelle.ps1');
    await script.writeAsString('''
\$ErrorActionPreference = 'SilentlyContinue'
Wait-Process -Id $pid -Timeout 30
Start-Sleep -Milliseconds 500
Start-Process -FilePath '${setup.path}' -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/CLOSEAPPLICATIONS'
''');
    await Process.start(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', script.path],
      mode: ProcessStartMode.detached,
    );
    exit(0);
  }

  Future<void> _installMac(File zip) async {
    // .../karargah.app/Contents/MacOS/karargah → .app klasörü
    final running = File(Platform.resolvedExecutable).parent.parent.parent.path;
    // İnternetten indirilip yerinden açılan uygulamayı macOS gizli, salt okunur bir
    // kopyadan çalıştırır ("AppTranslocation"). O kopya değiştirilemez; bu durumda
    // yeni sürüm Uygulamalar klasörüne kurulur.
    final translocated = running.contains('/AppTranslocation/');
    final home = Platform.environment['HOME'] ?? '';
    final dir = zip.parent.path;
    final work = '$dir/yeni';
    final script = File('$dir/guncelle.sh');
    await _markAttempt();
    await script.writeAsString('''
#!/bin/bash
exec > "$dir/guncelle.log" 2>&1
set -x
while kill -0 $pid 2>/dev/null; do sleep 0.3; done
OLD="$running"
# Uygulama artık büyük harfle "Karargâh.app" adını taşıyor; eski "karargah.app" yerine geçer.
TARGET="\$(dirname "\$OLD")/Karargâh.app"
if [ "${translocated ? 1 : 0}" = "1" ] || [ ! -w "\$(dirname "\$OLD")" ]; then
  OLD=""
  if [ -w /Applications ]; then TARGET="/Applications/Karargâh.app"; else mkdir -p "$home/Applications"; TARGET="$home/Applications/Karargâh.app"; fi
  [ -e "\$(dirname "\$TARGET")/karargah.app" ] && OLD="\$(dirname "\$TARGET")/karargah.app"
fi
# Silinecek eski kopya yalnız küçük harfli "karargah.app" olabilir (yeni kurulumu silme).
[ "\$(basename "\$OLD")" = "karargah.app" ] || OLD=""
rm -rf "$work"
mkdir -p "$work"
ditto -x -k "${zip.path}" "$work"
NEW=\$(find "$work" -maxdepth 1 -name '*.app' | head -n 1)
if [ -n "\$NEW" ]; then
  rm -rf "\$TARGET.eski"
  [ -e "\$TARGET" ] && mv "\$TARGET" "\$TARGET.eski"
  if ditto "\$NEW" "\$TARGET"; then
    rm -rf "\$TARGET.eski"
  else
    rm -rf "\$TARGET"; mv "\$TARGET.eski" "\$TARGET"
  fi
  xattr -dr com.apple.quarantine "\$TARGET"
  # Yeni kurulum yerindeyse eski küçük harfli kopyayı kaldır.
  if [ -d "\$TARGET" ] && [ -n "\$OLD" ] && [ "\$OLD" != "\$TARGET" ]; then rm -rf "\$OLD"; fi
fi
open "\$TARGET"
''');
    await Process.run('chmod', ['+x', script.path]);
    await Process.start('/bin/bash', [script.path], mode: ProcessStartMode.detached);
    exit(0);
  }

  /// Kurulum denemesini not eder; yeniden açılışta hâlâ eski sürümdeysek
  /// kurulumun olmadığını anlarız.
  Future<void> _markAttempt() async {
    final i = info;
    if (i == null) return;
    try {
      await File('${(await _dir()).path}/denenen-surum').writeAsString(i.version);
    } catch (_) {}
  }

  /// Önceki kurulum denemesi başarısız olduysa true (bir kez söyler).
  Future<bool> _previousAttemptFailed() async {
    try {
      final f = File('${(await _dir()).path}/denenen-surum');
      if (!await f.exists()) return false;
      final tried = (await f.readAsString()).trim();
      await f.delete();
      return isNewer(tried, currentVersion);
    } catch (_) {
      return false;
    }
  }

  /// Son kurulum denemesi olmadıysa gösterilir.
  bool installFailed = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class UpdateScope extends InheritedNotifier<UpdateController> {
  const UpdateScope({super.key, required UpdateController controller, required super.child})
      : super(notifier: controller);

  static UpdateController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<UpdateScope>()?.notifier;
}
