/// Ayarlar › Hakkında ve Windows kurulum sihirbazındaki tanıtım metni.
/// (Kurulum sihirbazındaki kopyası: installer/bilgi.txt)
class AboutText {
  const AboutText(this.welcome, this.intro, this.guideTitle, this.guide);

  final String welcome;
  final String intro;
  final String guideTitle;

  /// (başlık, açıklama)
  final List<(String, String)> guide;

  static AboutText of(String lang) => lang == 'en' ? en : tr;

  static const tr = AboutText(
    "Karargâh'a hoş geldiniz",
    'Karargâh, piyasadaki not alma uygulamalarının yüksek abonelik ücretlerine bir itiraz olarak, '
        'Efe Sökmen tarafından yapay zekâ Claude ile birlikte geliştirildi. Ücretsizdir; reklam, abonelik '
        "ve gizli ücret yoktur. Notlarınız başka bir sunucuya değil, kendi Google Drive'ınıza kaydedilir.",
    'Kısa kullanma kılavuzu',
    [
      ('Eşitleme',
          "Ayarlar › Google Drive'dan hesabınızı bağlayın. Notlarınız Windows, macOS ve Android cihazlarınızda "
              'kendiliğinden eşitlenir; internet yokken de çalışır, bağlantı gelince eşitler.'),
      ('Düzen',
          'Kitaplık › Klasör › Not. Hızlı not için Ctrl+N ya da "Hızlı Notlar" kitaplığı. Bilgisayarda uygulama '
              'açıkken Ctrl+Alt+N (Mac\'te Cmd+Option+N) her yerden hızlı not penceresini açar. Geniş pencerede bir not açıkken '
              'başka bir nota Ctrl+tık (Mac\'te Cmd+tık) ya da sağ tık › "Yan yana aç" ile iki notu yan yana görürsünüz.'),
      ('Biçim',
          'Not ekranındaki araç çubuğu; Ctrl+B kalın, Ctrl+I italik, Ctrl+F not içinde arama. "1." ya da "-" ile '
              'başlayan satırlarda Enter liste devam ettirir.'),
      ('Ekler', '📎 ile fotoğraf, PDF, ses; dosyaları nota sürükleyip bırakabilirsiniz.'),
      ('Görevler', 'Notun altındaki görevlere son tarih verin; Görevler ekranında Bugün / Bu hafta / Gecikenler.'),
      ('Gizlilik', 'Kitaplığa ya da klasöre sağ tıklayıp Kilitle.'),
      ('Yedek', 'Drive\'daki "Karargâh/Okunabilir notlar" klasöründe notlarınızın düz metin kopyası durur.'),
      ('Güncellemeler', 'Yeni sürüm çıkınca uygulama sorar; "İndir" ve "Yeniden başlat" yeterli.'),
    ],
  );

  static const en = AboutText(
    'Welcome to Karargâh',
    'Karargâh was built by Efe Sökmen together with the AI Claude, as an objection to the high subscription '
        'prices of note-taking apps. It is free: no ads, no subscription, no hidden fees. Your notes are saved '
        'to your own Google Drive, not to someone else\'s server.',
    'Quick guide',
    [
      ('Sync',
          'Connect your account in Settings › Google Drive. Notes sync across your Windows, macOS and Android '
              'devices; it works offline and syncs when you are back online.'),
      ('Layout',
          'Library › Folder › Note. Ctrl+N or the "Quick Notes" library for a quick note. On a computer, while the '
              'app is running, Ctrl+Alt+N (Cmd+Option+N on Mac) opens a quick note from anywhere. In a wide window, with a note '
              'open, Ctrl+click (Cmd+click on Mac) another note or right-click › "Open side by side".'),
      ('Formatting',
          'Use the toolbar; Ctrl+B bold, Ctrl+I italic, Ctrl+F find in note. Enter continues lines that start '
              'with "1." or "-".'),
      ('Attachments', 'Use 📎 for photos, PDFs and audio, or drag files onto a note.'),
      ('Tasks', 'Give tasks a due date; the Tasks screen groups Today / This week / Overdue.'),
      ('Privacy', 'Right-click a library or folder and choose Lock.'),
      ('Backup', 'Drive\'s "Karargâh/Okunabilir notlar" folder keeps a plain-text copy of your notes.'),
      ('Updates', 'The app asks when a new version is out; "Download" and "Restart" is all it takes.'),
    ],
  );
}
