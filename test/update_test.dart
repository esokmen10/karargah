import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:karargah/update/updater.dart';

void main() {
  test('sürüm karşılaştırma', () {
    expect(isNewer('v0.3.1', '0.3.0'), isTrue);
    expect(isNewer('v0.3.0', '0.3.0'), isFalse);
    expect(isNewer('v0.2.9', '0.3.0'), isFalse);
    expect(isNewer('v1.0', '0.9.9'), isTrue);
    expect(isNewer('v0.10.0', '0.9.0'), isTrue);
    expect(isNewer('bozuk', '0.1.0'), isFalse);
  });

  test('platforma göre dosya', () {
    expect(assetNameFor('android'), 'karargah-android.apk');
    expect(assetNameFor('windows'), 'karargah-windows.zip');
    expect(assetNameFor('macos'), 'karargah-macos.zip');
    expect(assetNameFor('linux'), isNull);
  });

  http.Client fake(String tag, {List<int> body = const [1, 2, 3, 4]}) => MockClient((req) async {
        if (req.url.host == 'api.github.com') {
          return http.Response(
            jsonEncode({
              'tag_name': tag,
              'assets': [
                {
                  'name': 'karargah-android.apk',
                  'browser_download_url': 'https://example.com/a.apk',
                  'size': body.length,
                },
                {
                  'name': 'karargah-windows.zip',
                  'browser_download_url': 'https://example.com/w.zip',
                  'size': body.length,
                },
              ],
            }),
            200,
          );
        }
        return http.Response.bytes(body, 200);
      });

  test('Windows\'ta kurulum dosyası varsa onu seçer', () async {
    final c = MockClient((req) async => http.Response(
          jsonEncode({
            'tag_name': 'v1.0.0',
            'assets': [
              {'name': 'karargah-windows.zip', 'browser_download_url': 'https://example.com/w.zip', 'size': 1},
              {'name': 'karargah-windows-setup.exe', 'browser_download_url': 'https://example.com/s.exe', 'size': 2},
            ],
          }),
          200,
        ));
    final u = UpdateController(client: c, version: '0.7.0', platform: 'windows');
    await u.check();
    expect(u.info!.name, 'karargah-windows-setup.exe');
    expect(u.info!.url, 'https://example.com/s.exe');
  });

  test('yeni sürüm yoksa güncel der', () async {
    final u = UpdateController(client: fake('v0.3.0'), version: '0.3.0', platform: 'android');
    await u.check();
    expect(u.phase, UpdatePhase.upToDate);
    expect(u.bannerVisible, isFalse);
  });

  test('geliştirme derlemesinde denetlemez', () async {
    final u = UpdateController(client: fake('v9.0.0'), version: '', platform: 'android');
    expect(u.isSupported, isFalse);
    await u.check();
    expect(u.phase, UpdatePhase.idle);
  });

  test('telefonda yeni sürüm şeridi çıkar, "Sonra" gizler', () async {
    final u = UpdateController(client: fake('v0.4.0'), version: '0.3.0', platform: 'android');
    await u.check();
    expect(u.phase, UpdatePhase.available);
    expect(u.info!.version, '0.4.0');
    expect(u.bannerVisible, isTrue);
    u.dismissBanner();
    expect(u.bannerVisible, isFalse);
  });

  test('bilgisayarda sormadan indirmez; İndir deyince iner', () async {
    final dir = await Directory.systemTemp.createTemp('guncelleme');
    final u = UpdateController(
      client: fake('v0.4.0', body: List.filled(1000, 7)),
      version: '0.3.0',
      platform: 'windows',
      workDir: dir,
    );
    await u.check();
    expect(u.phase, UpdatePhase.available);
    expect(u.bannerVisible, isTrue);
    expect(File('${dir.path}/karargah-windows.zip').existsSync(), isFalse);
    await u.download();
    expect(u.phase, UpdatePhase.ready);
    expect(u.bannerVisible, isTrue);
    expect(File('${dir.path}/karargah-windows.zip').lengthSync(), 1000);
    await dir.delete(recursive: true);
  });

  test('macOS dosyası yoksa güncel sayılır', () async {
    final u = UpdateController(client: fake('v0.4.0'), version: '0.3.0', platform: 'macos');
    await u.check();
    expect(u.phase, UpdatePhase.upToDate);
  });
}
