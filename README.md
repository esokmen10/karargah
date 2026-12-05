# Karargâh

Kişisel not uygulaması — Windows, macOS ve Android.
Notlar, görevler, PDF'ler, fotoğraflar ve ses kayıtları **Kitaplık › Klasör › Not** düzeninde tutulur ve kullanıcının kendi Google Drive'ında saklanır.

*Personal note-taking app for Windows, macOS and Android. Notes are organised as Library › Folder › Note and stored in the user's own Google Drive.*

## Durum

Sürüm 1.0. Ayrıntılar: [docs/PLAN.md](docs/PLAN.md)

## Kurulum (kullanıcı için)

Hazır dosyalar [karargah-surumler](https://github.com/esokmen10/karargah-surumler/releases/latest) sayfasında. Uygulama yeni sürümleri kendisi bulur.

| Platform | Dosya | Not |
| --- | --- | --- |
| Android | `karargah-android.apk` | "Bilinmeyen kaynaklardan yükleme" izni istenir |
| Windows | `karargah-windows-setup.exe` | Kurulumu çalıştır (yönetici izni gerekmez); SmartScreen uyarısında "Ek bilgi › Yine de çalıştır" |
| macOS | `karargah-macos.dmg` | Aç, Karargâh'ı Uygulamalar'a sürükle; uyarı çıkarsa Sistem Ayarları › Gizlilik ve Güvenlik › "Yine de Aç" |

## Geliştirme

- Flutter (stable). Platform klasörleri ilk yüklemede `Platform klasörleri` iş akışıyla otomatik oluşturulur.
- `flutter pub get` → `flutter analyze` → `flutter test`
- Dil dosyaları: `lib/l10n/app_tr.arb` (varsayılan), `lib/l10n/app_en.arb`
- Renk paleti: `lib/theme/karargah_colors.dart` (gündüz paleti sabittir)

### Otomatik iş akışları

| İş akışı | Ne zaman | Ne yapar |
| --- | --- | --- |
| Kontrol | Her yüklemede | Analiz, test, gizli bilgi taraması |
| Platform klasörleri | `pubspec.yaml` değişince | Eksik Android/Windows/macOS klasörlerini oluşturur |
| Derleme | `surum` dalına yükleme veya elle | APK, Windows kurulumu, macOS dmg; `surum` dalında sürümü yayınlar |

## Gizlilik kuralları

- Depoya hiçbir kişisel veri, şifre veya anahtar girmez (`.gitignore` + gitleaks taraması).
- Uygulama yalnızca kendi oluşturduğu Drive dosyalarına erişir; arada sunucu yoktur.
