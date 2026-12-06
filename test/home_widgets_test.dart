import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/data/models.dart';
import 'package:karargah/data/repository.dart';
import 'package:karargah/data/store.dart';
import 'package:karargah/platform/home_widgets.dart';
import 'package:karargah/settings/app_settings.dart';

void main() {
  test('Widget verisi: bugünün ve gecikmiş görevleri, kilitliler hariç; sabit not', () async {
    final store = KarargahStore(MemoryRepository());
    await store.load();
    final settings = AppSettings();
    final today = store.today;

    final n = store.createNote(title: 'Ödevler');
    final a = store.addTask(n.id, 'Bugün')!;
    final b = store.addTask(n.id, 'Dün')!;
    final c = store.addTask(n.id, 'Yarın')!;
    store.addTask(n.id, 'Tarihsiz');
    store.setTaskDue(n.id, a.id, today);
    store.setTaskDue(n.id, b.id, today.subtract(const Duration(days: 1)));
    store.setTaskDue(n.id, c.id, today.add(const Duration(days: 1)));

    final gizli = store.createFolder(kind: NodeKind.project, name: 'Gizli');
    store.setFolderLocked(gizli.id, true);
    final g = store.createNote(title: 'Sır', parentId: gizli.id);
    final s = store.addTask(g.id, 'Gizli görev')!;
    store.setTaskDue(g.id, s.id, today);

    settings.setWidgetNoteId(g.id);
    var p = buildPayload(store, settings);
    final tasks = (p['gorevler'] as List).cast<Map<String, Object?>>();
    expect(tasks.map((t) => t['metin']), unorderedEquals(['Bugün', 'Dün']));
    expect(tasks.firstWhere((t) => t['metin'] == 'Dün')['gecikti'], isTrue);
    expect(p['sabit'], isNull, reason: 'Kilitli not ana ekranda görünmemeli');

    settings.setWidgetNoteId(n.id);
    p = buildPayload(store, settings);
    expect((p['sabit'] as Map)['baslik'], 'Ödevler');
    expect((p['renk'] as Map)['vurgu'], isA<int>());
  });
}
