import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_brain.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/maze_level_loader.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/gameplay/session/gameplay_session.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/integration/puzzle_completion_event.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/integration/puzzle_request.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/models/puzzle_enums.dart';

import 'maze_test_assets.dart';

/// A test-only Level 5-style maze built from existing mechanics: five gates
/// along a serpentine trail and two Tigers on separate patrol loops. It is
/// not shipped; M1 owns the real Level 5 maze.
LevelConfig _levelFiveStyle() {
  final json = testLevel(thirdLevelId).toJson();
  Map<String, dynamic> cell(int row, int col) => {'row': row, 'col': col};
  final template = Map<String, dynamic>.of(
    (json['puzzleGates'] as List).first as Map<String, dynamic>,
  );
  Map<String, dynamic> gate(String id, (int, int) at, (int, int) reveal) =>
      Map<String, dynamic>.of(template)
        ..['gateId'] = id
        ..['location'] = cell(at.$1, at.$2)
        ..['tilesToReveal'] = [cell(reveal.$1, reveal.$2)];
  final tiger = Map<String, dynamic>.of(
    (json['tigers'] as List).first as Map<String, dynamic>,
  );
  return LevelConfig.fromJson({
    ...json,
    'levelNumber': 5,
    'levelNameEn': 'Level 5 fixture',
    'rawAsciiGrid': [
      for (final row in const [
        '#########',
        '#K..1...#',
        '#######.#',
        '#.3...2.#',
        '#.#######',
        '#..4....#',
        '#######5#',
        '#E..T...#',
        '#########',
      ])
        [for (final c in row.split('')) '12345'.contains(c) ? 'G$c' : c],
    ],
    'kidSpawn': cell(1, 1),
    'elephantGoal': cell(7, 1),
    'tutorialSafeZone': [cell(1, 1), cell(1, 2)],
    'safeWaitingAlcoves': <Object>[],
    'minorBranchRewardCoord': cell(1, 7),
    'puzzleGates': [
      gate('G1', (1, 4), (1, 5)),
      gate('G2', (3, 6), (3, 5)),
      gate('G3', (3, 2), (3, 1)),
      gate('G4', (5, 3), (5, 4)),
      gate('G5', (6, 7), (7, 7)),
    ],
    'tigers': [
      {
        ...tiger,
        'tigerId': 'T5_LOWER',
        'spawnLocation': cell(7, 4),
        'patrolWaypoints': [cell(7, 6), cell(7, 2)],
      },
      {
        ...tiger,
        'tigerId': 'T5_MIDDLE',
        'spawnLocation': cell(5, 6),
        'patrolWaypoints': [cell(5, 5), cell(5, 7)],
      },
    ],
  });
}

/// Answers every puzzle with [passed] and records the requests it was given.
class _Puzzles {
  bool passed = true;
  final requests = <PuzzleRequest>[];
  Completer<void>? hold;
  var _round = 0;

  Future<PuzzleCompletionEvent?> call(PuzzleRequest request) async {
    requests.add(request);
    if (hold case final gate?) await gate.future;
    return PuzzleCompletionEvent(
      levelId: request.levelId,
      puzzleId: 'round-${_round++}',
      puzzleType: request.puzzleType,
      difficulty: request.difficulty,
      vocabularyId: request.configuration.targetVocabularyId ?? 'any',
      isCompleted: true,
      isCorrect: passed,
      attempts: 1,
      hintsUsed: 0,
      score: 100,
    );
  }
}

Future<VillageTrailGame> _mount(
  WidgetTester tester,
  String levelId,
  _Puzzles puzzles, {
  LevelConfig? level,
}) async {
  await loadMazeSprites(tester);
  final game = VillageTrailGame(
    levelId: levelId,
    level: level,
    requestPuzzle: puzzles.call,
  );
  await tester.pumpWidget(MaterialApp(home: GameWidget(game: game)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  return game;
}

Future<void> _frame(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 16));

Vector2 _centre(VillageTrailGame game, GridCoord cell) {
  final tile = game.size.x / game.level.cols;
  return Vector2((cell.col + 0.5) * tile, (cell.row + 0.5) * tile);
}

bool _blocked(VillageTrailGame game, GridCoord cell) {
  final c = _centre(game, cell);
  return game.walls.overlaps(c.x, c.y, 1, 1);
}

void _holdTigers(VillageTrailGame game) {
  for (final tiger in game.tigers) {
    tiger
      ..enabled = false
      ..position.setFrom(tiger.spawnPosition!);
  }
}

/// Steps off the gate, then onto it, so the gate opens its puzzle.
Future<void> _visit(
  WidgetTester tester,
  VillageTrailGame game,
  KhmerPuzzleGateConfig gate,
) async {
  final kid = game.kid!;
  kid.position.setFrom(_centre(game, game.level.kidSpawn));
  await _frame(tester);
  kid.position.setFrom(_centre(game, gate.location));
  await _frame(tester);
  await _frame(tester);
  _holdTigers(game);
}

/// Solves every gate in order, checking the HUD values and the locked trail
/// after each one, then walks onto the Elephant.
Future<void> _winByGates(WidgetTester tester, VillageTrailGame game) async {
  final gates = game.level.puzzleGates;
  for (var i = 0; i < gates.length; i++) {
    expect(gates[i].tilesToReveal.every((c) => _blocked(game, c)), isTrue);
    // The Elephant does not count until the last gate is open.
    game.kid!.position.setFrom(game.elephantGoal!.position);
    await _frame(tester);
    expect(game.outcome, isNull, reason: 'won with ${gates[i].gateId} shut');
    await _visit(tester, game, gates[i]);
    expect(game.clearedGates.value, i + 1, reason: gates[i].gateId);
    expect(game.puzzleScore.value, 100 * (i + 1));
    expect(gates[i].tilesToReveal.any((c) => _blocked(game, c)), isFalse);
  }
  game.kid!.position.setFrom(game.elephantGoal!.position);
  await _frame(tester);
}

Future<void> _unmount(WidgetTester tester) =>
    tester.pumpWidget(const SizedBox.shrink());

void main() {
  test('the rules below cover every shipped maze', () {
    expect(mazeLevelAssets.keys, levelIds);
  });

  group('every shipped level', () {
    for (final levelId in mazeLevelAssets.keys) {
      testWidgets('$levelId: won only through every gate, then frozen', (
        tester,
      ) async {
        final game = await _mount(tester, levelId, _Puzzles());
        _holdTigers(game);
        await _winByGates(tester, game);
        expect(game.outcome, LevelOutcome.elephantReached);
        expect(game.sessionState, GameSessionState.won);
        expect(game.remainingLives, 1);
        expect(game.kid!.enabled, isFalse);
        expect(game.tigers.every((t) => !t.enabled), isTrue);
        // A Tiger touching the Kid after the win changes nothing.
        game.tigers.first.position.setFrom(game.kid!.position);
        await _frame(tester);
        expect(game.outcome, LevelOutcome.elephantReached);
        await _unmount(tester);
      });

      testWidgets('$levelId: each Tiger catches, then retry restores a clean '
          'attempt', (tester) async {
        final puzzles = _Puzzles();
        final game = await _mount(tester, levelId, puzzles);
        final first = game.level.puzzleGates.first;
        final kid = game.kid!;
        final open = _centre(game, first.tilesToReveal.first);
        expect(game.isSafePosition(open), isFalse);

        for (final (index, catcher) in game.tigers.indexed) {
          await _visit(tester, game, first);
          expect(game.clearedGates.value, 1);

          kid.position.setFrom(open);
          catcher
            ..enabled = true
            ..position.setFrom(kid.position);
          await _frame(tester);
          expect(game.outcome, LevelOutcome.tigerCaughtKid);
          expect(game.sessionState, GameSessionState.lost);
          expect(game.remainingLives, 0);
          expect(kid.enabled, isFalse);
          expect(game.tigers.every((t) => !t.enabled), isTrue);

          game.retry();
          await _frame(tester);
          expect(game.outcome, isNull);
          expect(game.attempt, index + 2);
          expect(game.remainingLives, 1);
          expect(game.clearedGates.value, 0);
          expect(game.puzzleScore.value, 0);
          expect(first.tilesToReveal.every((c) => _blocked(game, c)), isTrue);
          expect(kid.enabled, isTrue);
          expect(kid.position, kid.spawnPosition);
          for (final tiger in game.tigers) {
            expect(tiger.enabled, isTrue);
            expect(tiger.state, TigerState.prowling);
          }
        }
        // The retried attempt can still be won.
        _holdTigers(game);
        await _winByGates(tester, game);
        expect(game.outcome, LevelOutcome.elephantReached);
        await _unmount(tester);
      });
    }
  });

  group('gate edge cases', () {
    testWidgets('a wrong answer keeps the gate shut and scores nothing', (
      tester,
    ) async {
      final puzzles = _Puzzles()..passed = false;
      final game = await _mount(tester, secondLevelId, puzzles);
      final gate = game.level.puzzleGates.first;
      await _visit(tester, game, gate);
      expect(puzzles.requests, hasLength(1));
      expect(game.clearedGates.value, 0);
      expect(game.puzzleScore.value, 0);
      expect(gate.tilesToReveal.every((c) => _blocked(game, c)), isTrue);
      // Standing on the gate does not reopen the puzzle every frame.
      await _frame(tester);
      expect(puzzles.requests, hasLength(1));
      await _unmount(tester);
    });

    testWidgets('a Tiger cannot catch the Kid while a puzzle is opening', (
      tester,
    ) async {
      final puzzles = _Puzzles()..hold = Completer<void>();
      final game = await _mount(tester, secondLevelId, puzzles);
      final gate = game.level.puzzleGates.first;
      await _visit(tester, game, gate);
      final tiger = game.tigers.first
        ..enabled = true
        ..position.setFrom(game.kid!.position);
      final kidAt = game.kid!.position.clone();
      await _frame(tester);
      expect(game.outcome, isNull);
      expect(tiger.position, kidAt, reason: 'the scene is frozen');

      puzzles.hold!.complete();
      await _frame(tester);
      expect(game.clearedGates.value, 1);
      await _unmount(tester);
    });

    testWidgets('a puzzle finished after a retry does not open its gate', (
      tester,
    ) async {
      final puzzles = _Puzzles()..hold = Completer<void>();
      final game = await _mount(tester, secondLevelId, puzzles);
      final gate = game.level.puzzleGates.first;
      await _visit(tester, game, gate);
      game.retry();
      puzzles.hold!.complete();
      await _frame(tester);
      await _frame(tester);
      expect(game.clearedGates.value, 0);
      expect(game.puzzleScore.value, 0);
      expect(gate.tilesToReveal.every((c) => _blocked(game, c)), isTrue);
      await _unmount(tester);
    });

    testWidgets('curated gate questions still come from the puzzle module', (
      tester,
    ) async {
      final puzzles = _Puzzles();
      final game = await _mount(tester, thirdLevelId, puzzles);
      _holdTigers(game);
      await _visit(tester, game, game.level.puzzleGates.first);
      expect(
        puzzles.requests.single.configuration.targetVocabularyId,
        'mountain',
      );
      expect(puzzles.requests.single.difficulty, PuzzleDifficulty.medium);
      await _unmount(tester);
    });
  });

  group('Level 5-style level (test fixture)', () {
    final fixture = _levelFiveStyle();

    test('is a valid maze with five gates and two Tigers', () {
      expect(fixture.validateMaze, returnsNormally);
      expect(fixture.puzzleGates, hasLength(5));
      expect(fixture.tigers, hasLength(2));
    });

    testWidgets('gates without curated questions use the level profile', (
      tester,
    ) async {
      final puzzles = _Puzzles();
      final game = await _mount(tester, 'level_05', puzzles, level: fixture);
      expect(game.tigers, hasLength(2));
      _holdTigers(game);
      await _visit(tester, game, fixture.puzzleGates.first);
      final request = puzzles.requests.single;
      expect(request.levelId, 'level_05');
      expect(request.difficulty, PuzzleDifficulty.hard);
      expect(request.puzzleType, PuzzleType.syllableOrdering);
      await _unmount(tester);
    });

    testWidgets('is won through all five gates', (tester) async {
      final game = await _mount(tester, 'level_05', _Puzzles(), level: fixture);
      _holdTigers(game);
      await _winByGates(tester, game);
      expect(game.outcome, LevelOutcome.elephantReached);
      await _unmount(tester);
    });

    testWidgets('either Tiger catches the Kid, and retry resets both', (
      tester,
    ) async {
      final game = await _mount(tester, 'level_05', _Puzzles(), level: fixture);
      for (final catcher in [0, 1]) {
        final kid = game.kid!;
        kid.position.setFrom(_centre(game, const GridCoord(5, 2)));
        _holdTigers(game);
        game.tigers[catcher].position.setFrom(kid.position);
        await _frame(tester);
        expect(game.outcome, LevelOutcome.tigerCaughtKid, reason: '$catcher');
        game.retry();
        await _frame(tester);
        expect(game.outcome, isNull);
        for (final tiger in game.tigers) {
          expect(tiger.state, TigerState.prowling);
        }
      }
      await _unmount(tester);
    });
  });
}
