import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/data/models.dart';
import 'package:karargah/data/repository.dart';
import 'package:karargah/data/store.dart';
import 'package:karargah/data/turkish_text.dart';

void main() {
  late MemoryRepository repo;
  late KarargahStore store;
  var now = DateTime(2026, 12, 1, 10);

  setUp(() async {
    now = DateTime(2026, 12, 1, 10);
    repo = MemoryRepository();
    store = KarargahStore(repo, clock: () => now);
    await store.load();
  });

  group('Düzen kuralları', () {
    test('Kitaplık › Klasör › Alt klasör oluşturulur', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'Okul');
      final lib = store.createFolder(kind: NodeKind.folder, name: 'Bölüm', parentId: p.id);
      final f = store.createFolder(
          kind: NodeKind.folder, name: 'Dersler', parentId: lib.id);
      final sub = store.createFolder(kind: NodeKind.folder, name: 'Haftalık okumalar', parentId: f.id);
      expect(store.pathLabel(sub.id),
          'Okul › Bölüm › Dersler › Haftalık okumalar');
      expect(store.projectOf(sub.id)?.id, p.id);
    });

    test('Eski sürümdeki ara kitaplık klasör olarak okunur', () {
      final f = Folder.fromJson({
        'id': 'x',
        'kind': 'library',
        'name': 'Eski',
        'parentId': 'p',
        'createdAt': '2026-12-01T10:00:00.000',
        'updatedAt': '2026-12-01T10:00:00.000',
      });
      expect(f.kind, NodeKind.folder);
      expect(f.toJson()['kind'], 'folder');
    });

    test('Klasör doğrudan kitaplığın altına açılır', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'İş');
      final f = store.createFolder(kind: NodeKind.folder, name: '1. Hafta', parentId: p.id);
      expect(f.parentId, p.id);
    });

    test('Klasör en üst seviyeye, kitaplık bir klasörün içine eklenemez', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      final f = store.createFolder(kind: NodeKind.folder, name: 'F', parentId: p.id);
      expect(() => store.createFolder(kind: NodeKind.project, name: 'L', parentId: f.id),
          throwsArgumentError);
      expect(() => store.createFolder(kind: NodeKind.folder, name: 'F2'), throwsArgumentError);
      expect(() => store.createFolder(kind: NodeKind.project, name: '  '), throwsArgumentError);
    });
  });

  group('Taşıma, sıralama, gelen kutusu', () {
    test('Klasör başka klasöre taşınır; kendi altına taşınamaz', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      final a = store.createFolder(kind: NodeKind.folder, name: 'A', parentId: p.id);
      final b = store.createFolder(kind: NodeKind.folder, name: 'B', parentId: p.id);
      final a1 = store.createFolder(kind: NodeKind.folder, name: 'A1', parentId: a.id);
      expect(store.canMoveFolder(a.id, a1.id), isFalse);
      expect(store.canMoveFolder(p.id, b.id), isFalse);
      store.moveFolder(a.id, b.id);
      expect(store.folderById(a.id)!.parentId, b.id);
    });

    test('Sıralama ve gelen kutusu', () {
      final x = store.createNote(title: 'Zeytin');
      now = now.add(const Duration(minutes: 1));
      final y = store.createNote(title: 'çilek');
      now = now.add(const Duration(minutes: 1));
      store.updateNoteText(x.id, body: 'güncel');
      expect(store.activeNotes.first.id, x.id);
      store.sort = NoteSort.created;
      expect(store.activeNotes.first.id, y.id);
      store.sort = NoteSort.title;
      expect(store.activeNotes.map((n) => n.title).toList(), ['çilek', 'Zeytin']);
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      store.moveNote(x.id, p.id);
      expect(store.inboxNotes.map((n) => n.id), [y.id]);
    });
  });

  group('Hızlı Notlar, çoğaltma, ek geri alma', () {
    test('Hızlı Notlar oluşur, silinemez, en üstte durur', () {
      store.createFolder(kind: NodeKind.project, name: 'Ağaç');
      store.ensureQuickNotes();
      expect(store.projects.first.id, KarargahStore.quickNotesId);
      store.trashFolder(KarargahStore.quickNotesId);
      store.renameFolder(KarargahStore.quickNotesId, 'Başka');
      expect(store.quickNotes!.isDeleted, isFalse);
      expect(store.quickNotes!.name, 'Hızlı Notlar');
      expect(store.defaultNoteParent, KarargahStore.quickNotesId);
      store.ensureQuickNotes();
      expect(store.projects.where((f) => f.id == KarargahStore.quickNotesId).length, 1);
    });

    test('Son kullanılan klasörler önerilir', () {
      store.ensureQuickNotes();
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      final a = store.createFolder(kind: NodeKind.folder, name: 'A', parentId: p.id);
      store.createNote(parentId: a.id, title: 'x');
      now = now.add(const Duration(minutes: 1));
      store.createNote(parentId: p.id, title: 'y');
      store.createNote(parentId: KarargahStore.quickNotesId, title: 'z');
      expect(store.recentFolders().map((f) => f.id), [p.id, a.id]);
    });

    test('Not çoğaltılır; ek dosyası iki not arasında paylaşılır', () async {
      final n = store.createNote(title: 'Şablon');
      store.updateNoteText(n.id, body: 'gövde');
      final a = await store.addAttachmentBytes(n.id, 'resim.png', [9, 9]);
      final copy = store.duplicateNote(n.id)!;
      expect(copy.title, 'Şablon (kopya)');
      expect(copy.body, 'gövde');
      expect(copy.attachments.single.fileName, a!.fileName);
      store.trashNote(n.id);
      store.deleteNoteForever(n.id);
      await store.flush();
      expect(await repo.hasAttachment(a.fileName), isTrue);
    });

    test('Kaldırılan ek geri alınabilir, kullanılmayan dosya temizlenir', () async {
      final n = store.createNote(title: 'Ekli');
      final a = await store.addAttachmentBytes(n.id, 'b.pdf', [1]);
      store.removeAttachment(n.id, a!.id);
      expect(store.noteById(n.id)!.attachments, isEmpty);
      store.restoreAttachment(n.id, a, 0);
      expect(store.noteById(n.id)!.attachments.single.id, a.id);
      store.removeAttachment(n.id, a.id);
      await store.cleanUnusedAttachments();
      expect(await repo.hasAttachment(a.fileName), isFalse);
    });
  });

  group('Arşiv, birleştirme, sıralama, tarih, kilit, şablon', () {
    test('Arşivdeki not listelerde görünmez, arşivde görünür', () {
      final n = store.createNote(title: 'Eski');
      store.setArchived(n.id, true);
      expect(store.activeNotes, isEmpty);
      expect(store.archivedNotes.single.id, n.id);
      store.setArchived(n.id, false);
      expect(store.activeNotes.single.id, n.id);
    });

    test('Not birleştirme: kaynak hedefin sonuna eklenir, kaynak çöpe gider', () {
      final a = store.createNote(title: 'Hedef');
      store.updateNoteText(a.id, body: 'birinci');
      final b = store.createNote(title: 'Kaynak');
      store.updateNoteText(b.id, body: 'ikinci');
      store.addTask(b.id, 'görev');
      store.mergeNotes(b.id, a.id);
      final merged = store.noteById(a.id)!;
      expect(merged.body, 'birinci\n\n## Kaynak\n\nikinci');
      expect(merged.tasks.single.text, 'görev');
      expect(store.noteById(b.id)!.isDeleted, isTrue);
    });

    test('Elle sıralama', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      final x = store.createNote(parentId: p.id, title: 'x');
      now = now.add(const Duration(minutes: 1));
      final y = store.createNote(parentId: p.id, title: 'y');
      now = now.add(const Duration(minutes: 1));
      final z = store.createNote(parentId: p.id, title: 'z');
      store.sort = NoteSort.manual;
      expect(store.notesIn(p.id).map((n) => n.title), ['z', 'y', 'x']);
      store.reorder(store.notesIn(p.id), 2, 0); // x en üste
      expect(store.notesIn(p.id).map((n) => n.title), ['x', 'z', 'y']);
      expect(store.noteById(x.id)!.updatedAt.isBefore(store.noteById(z.id)!.updatedAt), isTrue);
      expect(y.order, 2);
    });

    test('Görev son tarihi ve sıralama', () {
      final n = store.createNote(title: 'İşler');
      final t1 = store.addTask(n.id, 'sonra');
      final t2 = store.addTask(n.id, 'yakın');
      store.setTaskDue(n.id, t1!.id, DateTime(2027, 1, 10));
      store.setTaskDue(n.id, t2!.id, DateTime(2026, 12, 5, 15, 30));
      expect(store.noteById(n.id)!.tasks.last.due, DateTime(2026, 12, 5));
      expect(store.allTasks().map((r) => r.task.text), ['yakın', 'sonra']);
      final back = Note.fromJson(store.noteById(n.id)!.toJson());
      expect(back.tasks.first.due, DateTime(2027, 1, 10));
    });

    test('Kilitli klasördeki notlar kilit açılana kadar gizli', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'Gizli');
      final f = store.createFolder(kind: NodeKind.folder, name: 'Alt', parentId: p.id);
      final n = store.createNote(parentId: f.id, title: 'özel');
      store.createNote(title: 'açık');
      store.setFolderLocked(p.id, true);
      expect(store.activeNotes.map((x) => x.title), ['açık']);
      expect(store.search('özel'), isEmpty);
      expect(store.isHiddenByLock(f.id), isTrue);
      store.unlock();
      expect(store.search('özel').single.id, n.id);
      store.lock();
      expect(store.isHiddenByLock(n.parentId), isTrue);
      store.ensureQuickNotes();
      store.setFolderLocked(KarargahStore.quickNotesId, true);
      expect(store.quickNotes!.locked, isFalse);
    });

    test('Şablon kaydetme ve şablondan not', () {
      final n = store.createNote(title: 'Plan');
      store.updateNoteText(n.id, body: 'gövde');
      final t = store.saveAsTemplate(n.id)!;
      expect(store.userTemplates.single.id, t.id);
      expect(store.activeNotes.any((x) => x.id == t.id), isFalse);
      final m = store.createFromTemplate(title: 'Yeni', body: 'b', tasks: ['g']);
      expect(m.body, 'b');
      expect(m.tasks.single.text, 'g');
    });
  });

  group('Arama', () {
    test('Türkçe harflerden bağımsız bulur', () {
      store.createNote(title: 'Işık ve İzmir');
      store.createNote(title: 'Başka not');
      expect(store.search('isik').length, 1);
      expect(store.search('IŞIK').length, 1);
      expect(store.search('izmir').length, 1);
      expect(store.search('ışık izmir').length, 1);
      expect(store.search('yok').length, 0);
    });

    test('Görev metninde ve klasör içinde arar', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'Ders');
      final f = store.createFolder(kind: NodeKind.folder, name: 'Hafta', parentId: p.id);
      final n = store.createNote(parentId: f.id, title: 'Plan');
      store.addTask(n.id, 'Sunumu güncelle');
      store.createNote(title: 'Dışarıda');
      expect(store.search('sunumu').single.id, n.id);
      expect(store.search('', withinFolder: p.id).single.id, n.id);
    });

    test('trLower ve sıralama', () {
      expect(trLower('IŞIK İZMİR'), 'ışık izmir');
      expect(trCompare('cam', 'çay') < 0, isTrue);
      expect(trCompare('ılık', 'ince') < 0, isTrue);
      expect(trCompare('Zeytin', 'armut') > 0, isTrue);
    });
  });

  group('Çöp kutusu', () {
    test('Klasör silinince içindekiler de gider, geri alınınca döner', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      final f = store.createFolder(kind: NodeKind.folder, name: 'F', parentId: p.id);
      final n = store.createNote(parentId: f.id, title: 'Not');
      store.trashFolder(p.id);
      expect(store.projects, isEmpty);
      expect(store.activeNotes, isEmpty);
      expect(store.trash.length, 1);
      expect(store.trash.single.folder?.id, p.id);

      store.restoreFolder(p.id);
      expect(store.projects.single.id, p.id);
      expect(store.noteById(n.id)!.isDeleted, isFalse);
      expect(store.trash, isEmpty);
    });

    test('Klasörü silinmiş not geri alınınca klasörü de döner', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      final n = store.createNote(parentId: p.id);
      store.trashFolder(p.id);
      store.restoreNote(n.id);
      expect(store.folderById(p.id)!.isDeleted, isFalse);
      expect(store.noteById(n.id)!.isDeleted, isFalse);
    });

    test('30 günden eski öğeler kalıcı silinir', () async {
      final n = store.createNote(title: 'Eski');
      store.trashNote(n.id);
      expect(store.daysLeft(store.noteById(n.id)!.deletedAt!), 30);
      now = now.add(const Duration(days: 31));
      await store.purgeExpiredTrash();
      expect(store.noteById(n.id), isNull);
      expect(repo.notes.containsKey(n.id), isFalse);
    });

    test('Çöp kutusunu boşalt', () async {
      final a = store.createNote();
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      store.trashNote(a.id);
      store.trashFolder(p.id);
      store.emptyTrash();
      await store.flush();
      expect(store.trash, isEmpty);
      expect(store.folderById(p.id), isNull);
    });
  });

  group('Notlar ve görevler', () {
    test('Sabitlenen not en üstte', () {
      final a = store.createNote(title: 'A');
      now = now.add(const Duration(minutes: 1));
      store.createNote(title: 'B');
      store.togglePin(a.id);
      expect(store.activeNotes.first.id, a.id);
      expect(store.pinnedNotes.single.id, a.id);
    });

    test('Görev ekle, işaretle, sil', () {
      final n = store.createNote();
      final t = store.addTask(n.id, 'Oku')!;
      store.addTask(n.id, 'Yaz');
      expect(store.openTaskCount, 2);
      store.toggleTask(n.id, t.id);
      expect(store.openTaskCount, 1);
      expect(store.allTasks().last.task.id, t.id);
      store.removeTask(n.id, t.id);
      expect(store.noteById(n.id)!.tasks.length, 1);
      expect(store.addTask(n.id, '   '), isNull);
    });

    test('Not taşınır', () {
      final p = store.createFolder(kind: NodeKind.project, name: 'P');
      final n = store.createNote();
      store.moveNote(n.id, p.id);
      expect(store.notesIn(p.id).single.id, n.id);
    });

    test('Metin değişikliği kısa süre sonra kaydedilir', () async {
      final n = store.createNote();
      store.updateNoteText(n.id, title: 'Yeni başlık');
      await store.flush();
      expect(repo.notes[n.id]!['title'], 'Yeni başlık');
    });
  });

  test('Dosyaya kaydedip geri okur', () async {
    final dir = await Directory.systemTemp.createTemp('karargah_test');
    addTearDown(() => dir.delete(recursive: true));
    final s1 = KarargahStore(FileRepository(dir));
    await s1.load();
    final p = s1.createFolder(kind: NodeKind.project, name: 'Okul', colorIndex: 1);
    final n = s1.createNote(parentId: p.id, title: 'Okuma notu');
    s1.addTask(n.id, 'Özet çıkar');
    await s1.saveSettings({'theme': 'dark'});
    await s1.flush();

    final s2 = KarargahStore(FileRepository(dir));
    await s2.load();
    expect(s2.projects.single.name, 'Okul');
    expect(s2.projects.single.colorIndex, 1);
    expect(s2.notesIn(p.id).single.tasks.single.text, 'Özet çıkar');
    expect(s2.loadedSettings?['theme'], 'dark');
  });

  group('Sürüm geçmişi', () {
    test('Düzenlemeden önceki hâl saklanır, 10 dakikada bir yeni sürüm', () async {
      final n = store.createNote(title: 'Plan');
      store.updateNoteText(n.id, body: 'ilk');
      now = now.add(const Duration(minutes: 2));
      store.updateNoteText(n.id, body: 'ilk ve ikinci'); // aralık kısa: sürüm yok
      now = now.add(const Duration(minutes: 11));
      store.updateNoteText(n.id, body: 'üçüncü');
      await store.flush();
      final h = await store.historyOf(n.id);
      expect(h.length, 2);
      expect(h.first.body, 'ilk ve ikinci'); // en yeni önce
      expect(h.last.body, '');
    });

    test('Eski sürüme dönülür, şimdiki hâl de geçmişe eklenir', () async {
      final n = store.createNote(title: 'Taslak');
      store.addTask(n.id, 'Oku');
      now = now.add(const Duration(minutes: 11));
      store.updateNoteText(n.id, title: 'Son hâl', body: 'yeni metin');
      await store.flush();
      final old = (await store.historyOf(n.id)).first;
      expect(old.title, 'Taslak');
      expect(old.tasks.single.text, 'Oku');

      store.restoreVersion(n.id, old);
      await store.flush();
      final back = store.noteById(n.id)!;
      expect(back.title, 'Taslak');
      expect(back.body, '');
      expect(back.tasks.single.text, 'Oku');
      final h = await store.historyOf(n.id);
      expect(h.first.title, 'Son hâl');
    });

    test('En fazla 50 sürüm tutulur, kalıcı silmede geçmiş de silinir', () async {
      final n = store.createNote(title: 'Çok');
      for (var i = 0; i < 60; i++) {
        now = now.add(const Duration(minutes: 11));
        store.updateNoteText(n.id, body: 'sürüm $i');
      }
      await store.flush();
      expect((await store.historyOf(n.id)).length, KarargahStore.historyLimit);
      store.deleteNoteForever(n.id);
      await store.flush();
      expect(repo.history.containsKey(n.id), isFalse);
    });

    test('Dosyada saklanır', () async {
      final dir = await Directory.systemTemp.createTemp('karargah_gecmis');
      addTearDown(() => dir.delete(recursive: true));
      final s1 = KarargahStore(FileRepository(dir));
      await s1.load();
      final n = s1.createNote(title: 'A');
      s1.updateNoteText(n.id, title: 'B');
      await s1.flush();
      final s2 = KarargahStore(FileRepository(dir));
      await s2.load();
      expect((await s2.historyOf(n.id)).single.title, 'A');
    });
  });

  test('Not hizası saklanır, eski notlar sola yaslı kalır', () async {
    final store = KarargahStore(MemoryRepository());
    await store.load();
    final n = store.createNote(title: 'Hiza');
    expect(n.align, 'left');
    expect(n.toJson().containsKey('align'), isFalse);
    store.setNoteAlign(n.id, 'justify');
    final back = Note.fromJson(n.toJson());
    expect(back.align, 'justify');
    expect(Note.fromJson({...n.toJson(), 'align': 'saçma'}).align, 'left');
  });
}
