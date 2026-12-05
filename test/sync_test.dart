import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/data/models.dart';
import 'package:karargah/data/repository.dart';
import 'package:karargah/data/store.dart';
import 'package:karargah/sync/remote_store.dart';
import 'package:karargah/sync/sync_controller.dart';
import 'package:karargah/sync/sync_engine.dart';

/// Aynı sahte Drive'ı paylaşan bir "cihaz".
class Device {
  Device(this.remote);

  final MemoryRemoteStore remote;
  final repo = MemoryRepository();
  DateTime now = DateTime.utc(2026, 12, 1, 10);
  late final store = KarargahStore(repo, clock: () => now);

  Future<Device> init() async {
    await store.load();
    return this;
  }

  void tick([Duration d = const Duration(minutes: 1)]) => now = now.add(d);

  Future<SyncReport> sync() => SyncEngine(store: store, remote: remote, repo: repo).run();
}

void main() {
  late MemoryRemoteStore drive;
  late Device a; // ör. telefon
  late Device b; // ör. bilgisayar

  setUp(() async {
    drive = MemoryRemoteStore();
    a = await Device(drive).init();
    b = await Device(drive).init();
  });

  test('Ek dosyası diğer cihaza iner, tekrar yüklenmez', () async {
    final n = a.store.createNote(title: 'Fatura');
    final att = await a.store.addAttachmentBytes(n.id, 'Fatura.PDF', [1, 2, 3, 4, 5]);
    expect(att!.ext, 'pdf');
    expect(att.kind, AttachmentKind.pdf);

    final ra = await a.sync();
    expect(ra.attachmentsUp, 1);
    expect(drive.namesIn(attachmentsFolder), [att.fileName]);

    final rb = await b.sync();
    expect(rb.attachmentsDown, 1);
    final got = b.store.noteById(n.id)!.attachments.single;
    expect(got.name, 'Fatura.PDF');
    expect(await b.repo.readAttachment(got.fileName), [1, 2, 3, 4, 5]);

    expect((await a.sync()).attachmentsUp, 0);
    expect((await b.sync()).attachmentsDown, 0);
  });

  test('Hiçbir notun kullanmadığı ek Drive\'dan da silinir', () async {
    final n = a.store.createNote(title: 'Ekli');
    final att = await a.store.addAttachmentBytes(n.id, 'x.png', [1, 2]);
    final keep = a.store.createNote(title: 'Dur');
    await a.store.addAttachmentBytes(keep.id, 'y.png', [3]);
    await a.sync();
    expect(drive.namesIn(attachmentsFolder).length, 2);
    a.store.removeAttachment(n.id, att!.id);
    final r = await a.sync();
    expect(r.attachmentsDeleted, 1);
    expect(drive.namesIn(attachmentsFolder).length, 1);
    final u = await drive.usage();
    expect(u.attachmentFiles, 1);
    expect(u.noteFiles, greaterThan(0));
  });

  test('Notların okunabilir .md kopyası tutulur, başlık değişince adı güncellenir', () async {
    final p = a.store.createFolder(kind: NodeKind.project, name: 'Ders');
    final n = a.store.createNote(parentId: p.id, title: 'Plan');
    a.store.updateNoteText(n.id, body: '**Hafta 1**\n- [ ] okuma');
    await a.sync();
    expect(drive.namesIn(readableFolder), ['Plan [${n.id}].md']);
    final md = drive.subFiles.values.single;
    final text = String.fromCharCodes(md.bytes);
    expect(text, contains('# Plan'));
    expect(text, contains('Konum: Ders'));

    // Diğer cihaz aynı dosyayı yeniden yazmaz.
    await b.sync();
    final before = drive.subUploads;
    await b.sync();
    expect(drive.subUploads, before);

    a.tick();
    a.store.updateNoteText(n.id, title: 'Haftalık plan');
    await a.sync();
    expect(drive.namesIn(readableFolder), ['Haftalık plan [${n.id}].md']);

    a.store.trashNote(n.id);
    await a.sync();
    expect(drive.namesIn(readableFolder), isEmpty);
  });

  test('Bir cihazda oluşturulan proje ve not diğerine geçer', () async {
    final p = a.store.createFolder(kind: NodeKind.project, name: 'Kişisel');
    final n = a.store.createNote(parentId: p.id, title: 'Okuma notu');
    a.store.addTask(n.id, 'Özet çıkar');

    final ra = await a.sync();
    expect(ra.uploaded, 2);
    final rb = await b.sync();
    expect(rb.downloaded, 2);

    expect(b.store.projects.single.name, 'Kişisel');
    final got = b.store.notesIn(p.id).single;
    expect(got.title, 'Okuma notu');
    expect(got.tasks.single.text, 'Özet çıkar');
  });

  test('Değişiklik yoksa ikinci eşitleme hiçbir şey yüklemez/indirmez', () async {
    a.store.createNote(title: 'X');
    await a.sync();
    await b.sync();
    final again = await a.sync();
    final againB = await b.sync();
    expect(again.changedAnything, isFalse);
    expect(againB.changedAnything, isFalse);
  });

  test('Düzenleme diğer cihaza yansır', () async {
    final n = a.store.createNote(title: 'İlk');
    await a.sync();
    await b.sync();

    b.tick();
    b.store.updateNoteText(n.id, title: 'Güncellendi', body: 'Yeni metin');
    await b.sync();
    final r = await a.sync();
    expect(r.downloaded, 1);
    expect(a.store.noteById(n.id)!.title, 'Güncellendi');
    expect(a.store.noteById(n.id)!.body, 'Yeni metin');
  });

  test('Aynı not iki cihazda değişirse yeni olan kazanır, diğeri kopya olarak kalır', () async {
    final n = a.store.createNote(title: 'Plan');
    await a.sync();
    await b.sync();

    a.tick();
    a.store.updateNoteText(n.id, body: 'Telefonda yazıldı');
    b.tick(const Duration(minutes: 5));
    b.store.updateNoteText(n.id, body: 'Bilgisayarda yazıldı');

    await a.sync(); // telefon önce yükler
    final r = await b.sync(); // bilgisayarınki daha yeni
    expect(r.conflicts, 1);
    expect(b.store.noteById(n.id)!.body, 'Bilgisayarda yazıldı');
    final copy = b.store.activeNotes.firstWhere((x) => x.id != n.id);
    expect(copy.body, 'Telefonda yazıldı');
    expect(copy.title, contains('çakışma kopyası'));

    await b.sync(); // kopyayı yükle
    await a.sync();
    expect(a.store.noteById(n.id)!.body, 'Bilgisayarda yazıldı');
    expect(a.store.activeNotes.length, 2);
  });

  test('Çöp kutusuna taşıma ve geri alma eşitlenir', () async {
    final p = a.store.createFolder(kind: NodeKind.project, name: 'P');
    a.store.createNote(parentId: p.id);
    await a.sync();
    await b.sync();

    a.tick();
    a.store.trashFolder(p.id);
    await a.sync();
    await b.sync();
    expect(b.store.projects, isEmpty);
    expect(b.store.trash.single.folder?.id, p.id);

    b.tick();
    b.store.restoreFolder(p.id);
    await b.sync();
    await a.sync();
    expect(a.store.projects.single.id, p.id);
    expect(a.store.activeNotes.length, 1);
  });

  test('Kalıcı silme diğer cihaza geçer, Drive\'da "silindi" işareti kalır', () async {
    final n = a.store.createNote(title: 'Sil');
    await a.sync();
    await b.sync();

    a.store.trashNote(n.id);
    a.store.deleteNoteForever(n.id);
    final r = await a.sync();
    expect(r.deletedRemote, 1);
    expect(drive.contentByName('n_${n.id}.json'), contains('"purged":true'));

    final rb = await b.sync();
    expect(rb.deletedLocal, 1);
    expect(b.store.noteById(n.id), isNull);

    expect((await a.sync()).changedAnything, isFalse);
    expect((await b.sync()).changedAnything, isFalse);
  });

  test('Silinmiş not başka cihazda düzenlenirse kaybolmaz', () async {
    final n = a.store.createNote(title: 'Önemli');
    await a.sync();
    await b.sync();

    a.store.deleteNoteForever(n.id);
    await a.sync();
    b.tick();
    b.store.updateNoteText(n.id, body: 'Bu arada yazdım');
    await b.sync();
    expect(b.store.noteById(n.id)?.body, 'Bu arada yazdım');
    expect(drive.contentByName('n_${n.id}.json'), contains('Bu arada yazdım'));

    await a.sync();
    expect(a.store.noteById(n.id)?.body, 'Bu arada yazdım');
  });

  test('Drive\'dan elle silinen not çöp kutusuna kurtarılır', () async {
    final n = a.store.createNote(title: 'Yanlışlıkla silinecek');
    await a.sync();
    await b.sync();

    final fileId = drive.files.entries.firstWhere((e) => e.value.name == 'n_${n.id}.json').key;
    await drive.delete(fileId);

    final r = await a.sync();
    expect(r.rescued, 1);
    expect(a.store.noteById(n.id)!.isDeleted, isTrue);
    expect(a.store.trash.single.note?.id, n.id);
    expect(drive.contentByName('n_${n.id}.json'), contains('Yanlışlıkla silinecek'));

    await b.sync();
    expect(b.store.noteById(n.id)!.isDeleted, isTrue);

    b.tick();
    b.store.restoreNote(n.id);
    await b.sync();
    await a.sync();
    expect(a.store.noteById(n.id)!.isDeleted, isFalse);
  });

  test('Klasördeki başka dosyalar yok sayılır', () async {
    await drive.upload('beni-okuma.txt', 'merhaba');
    final r = await a.sync();
    expect(r.changedAnything, isFalse);
    expect(drive.files.length, 1);
  });

  test('Eşitleme durumu cihazda saklanır', () async {
    a.store.createNote(title: 'Kalıcı');
    await a.sync();
    expect(a.repo.syncState?['hashes'], isA<Map>());
    // Aynı veriyle yeniden açılan cihaz gereksiz yükleme yapmaz.
    final reopened = KarargahStore(a.repo);
    await reopened.load();
    final r = await SyncEngine(store: reopened, remote: drive, repo: a.repo).run();
    expect(r.changedAnything, isFalse);
  });

  test('SyncController bağlanınca eşitler ve durumu bildirir', () async {
    a.store.createNote(title: 'Kontrol');
    final c = SyncController(store: a.store, repo: a.repo);
    expect(c.phase, SyncPhase.disconnected);
    c.connect(drive);
    for (var i = 0; i < 200 && (c.phase != SyncPhase.idle || c.lastSyncedAt == null); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(c.phase, SyncPhase.idle);
    expect(c.lastSyncedAt, isNotNull);
    expect(drive.files.length, 1);
    c.dispose();
  });

  test('Kullanılmayan ekleri temizle: eski artıklar silinir, kullanılanlar kalır', () async {
    final n = a.store.createNote(title: 'Ekli');
    await a.store.addAttachmentBytes(n.id, 'kalsin.png', [1]);
    await a.sync();
    // Eski sürümden kalmış, hiçbir notun bilmediği bir dosya:
    await drive.uploadBytes('eski.png', [9], folder: attachmentsFolder);
    final c = SyncController(store: a.store, repo: a.repo);
    c.connect(drive);
    final deleted = await c.cleanUnusedAttachments();
    expect(deleted, 1);
    expect(drive.namesIn(attachmentsFolder).length, 1);
    c.dispose();
  });
}
