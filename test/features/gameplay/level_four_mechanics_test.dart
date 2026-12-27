import 'package:flame/game.dart';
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

final _temple = testLevel(fourthLevelId);

var _puzzleRound = 0;

/// Every gate puzzle is answered correctly.
Future<PuzzleCompletionEvent?> _solve(PuzzleRequest request) async =>
    PuzzleCompletionEvent(
      levelId: request.levelId,
      puzzleId: 'temple-${_puzzleRound++}',
      puzzleType: request.puzzleType,
      difficulty: request.difficulty,
      vocabularyId: request.configuration.targetVocabularyId ?? 'fruit',
      isCompleted: true,
      isCorrect: true,
      attempts: 1,
      hintsUsed: 0,
      score: 100,
    );

Future<VillageTrailGame> _mount(WidgetTester tester) async {
  await loadMazeSprites(tester);
  final game = VillageTrailGame(levelId: fourthLevelId, requestPuzzle: _solve);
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

void main() {
  testWidgets('Ancient Temple is built from its maze file', (tester) async {
    final game = await _mount(tester);
    expect(game.level.levelNameEn, 'Ancient Temple');
    expect(game.theme, LevelTheme.temple);
    expect(game.skin, isNull);
    expect(game.kid!.position, _centre(game, _temple.kidSpawn));
    expect(game.tigers, hasLength(2));
    expect(
      game.tigers[0].spawnPosition,
      _centre(game, _temple.tigers[0].spawnLocation),
    );
    expect(
      game.tigers[1].spawnPosition,
      _centre(game, _temple.tigers[1].spawnLocation),
    );
    expect(game.elephantGoal!.position, _centre(game, _temple.elephantGoal));
    expect(_temple.puzzleGates, hasLength(3));
    await _unmount(tester);
  });

  testWidgets('both Temple Tigers have 3-tile sight and stay escapable', (
    tester,
  ) async {
    final game = await _mount(tester);
    for (final tiger in game.tigers) {
      final config = tiger.brain.config;
      expect(config.detectionRange, 3 * 128);
      expect(config.loseRange, 4 * 128);
      expect(config.prowlSpeed, closeTo(128 / 0.8, 1e-9));
      expect(config.chaseSpeed, lessThan(game.movement.walkSpeed));
      expect(config.chaseSpeed, greaterThan(config.prowlSpeed));
    }
    await _unmount(tester);
  });

  testWidgets('safe cells are open to the Kid and closed to both Tigers', (
    tester,
  ) async {
    final game = await _mount(tester);
    for (final cell in _temple.safeCells) {
      final centre = _centre(game, cell);
      expect(game.walls.overlaps(centre.x, centre.y, 1, 1), isFalse);
      expect(game.tigerWalls.overlaps(centre.x, centre.y, 1, 1), isTrue);
      expect(game.isSafePosition(centre), isTrue);
    }
    await _unmount(tester);
  });

  testWidgets('the three gates open the temple path in order, then win', (
    tester,
  ) async {
    final game = await _mount(tester);
    final kid = game.kid!;
    for (final tiger in game.tigers) {
      tiger.enabled = false;
    }
    bool blocked(GridCoord cell) {
      final c = _centre(game, cell);
      return game.walls.overlaps(c.x, c.y, 1, 1);
    }

    for (final gate in _temple.puzzleGates) {
      expect(gate.tilesToReveal.every(blocked), isTrue, reason: gate.gateId);
    }
    for (var i = 0; i < _temple.puzzleGates.length; i++) {
      final gate = _temple.puzzleGates[i];
      kid.position.setFrom(_centre(game, _temple.kidSpawn));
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

  testWidgets('both Tigers patrol cleanly, catch the Kid, and reset on retry', (
    tester,
  ) async {
    final game = await _mount(tester);
    final [courtyard, sanctum] = game.tigers;
    expect(
      identical(courtyard.brain.navigator, sanctum.brain.navigator),
      isFalse,
    );

    final kid = game.kid!..enabled = false;
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      for (final tiger in game.tigers) {
        final half = tiger.collisionSize / 2;
        expect(
          game.tigerWalls.overlaps(
            tiger.position.x,
            tiger.position.y,
            half.x,
            half.y,
          ),
          isFalse,
        );
      }
    }
    expect(courtyard.position, isNot(courtyard.spawnPosition));
    expect(sanctum.position, isNot(sanctum.spawnPosition));

    // Sanctum Tiger catches the Kid inside the lower sanctum.
    kid.position.setFrom(_centre(game, const GridCoord(6, 4)));
    sanctum.position.setFrom(kid.position);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.outcome, LevelOutcome.tigerCaughtKid);

    game.retry();
    expect(game.outcome, isNull);
    expect(courtyard.position, courtyard.spawnPosition);
    expect(sanctum.position, sanctum.spawnPosition);
    expect(courtyard.state, TigerState.prowling);
    expect(sanctum.state, TigerState.prowling);
    expect(courtyard.enabled && sanctum.enabled, isTrue);
    await _unmount(tester);
  });
}
