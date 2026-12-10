import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/character_sprites.dart';

void main() {
  testWidgets('Kid sprites are bundled where the component expects them', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      for (final name in [
        CharacterSprites.kidReadMap,
        ...CharacterSprites.kidWalk,
        ...CharacterSprites.kidRun,
      ]) {
        final sprite = await Sprite.load(name);
        expect(sprite.srcSize.x, greaterThan(0));
        expect(sprite.srcSize.y, greaterThan(0));
      }
    });
  });
}
