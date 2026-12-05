import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart' as gauth;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// Derleme sırasında GitHub Secrets'tan gelir (`--dart-define`); depoda durmaz.
const _desktopClientId = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID');
const _desktopClientSecret = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_SECRET');
const _webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

/// Sadece uygulamanın kendi oluşturduğu Drive dosyaları.
const driveScopes = [drive.DriveApi.driveFileScope];

/// Google hesabıyla giriş ve Drive için yetkili HTTP istemcisi.
abstract class GoogleAuth {
  /// Bu sürüm Google kimlikleriyle derlendiyse `true`.
  bool get isConfigured;

  /// Giriş yapılan hesabın e-postası (biliniyorsa).
  String? get email;

  /// Önceki oturumu sessizce geri yükler; yoksa `null`.
  Future<http.Client?> restore();

  /// Kullanıcıdan izin isteyerek giriş yapar.
  Future<http.Client> signIn();

  Future<void> signOut();

  /// Platforma uygun girişi seçer: Android'de Google hesabı penceresi,
  /// Windows ve Mac'te tarayıcıda Google sayfası.
  static GoogleAuth forPlatform(Directory dataDir) {
    if (Platform.isAndroid) return AndroidGoogleAuth();
    return DesktopGoogleAuth(File('${dataDir.path}/google_oturum.json'));
  }
}

/// İstekleri her seferinde güncel erişim anahtarıyla gönderen istemci.
class _BearerClient extends http.BaseClient {
  _BearerClient(this._token);

  final Future<String> Function() _token;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    request.headers['Authorization'] = 'Bearer ${await _token()}';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Android: telefondaki Google hesabıyla giriş (Credential Manager).
class AndroidGoogleAuth implements GoogleAuth {
  final GoogleSignIn _signIn = GoogleSignIn.instance;
  bool _initialized = false;
  GoogleSignInAccount? _account;
  String? _token;
  DateTime _tokenExpiry = DateTime(2000);

  @override
  bool get isConfigured => _webClientId.isNotEmpty;

  @override
  String? get email => _account?.email;

  Future<void> _init() async {
    if (_initialized) return;
    await _signIn.initialize(serverClientId: _webClientId);
    _initialized = true;
  }

  Future<String> _freshToken() async {
    if (_token != null && DateTime.now().isBefore(_tokenExpiry)) return _token!;
    final account = _account;
    if (account == null) throw StateError('Google hesabı bağlı değil');
    final authz = await account.authorizationClient.authorizationForScopes(driveScopes);
    if (authz == null) throw StateError('Drive izni yenilenemedi; yeniden bağlanın');
    _token = authz.accessToken;
    _tokenExpiry = DateTime.now().add(const Duration(minutes: 50));
    return _token!;
  }

  @override
  Future<http.Client?> restore() async {
    if (!isConfigured) return null;
    await _init();
    final pending = _signIn.attemptLightweightAuthentication();
    final account = pending == null ? null : await pending;
    if (account == null) return null;
    final authz = await account.authorizationClient.authorizationForScopes(driveScopes);
    if (authz == null) return null;
    _account = account;
    _token = authz.accessToken;
    _tokenExpiry = DateTime.now().add(const Duration(minutes: 50));
    return _BearerClient(_freshToken);
  }

  @override
  Future<http.Client> signIn() async {
    if (!isConfigured) throw StateError('Bu sürümde Google bağlantısı yok');
    await _init();
    final account = await _signIn.authenticate(scopeHint: driveScopes);
    final authz = await account.authorizationClient.authorizeScopes(driveScopes);
    _account = account;
    _token = authz.accessToken;
    _tokenExpiry = DateTime.now().add(const Duration(minutes: 50));
    return _BearerClient(_freshToken);
  }

  @override
  Future<void> signOut() async {
    _account = null;
    _token = null;
    if (_initialized) await _signIn.signOut();
  }
}

/// Windows ve Mac: tarayıcıda Google sayfası açılır, izin verilince uygulama
/// yerel bir adresten yanıtı alır. Oturum cihazda saklanır, her açılışta sorulmaz.
class DesktopGoogleAuth implements GoogleAuth {
  DesktopGoogleAuth(this._sessionFile);

  final File _sessionFile;
  String? _email;

  gauth.ClientId get _clientId => gauth.ClientId(_desktopClientId, _desktopClientSecret);

  @override
  bool get isConfigured => _desktopClientId.isNotEmpty && _desktopClientSecret.isNotEmpty;

  @override
  String? get email => _email;

  Future<void> _save(gauth.AccessCredentials c) async {
    await _sessionFile.parent.create(recursive: true);
    await _sessionFile.writeAsString(jsonEncode({'credentials': c.toJson(), 'email': _email}));
  }

  http.Client _wrap(gauth.AutoRefreshingAuthClient client) {
    client.credentialUpdates.listen(_save);
    return client;
  }

  @override
  Future<http.Client?> restore() async {
    if (!isConfigured || !await _sessionFile.exists()) return null;
    try {
      final j = jsonDecode(await _sessionFile.readAsString()) as Map<String, dynamic>;
      final creds = gauth.AccessCredentials.fromJson(
        (j['credentials'] as Map).cast<String, dynamic>(),
      );
      if (creds.refreshToken == null) return null;
      _email = j['email'] as String?;
      return _wrap(gauth.autoRefreshingClient(_clientId, creds, http.Client()));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<http.Client> signIn() async {
    if (!isConfigured) throw StateError('Bu sürümde Google bağlantısı yok');
    final client = await gauth.clientViaUserConsent(
      _clientId,
      [...driveScopes, 'https://www.googleapis.com/auth/userinfo.email'],
      (url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    );
    _email = await _fetchEmail(client);
    await _save(client.credentials);
    return _wrap(client);
  }

  Future<String?> _fetchEmail(http.Client client) async {
    try {
      final r = await client.get(Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'));
      if (r.statusCode != 200) return null;
      return (jsonDecode(r.body) as Map)['email'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    _email = null;
    if (await _sessionFile.exists()) await _sessionFile.delete();
  }
}
