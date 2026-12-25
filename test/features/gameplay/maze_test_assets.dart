import 'dart:io';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/character_sprites.dart';
import 'package:tiger_kid_elephant/features/gameplay/components/maze_art.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/maze_level_loader.dart';
import 'package:tiger_kid_elephant/features/gameplay/maze_skin.dart';

/// Reads a level's maze file straight from disk, through the same parser and
/// checks the game uses.
LevelConfig testLevel(String levelId) => MazeLevelLoader.parse(
  File(mazeLevelAssets[levelId]!).readAsStringSync(),
  levelId: levelId,
);

final villageTrailLevel = testLevel(firstLevelId);
final riverCrossingLevel = testLevel(secondLevelId);

/// Puts every maze level, read from disk, into the app's level loader.
///
/// Filling the cache synchronously keeps asset I/O out of widget tests'
/// fake-async zone, and checks the files with the same parser the game uses.
void preloadTestLevels() {
  for (final levelId in mazeLevelAssets.keys) {
    MazeLevelLoader.instance.put(levelId, testLevel(levelId));
  }
}

/// Caches the character sprites and loads every maze level, so a game can be
/// created and mounted inside a widget test.
Future<void> loadMazeSprites(WidgetTester tester) async {
  preloadTestLevels();
  await tester.runAsync(() async {
    await Future.wait(MazeSkin.values.map(MazeArt.load));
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
