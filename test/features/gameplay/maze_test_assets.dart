import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/character_sprites.dart';

Future<void> loadMazeSprites(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final image in [
      CharacterSprites.kidReadMap,
      ...CharacterSprites.kidWalk,
      ...CharacterSprites.kidRun,
      CharacterSprites.elephant,
      ...CharacterSprites.tigerWalk,
      'levels/level_stele_checkpoint.png',
    ]) {
      await Sprite.load(image);
    }
  });
}
