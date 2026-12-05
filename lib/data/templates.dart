/// Hazır not şablonları. Metinde {tarih} ve {gun} yazan yerler, not
/// oluşturulduğu günün tarihi ve gün adıyla değiştirilir.
class NoteTemplate {
  const NoteTemplate({
    required this.id,
    required this.name,
    required this.title,
    required this.body,
    this.tasks = const [],
  });

  final String id;
  final String name;
  final String title;
  final String body;
  final List<String> tasks;
}

const builtInTemplates = <NoteTemplate>[
  NoteTemplate(
    id: 'ders-plani',
    name: 'Haftalık ders planı',
    title: 'Ders planı · {tarih}',
    body: '# Haftalık ders planı\n'
        '**Ders:** \n**Hafta:** \n**Tarih:** {tarih}\n\n'
        '## Konu\n- \n\n'
        '## Kazanımlar\n1. \n\n'
        '## Akış\n- Giriş (10 dk): \n- Ana bölüm (30 dk): \n- Tekrar ve soru-cevap (10 dk): \n\n'
        '## Kaynaklar\n- \n\n'
        '## Ödev / hazırlık\n- [ ] ',
  ),
  NoteTemplate(
    id: 'toplanti',
    name: 'Toplantı notu',
    title: 'Toplantı · {tarih}',
    body: '# Toplantı notu\n'
        '**Tarih:** {tarih} ({gun})\n**Katılanlar:** \n\n'
        '## Gündem\n1. \n\n'
        '## Konuşulanlar\n- \n\n'
        '## Kararlar\n- \n\n'
        '## Yapılacaklar\n- [ ] ',
  ),
  NoteTemplate(
    id: 'gunluk',
    name: 'Günlük',
    title: '{tarih} {gun}',
    body: '## Bugün yapılacaklar\n- [ ] \n\n'
        '## Notlar\n\n'
        '## Günün özeti\n',
  ),
  NoteTemplate(
    id: 'haftalik-plan',
    name: 'Haftalık plan',
    title: 'Hafta · {tarih}',
    body: '# Haftalık plan\n\n'
        '## Pazartesi\n- [ ] \n\n## Salı\n- [ ] \n\n## Çarşamba\n- [ ] \n\n'
        '## Perşembe\n- [ ] \n\n## Cuma\n- [ ] \n\n## Hafta sonu\n- [ ] \n\n'
        '## Haftanın hedefi\n> ',
  ),
  NoteTemplate(
    id: 'proje',
    name: 'Proje planı',
    title: 'Proje: ',
    body: '# Proje planı\n\n'
        '## Amaç\n\n'
        '## Kapsam\n- \n\n'
        '## Aşamalar\n1. \n\n'
        '## Takvim\n- Başlangıç: \n- Bitiş: \n\n'
        '## Riskler\n- \n\n'
        '## Sonraki adımlar\n- [ ] ',
  ),
  NoteTemplate(
    id: 'okuma',
    name: 'Okuma notu',
    title: 'Okuma: ',
    body: '# Okuma notu\n'
        '**Eser:** \n**Yazar:** \n**Okuma tarihi:** {tarih}\n\n'
        '## Ana fikir\n\n'
        '## Önemli alıntılar\n> \n\n'
        '## Benim yorumum\n',
  ),
  NoteTemplate(
    id: 'sinav',
    name: 'Sınav hazırlığı',
    title: 'Sınav hazırlığı: ',
    body: '# Sınav hazırlığı\n'
        '**Ders:** \n**Sınav tarihi:** \n\n'
        '## Konular\n- [ ] \n\n'
        '## Zor bulduklarım\n- \n\n'
        '## Tekrar planı\n1. ',
  ),
  NoteTemplate(
    id: 'fikir',
    name: 'Fikir / beyin fırtınası',
    title: 'Fikir: ',
    body: '# Fikir\n\n'
        '## Ne?\n\n'
        '## Neden?\n\n'
        '## Nasıl?\n- \n\n'
        '## Artılar\n- \n\n## Eksiler\n- ',
  ),
  NoteTemplate(
    id: 'alisveris',
    name: 'Alışveriş listesi',
    title: 'Alışveriş · {tarih}',
    body: '- [ ] \n- [ ] \n- [ ] ',
  ),
  NoteTemplate(
    id: 'gorusme',
    name: 'Görüşme / telefon notu',
    title: 'Görüşme · {tarih}',
    body: '**Kiminle:** \n**Tarih:** {tarih} ({gun})\n**Konu:** \n\n'
        '## Konuşulanlar\n- \n\n'
        '## Takip\n- [ ] ',
  ),
];

const _days = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

/// {tarih} → 04.12.2026, {gun} → Cuma
String fillTemplate(String text, DateTime now) {
  String two(int v) => v.toString().padLeft(2, '0');
  return text
      .replaceAll('{tarih}', '${two(now.day)}.${two(now.month)}.${now.year}')
      .replaceAll('{gun}', _days[now.weekday - 1]);
}
