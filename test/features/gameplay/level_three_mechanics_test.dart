import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_brain.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_theme.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/integration/puzzle_completion_event.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/integration/puzzle_request.dart';

import 'maze_test_assets.dart';

final _jungle = testLevel(thirdLevelId);

var _puzzleRound = 0;

/// Every gate puzzle is answered correctly.
Future<PuzzleCompletionEvent?> _solve(PuzzleRequest request) async =>
    PuzzleCompletionEvent(
      levelId: request.levelId,
      puzzleId: 'jungle-${_puzzleRound++}',
      puzzleType: request.puzzleType,
      difficulty: request.difficulty,
      vocabularyId: request.configuration.targetVocabularyId!,
      isCompleted: true,
      isCorrect: true,
      attempts: 1,
      hintsUsed: 0,
      score: 100,
    );

Future<VillageTrailGame> _mount(
  WidgetTester tester, {
  LevelConfig? level,
}) async {
  await loadMazeSprites(tester);
  if (level != null) MazeLevelLoader.instance.put(thirdLevelId, level);
  final game = VillageTrailGame(levelId: thirdLevelId, requestPuzzle: _solve);
  await tester.pumpWidget(MaterialApp(home: GameWidget(game: game)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  return game;
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  preloadTestLevels();
}

Vector2 _centre(VillageTrailGame game, GridCoord cell) {
  final tile = game.size.x / game.level.cols;
  return Vector2((cell.col + 0.5) * tile, (cell.row + 0.5) * tile);
}

/// Level 3 with a second Tiger patrolling the top corridor.
LevelConfig _withSecondTiger() {
  final json = _jungle.toJson();
  final second = Map<String, dynamic>.of(_jungle.tigers.first.toJson())
    ..['tigerId'] = 'T3_CANOPY'
    ..['spawnLocation'] = const GridCoord(1, 6).toJson()
    ..['patrolWaypoints'] = [
      const GridCoord(1, 3).toJson(),
      const GridCoord(1, 6).toJson(),
    ]
    ..['secondsPerTile'] = 1.0
    ..['chaseSecondsPerTile'] = null;
  json['tigers'] = [...json['tigers'] as List, second];
  return LevelConfig.fromJson(json);
}

void main() {
  testWidgets('Jungle Trail is built from its maze file', (tester) async {
    final game = await _mount(tester);
    expect(game.level.levelNameEn, 'Jungle Trail');
    expect(game.theme, LevelTheme.jungle);
    expect(game.kid!.position, _centre(game, _jungle.kidSpawn));
    expect(
      game.tigers.single.spawnPosition,
      _centre(game, _jungle.tigers.single.spawnLocation),
    );
    expect(game.elephantGoal!.position, _centre(game, _jungle.elephantGoal));
    expect(_jungle.puzzleGates, hasLength(3));
    await _unmount(tester);
  });

  testWidgets('the Jungle Tiger sees further and stays escapable', (
    tester,
  ) async {
    final game = await _mount(tester);
    final config = game.tigers.single.brain.config;
    expect(config.detectionRange, 3 * 128);
    expect(config.loseRange, 4 * 128);
    expect(config.prowlSpeed, closeTo(128 / 0.8, 1e-9));
    // The file asks for 0.7 s/tile; the fairness cap keeps it below a walk
    // but above the River Crossing Tiger's 160 px/s.
    expect(config.chaseSpeed, lessThan(game.movement.walkSpeed));
    expect(config.chaseSpeed, greaterThan(128 / 0.8));
    await _unmount(tester);
  });

  testWidgets('safe cells are open to the Kid and closed to the Tiger', (
    tester,
  ) async {
    final game = await _mount(tester);
    for (final cell in _jungle.safeCells) {
      final centre = _centre(game, cell);
      expect(game.walls.overlaps(centre.x, centre.y, 1, 1), isFalse);
      expect(game.tigerWalls.overlaps(centre.x, centre.y, 1, 1), isTrue);
      expect(game.isSafePosition(centre), isTrue);
    }
    await _unmount(tester);
  });

  testWidgets('stepping out of an alcove away from a Tiger is not a catch', (
    tester,
  ) async {
    final game = await _mount(tester);
    final kid = game.kid!;
    final tiger = game.tigers.single..enabled = false;
    // Kid low in the (2, 5) alcove; the Tiger just below it in the corridor,
    // its box overlapping the Kid's (the alcove is a wall to the Tiger).
    kid.position.setValues(5.5 * 128, 370);
    tiger.position.setValues(5.5 * 128, 3 * 128 + 22);
    game.update(1 / 60);
    expect(game.outcome, isNull);

    // One long frame walks the Kid up out of the alcove, clear of the Tiger.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    game.update(0.7);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    expect(game.isSafePosition(kid.position), isFalse);
    expect(game.outcome, isNull);
    await _unmount(tester);
  });

  testWidgets('the three gates open the trail in order, then the Elephant '
      'wins', (tester) async {
    final game = await _mount(tester);
    final kid = game.kid!;
    for (final tiger in game.tigers) {
      tiger.enabled = false;
    }
    bool blocked(GridCoord cell) {
      final c = _centre(game, cell);
      return game.walls.overlaps(c.x, c.y, 1, 1);
    }

    for (final gate in _jungle.puzzleGates) {
      expect(gate.tilesToReveal.every(blocked), isTrue, reason: gate.gateId);
    }
    for (var i = 0; i < _jungle.puzzleGates.length; i++) {
      final gate = _jungle.puzzleGates[i];
      kid.position.setFrom(_centre(game, _jungle.kidSpawn));
      await tester.pump(const Duration(milliseconds: 16));
      kid.position.setFrom(_centre(game, gate.location));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.clearedGates.value, i + 1, reason: gate.gateId);
      expect(gate.tilesToReveal.any(blocked), isFalse, reason: gate.gateId);
      for (final tiger in game.tigers) {
        tiger.enabled = false;
      }
    }

    kid.position.setFrom(game.elephantGoal!.position);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.outcome, LevelOutcome.elephantReached);
    await _unmount(tester);
  });

  testWidgets('every Tiger in the level file patrols, catches and retries', (
    tester,
  ) async {
    final game = await _mount(tester, level: _withSecondTiger());
    expect(game.tigers, hasLength(2));
    final [jungle, canopy] = game.tigers;
    expect(canopy.spawnPosition, _centre(game, const GridCoord(1, 6)));
    expect(identical(jungle.brain.navigator, canopy.brain.navigator), isFalse);
    expect(canopy.brain.config.prowlSpeed, closeTo(128, 1e-9));

    // The second Tiger walks its own corridor without entering a wall.
    final kid = game.kid!..enabled = false;
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final half = canopy.collisionSize / 2;
      expect(
        game.tigerWalls.overlaps(
          canopy.position.x,
          canopy.position.y,
          half.x,
          half.y,
        ),
        isFalse,
      );
    }
    expect(canopy.position, isNot(canopy.spawnPosition));

    // It catches the Kid just like the first one.
    kid.position.setFrom(_centre(game, const GridCoord(1, 4)));
    canopy.position.setFrom(kid.position);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.outcome, LevelOutcome.tigerCaughtKid);

    game.retry();
    expect(game.outcome, isNull);
    expect(jungle.position, jungle.spawnPosition);
    expect(canopy.position, canopy.spawnPosition);
    expect(jungle.state, TigerState.prowling);
    expect(canopy.state, TigerState.prowling);
    expect(jungle.enabled && canopy.enabled, isTrue);
    await _unmount(tester);
  });
}
