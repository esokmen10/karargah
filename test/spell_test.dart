import 'package:flutter_test/flutter_test.dart';
import 'package:karargah/platform/spell.dart';

void main() {
  test('Kısaltma, sayı, adres ve kullanıcının sözlüğündekiler işaretlenmez', () {
    expect(SpellService.shouldSkip('NATO', {}), isTrue);
    expect(SpellService.shouldSkip('NATO\'da', {}), isTrue);
    expect(SpellService.shouldSkip('3.', {}), isTrue);
    expect(SpellService.shouldSkip('a@b', {}), isTrue);
    expect(SpellService.shouldSkip('Karargah', {'karargah'}), isTrue);
    expect(SpellService.shouldSkip('İzmir', {'izmir'}), isTrue);
    expect(SpellService.shouldSkip('yanlız', {}), isFalse);
  });
}
