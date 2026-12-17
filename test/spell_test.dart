import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/platform/spell.dart';

void main() {
  test('Kısaltma, sayı, adres ve kullanıcının sözlüğündekiler işaretlenmez', () {
    expect(SpellService.shouldSkip('KHO', {}), isTrue);
    expect(SpellService.shouldSkip('FYO\'da', {}), isTrue);
    expect(SpellService.shouldSkip('3.', {}), isTrue);
    expect(SpellService.shouldSkip('a@b', {}), isTrue);
    expect(SpellService.shouldSkip('Orduevi', {'orduevi'}), isTrue);
    expect(SpellService.shouldSkip('İzmir', {'izmir'}), isTrue);
    expect(SpellService.shouldSkip('yanlız', {}), isFalse);
  });
}
