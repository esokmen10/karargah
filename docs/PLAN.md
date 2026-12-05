# Karargâh – Proje Planı

> Ana kopya: Claude dokümanı "Karargâh – Proje Planı". Bu dosya, geliştirme sırasında referans içindir.
> Son güncelleme: 2026-12-02

## Özet

Windows, macOS ve Android'de çalışan, kişisel kullanım için sıfırdan tasarlanan not uygulaması. Notlar, görevler, PDF'ler, fotoğraflar ve ses kayıtları projelere göre düzenlenir ve kullanıcının kendi Google Drive'ında saklanır. İnternetsiz çalışır, bağlantı gelince eşitler.

## Temel kararlar

| Konu | Karar |
| --- | --- |
| Ad | Karargâh (depo: `karargah`) |
| Platformlar | Windows, macOS, Android — iPhone yok |
| Teknoloji | Flutter, tek kod tabanı |
| Depo | GitHub `esokmen10/karargah`, herkese açık |
| Derleme | GitHub Actions; çıktılar Releases'ta |
| Depolama | Kullanıcının Google Drive'ı (`drive.file` izni), sunucu yok |
| Dil | Türkçe (varsayılan) + İngilizce |
| Maliyet | 0 TL |

## Düzen

`Proje › Kitaplık (isteğe bağlı) › Klasör › Alt klasör (sınırsız) › Not`

- Kitaplık isteğe bağlıdır; klasör doğrudan projenin altına açılabilir.
- Not herhangi bir seviyeye eklenebilir.
- Etiket özelliği **yok**.

## Tasarım

- Taslaklar: Claude Design tuvali "Not Uygulaması – İlk Taslak".
- Bilgisayar: sol menü (Sabitlenenler + Projeler ağacı) · not listesi · not.
- Android: alt menü (Notlar, Görevler, Projeler) · not listesi · not · klasör gezintisi.

| Tema | Zemin | Yazı | Ana renk |
| --- | --- | --- | --- |
| Gündüz (**kesin, değişmez**) | `#F6F5F1` | `#1D1D1B` | `#0F6B5C` |
| Gece | `#1F221F` | `#ECEBE6` | `#3FB8A1` |

Ayarlarda: Gündüz / Gece / Sisteme uy. Yeni temalar `KarargahColors` örneği olarak eklenir.

## Fazlar ve özellikler

| Faz | İçerik | Çıktı |
| --- | --- | --- |
| 0 Hazırlık | Depo, plan, iskelet, otomatik derleme | Derlenebilen boş uygulama |
| 1 Temel | Proje/kitaplık/klasör, not yazma, görev listeleri, arama (ı/İ doğru), gündüz/gece, sabitleme, çöp kutusu (30 gün), TR/EN | İlk kurulabilir sürüm, notlar cihazda |
| 2 Senkronizasyon | Google girişi, Drive eşitleme, çevrimdışı, sürüm geçmişi | Cihazlar arası aynı notlar |
| 3 Ekler | Fotoğraf, PDF, ses; belge tarayıcı; paylaş menüsü + Gelen Kutusu; hızlı not widget'ı | Evernote seviyesi |
| 4 Akademik | PDF okuyucu + alıntı (sayfa no), kaynak kartı (APA) + kaynakça, şablonlar (haftalık plan), tekrarlayan görevler (kullanıcı kurar), PDF dışa aktarma | Okuma ve çalışma aracı |
| 5 Ekstralar | Tarih/hatırlatıcı + Bugün/Bu hafta, pano, odak modu, kilitli klasör, OCR, sesi yazıya çevirme, notlar arası bağlantı | İsteğe göre |

## Depolama

- Drive'da "Karargâh" klasörü; notlar Markdown.
- Not metinleri her cihazda; ekler gerektiğinde iner, "çevrimdışı tut" seçeneği.
- Ayarlarda telefon hafıza sınırı; fotoğraflar yüklenirken küçültülür.
- Tahmin: yoğun kullanımda yılda ~5 GB.

## Gizlilik (kesin kurallar)

- Depoya kişisel veri, şifre, anahtar girmez; `.gitignore` + gitleaks.
- Commit e-postası: GitHub noreply.
- Google bağlantı kimliği GitHub Secrets'ta, sadece derlemede.
- Google Cloud projesi kişisel hesapla açılır (Faz 2).
- Android imza anahtarı Secrets'ta tutulacak (Faz 1 sürümünden önce) — her sürüm aynı imzayla güncellenebilsin.

## Açık konular

- [ ] Logo: Faz 1 sürümünden önce seçenekler hazırlanacak.
- [ ] Android imza anahtarı: Faz 1 sürümünden önce Secrets'a eklenecek.

## Bekleyen düzeltmeler (sıradaki pakette)
- **Orta bölmedeki alt klasörler (bilgisayar):** Şu an yazı kadar küçük kutucuklar; bölmenin tüm genişliğini kaplayan satırlar olsun (not kartlarıyla aynı genişlikte). Notlardan ayırt edilsin diye arka plan rengi bir tık farklı olsun.
- **Windows'ta tek dosyalık kurulum (setup.exe):** Zip yerine kurulum sihirbazı (Inno Setup, ücretsiz). Yönetici izni istemeden kullanıcı klasörüne kurulsun; Başlat menüsü ve masaüstü kısayolu; Program Ekle/Kaldır'dan kaldırılabilsin. Otomatik güncelleme de kurulum dosyasını sessizce çalıştıracak şekilde uyarlanacak. (İmzasız olduğu için SmartScreen uyarısı yine çıkar.) Mac için de aynısı: .dmg ("Karargâh'ı Uygulamalar klasörüne sürükle" penceresi).
  - Kurulum sihirbazının karşılama sayfasında (sadece Windows) kısa tanıtım ve kullanma kılavuzu. Mac'te "Beni oku" dosyası OLMAYACAK.
- **Ayarlar › Hakkında (Windows, macOS, Android):** Aşağıdaki tanıtım ve kullanma kılavuzu metni uygulamanın içinde, her cihazda.

### Kurulum sihirbazı ve Hakkında metni
**Karargâh'a hoş geldiniz**

Karargâh, piyasadaki not alma uygulamalarının yüksek abonelik ücretlerine bir itiraz olarak, Efe Sökmen tarafından yapay zekâ Claude ile birlikte geliştirildi. Ücretsizdir; reklam, abonelik ve gizli ücret yoktur. Notlarınız başka bir sunucuya değil, kendi Google Drive'ınıza kaydedilir.

**Kısa kullanma kılavuzu**
- **Eşitleme:** Ayarlar › Google Drive'dan hesabınızı bağlayın. Notlarınız Windows, macOS ve Android cihazlarınızda kendiliğinden eşitlenir; internet yokken de çalışır, bağlantı gelince eşitler.
- **Düzen:** Kitaplık › Klasör › Not. Hızlı not için Ctrl+N ya da "Hızlı Notlar" kitaplığı.
- **Biçim:** Not ekranındaki araç çubuğu; Ctrl+B kalın, Ctrl+I italik. "1." ya da "-" ile başlayan satırlarda Enter liste devam ettirir.
- **Ekler:** 📎 ile fotoğraf, PDF, ses; dosyaları nota sürükleyip bırakabilirsiniz.
- **Görevler:** Notun altındaki görevlere son tarih verin; Görevler ekranında Bugün / Bu hafta / Gecikenler.
- **Gizlilik:** Kitaplığa ya da klasöre sağ tıklayıp Kilitle.
- **Yedek:** Drive'daki "Karargâh/Okunabilir notlar" klasöründe notlarınızın düz metin kopyası durur.
- **Güncellemeler:** Yeni sürüm çıkınca uygulama sorar; "İndir" ve "Yeniden başlat" yeterli.

## Öneriler

### Kabul edilenler (sıradaki paketlere)
- **Masaüstünde kısayolla hızlı not:** Hangi uygulamada olursan ol, kısayolla küçük hızlı not penceresi. (Ay başı paketi)
- **Fotoğraf ve taramalarda arama (OCR):** Fotoğraf ve taranmış PDF'lerdeki yazı cihazda okunur, aramada çıkar.
- **Google Takvim:** Not/görevlere tarih-saat → ayrı "Karargâh" takviminde etkinlik (hatırlatmayı Google gönderir); takvimdeki etkinlikten toplantı/ders notu açma. Takvim izni için "doğrulanmamış uygulama" uyarısı çıkabilir.
- **Not içinde arama:** Uzun notta kelime bulma ve vurgulama.
- **Word ve Markdown olarak dışa aktarma** (PDF'in yanına).
- **Silinen eklerin Drive kopyasını temizleme.**

### Yapıldı (0.7.0)
- Şablonlar, PDF olarak dışa aktarma, kilitli klasör, elle sıralama, arşiv, not birleştirme, iki notu yan yana açma, görevlere son tarih ve gruplu görev listesi.

### Bekleyenler
- **Odak modu:** Menüleri gizleyip sadece yazıyı gösteren ekran.
- **Notlarına soru sor (yapay zekâ):** Maliyet ve gizlilik kararı gerekiyor.
- **Nottan sunum.**

### İstenmeyenler
- Okuma ve tez masası (PDF alıntı + APA) — gereksiz.
- Bağlantılı notlar / bilgi haritası — gereksiz.
- Sesle yazma — klavyede zaten var.
- Fotoğrafı yazının arasına koyma — olmasın.
- Yazı rengi/vurgulayıcı, fotoğraf düzenleme, tek tuşla tam yedek, uygulama kilidi — gereksiz.
- Ortak kitaplık / başka kullanıcıyla not paylaşma — Drive izinleri yüzünden dolambaçlı, gerek yok.
- Not paylaşma (düz yazı paylaşma, canlı okuma bağlantısı) — şimdilik gereksiz. PDF yeterli.
- Ayarlar ek seçenekleri (açılış ekranı, çöp süresi, mobil veri tasarrufu, kilit süresi vb.) — şimdilik önemli değil.
- Hızlı geçiş (Ctrl+K), "/" menüsü, otomatik içindekiler, notta hesap, günlük not, galeri görünümü, tablolar, web bağlantı kartı, Evernote/Keep'ten içe aktarma, ana ekranda not listesi — gereksiz.
