import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_brain.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';

import 'maze_test_assets.dart';

Future<VillageTrailGame> _mount(WidgetTester tester, String levelId) async {
  await loadMazeSprites(tester);
  final game = VillageTrailGame(
    levelId: levelId,
    requestPuzzle: (_) async => null,
  );
  await tester.pumpWidget(MaterialApp(home: GameWidget(game: game)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  return game;
}

Vector2 _centre(VillageTrailGame game, GridCoord cell) {
  final tile = game.size.x / game.level.cols;
  return Vector2((cell.col + 0.5) * tile, (cell.row + 0.5) * tile);
}

void main() {
  testWidgets('the game is built from the loaded maze file', (tester) async {
    final game = await _mount(tester, secondLevelId);
    expect(game.level.levelNameEn, riverCrossingLevel.levelNameEn);
    expect(game.kid!.position, _centre(game, riverCrossingLevel.kidSpawn));
    expect(
      game.tigers.single.spawnPosition,
      _centre(game, riverCrossingLevel.tigers.single.spawnLocation),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('River Crossing Tiger chases faster than the Village Trail one', (
    tester,
  ) async {
    final river = await _mount(tester, secondLevelId);
    final riverConfig = river.tigers.single.brain.config;
    expect(riverConfig.chaseSpeed, closeTo(128 / 0.8, 1e-9));
    expect(riverConfig.prowlSpeed, closeTo(128 / 0.9, 1e-9));
    await tester.pumpWidget(const SizedBox.shrink());

    final village = await _mount(tester, firstLevelId);
    expect(
      village.tigers.single.brain.config.chaseSpeed,
      const TigerConfig().chaseSpeed,
    );
    // Both stay slower than the Kid's walk, so the Kid can always escape.
    expect(riverConfig.chaseSpeed, lessThan(village.movement.walkSpeed));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('safe alcoves are open to the Kid and closed to the Tiger', (
    tester,
  ) async {
    final game = await _mount(tester, secondLevelId);
    for (final cell in riverCrossingLevel.safeCells) {
      final centre = _centre(game, cell);
      expect(game.walls.overlaps(centre.x, centre.y, 1, 1), isFalse);
      expect(game.tigerWalls.overlaps(centre.x, centre.y, 1, 1), isTrue);
      expect(game.isSafePosition(centre), isTrue);
    }
    expect(game.isSafePosition(_centre(game, const GridCoord(3, 3))), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a Kid in an alcove is neither caught nor chased', (
    tester,
  ) async {
    final game = await _mount(tester, secondLevelId);
    final events = <LevelOutcome>[];
    game.outcomes.listen(events.add);
    final kid = game.kid!;
    final tiger = game.tigers.single;

    // The alcove below the Tiger's patrol corner at (5, 7).
    kid.position.setFrom(_centre(game, const GridCoord(6, 7)));
    tiger.position.setFrom(kid.position);
    await tester.pump(const Duration(milliseconds: 16));
    expect(events, isEmpty);
    expect(game.remainingLives, 1);

    // Next to the alcove, in plain sight on the patrol corner.
    tiger.position.setFrom(_centre(game, const GridCoord(4, 7)));
    tiger.brain.reset();
    await tester.pump(const Duration(milliseconds: 16));
    expect(tiger.brain.state, TigerState.prowling);

    // Stepping out into the corridor makes the Kid fair game again.
    kid.position.setFrom(_centre(game, const GridCoord(5, 7)));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tiger.brain.state, TigerState.chasing);
    tiger.position.setFrom(kid.position);
    await tester.pump(const Duration(milliseconds: 16));
    expect(events, [LevelOutcome.tigerCaughtKid]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a chasing Tiger follows the corridor round the island', (
    tester,
  ) async {
    final game = await _mount(tester, secondLevelId);
    final kid = game.kid!;
    final tiger = game.tigers.single;
    final walls = game.tigerWalls;
    // Tiger on the top river row, Kid straight below it across the island,
    // close enough to see but with the island wall in between for most of it.
    tiger.position.setFrom(_centre(game, const GridCoord(3, 6)));
    kid.position.setFrom(_centre(game, const GridCoord(3, 4)));
    kid.enabled = false;
    tiger.brain.reset();
    for (var frame = 0; frame < 120; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final p = tiger.position;
      final half = tiger.collisionSize / 2;
      expect(walls.overlaps(p.x, p.y, half.x, half.y), isFalse);
      if (game.outcome != null) break;
    }
    expect(game.outcome, LevelOutcome.tigerCaughtKid);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
