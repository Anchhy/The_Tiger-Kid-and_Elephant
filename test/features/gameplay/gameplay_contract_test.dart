// Gameplay freeze (Week 7): these tests lock the gameplay contracts other
// modules and the level files rely on. A change that breaks one is a contract
// change: it needs team agreement and a P0/blocker reason, not a test update.
// See docs/gameplay-freeze.md.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_brain.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_difficulty.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/maze_level_loader.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/gameplay/movement/movement_state.dart';
import 'package:tiger_kid_elephant/features/gameplay/session/gameplay_session.dart';

void main() {
  test('level IDs and their order are fixed', () {
    expect(levelIds, [
      'level_01',
      'level_02',
      'level_03',
      'level_04',
      'level_05',
    ]);
  });

  test('all five campaign levels ship a maze; new mazes add an entry here', () {
    expect(mazeLevelAssets.keys, [
      firstLevelId,
      secondLevelId,
      thirdLevelId,
      fourthLevelId,
      fifthLevelId,
    ]);
  });

  test('level outcomes and session states are fixed', () {
    expect(LevelOutcome.values, [
      LevelOutcome.tigerCaughtKid,
      LevelOutcome.elephantReached,
    ]);
    expect(GameSessionState.values.map((s) => s.name), [
      'playing',
      'won',
      'lost',
    ]);
  });

  test('movement and Tiger tuning defaults are fixed', () {
    final movement = MovementState();
    expect(movement.walkSpeed, 170);
    expect(movement.sprintSpeed, 320);
    const tiger = TigerConfig();
    expect(tiger.prowlSpeed, 80);
    expect(tiger.chaseSpeed, 150);
    expect(tiger.detectionRange, 220);
    expect(tiger.loseRange, 300);
    expect(tiger.loseDelay, 1.0);
    expect(tiger.requireLineOfSight, isTrue);
    expect(TigerDifficulty.fairChaseRatio, 0.95);
  });

  group('maze file format', () {
    const levelKeys = {
      'cols',
      'elephantGoal',
      'initialHintsAvailable',
      'kidSpawn',
      'levelNameEn',
      'levelNameKm',
      'levelNumber',
      'minorBranchRewardCoord',
      'onboardingSteps',
      'puzzleGates',
      'rawAsciiGrid',
      'rows',
      'safeWaitingAlcoves',
      'tigers',
      'tutorialSafeZone',
      'unlockedByDefault',
    };
    const tigerKeys = {
      'chaseSecondsPerTile',
      'patrolWaypoints',
      'proximityAlertRadius',
      'puzzleTimeSpeedMultiplier',
      'secondsPerTile',
      'spawnLocation',
      'tigerId',
    };
    const gateKeys = {
      'distractorTiles',
      'englishMeaning',
      'formedWord',
      'gateId',
      'location',
      'targetTiles',
      'tilesToReveal',
      'transliteration',
      'visualCueAsset',
    };

    for (final MapEntry(key: levelId, value: path) in mazeLevelAssets.entries) {
      test('$levelId uses exactly the frozen keys and round-trips', () {
        final source = File(path).readAsStringSync();
        final json = jsonDecode(source) as Map<String, dynamic>;
        expect(json.keys.toSet(), levelKeys);
        for (final tiger in json['tigers'] as List) {
          final keys = (tiger as Map).keys.toSet();
          // chaseSecondsPerTile is optional: without it the default chase
          // speed applies.
          expect(keys.difference(tigerKeys), isEmpty);
          expect(
            tigerKeys.difference(keys),
            anyOf(isEmpty, {'chaseSecondsPerTile'}),
          );
        }
        for (final gate in json['puzzleGates'] as List) {
          expect((gate as Map).keys.toSet(), gateKeys);
        }
        final level = MazeLevelLoader.parse(source, levelId: levelId);
        expect(level.toJson().keys.toSet(), levelKeys);
        final again = LevelConfig.fromJson(
          jsonDecode(jsonEncode(level.toJson())) as Map<String, dynamic>,
        );
        expect(jsonEncode(again.toJson()), jsonEncode(level.toJson()));
      });
    }

    test('every shipped Tiger pauses fully during puzzles', () {
      // puzzleTimeSpeedMultiplier is read but not implemented (the engine
      // pauses while a puzzle is open). A non-zero value would promise a
      // mechanic the frozen game does not have.
      for (final path in mazeLevelAssets.values) {
        final json = jsonDecode(File(path).readAsStringSync()) as Map;
        for (final tiger in json['tigers'] as List) {
          expect((tiger as Map)['puzzleTimeSpeedMultiplier'], 0, reason: path);
        }
      }
    });
  });
}
