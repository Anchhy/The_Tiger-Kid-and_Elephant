import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';

void main() {
  Object? stored;
  Object? legacy;
  var writes = 0;

  setUp(() {
    stored = null;
    legacy = null;
    writes = 0;
  });

  Future<({Object? record, Object? legacy})> read() async =>
      (record: stored, legacy: legacy);

  Future<void> write(String record) async {
    writes++;
    stored = record;
  }

  LevelProgress openProgress() => LevelProgress(read: read, write: write);

  test(
    'missing or corrupt progress starts at Level 1 without writing',
    () async {
      for (final invalid in [null, -1, 6, '3', true, '{', '{"version":"1"}']) {
        stored = invalid;
        legacy = invalid;
        final progress = await openProgress().loadProgress();
        expect(progress.highestUnlockedLevel, 1);
        expect(progress.completedLevels, isEmpty);
      }
      expect(writes, 0);
    },
  );

  test('complete records survive repository reinitialization', () async {
    final progress = openProgress();
    await progress.recordVictory(firstLevelId, score: 420);
    await progress.recordPlayed('level_02');
    final reopened = await openProgress().loadProgress();
    expect(reopened.completedLevels, [firstLevelId]);
    expect(reopened.highestUnlockedLevel, 2);
    expect(reopened.lastPlayedLevel, 'level_02');
    expect(reopened.bestScores, {firstLevelId: 420});
    expect(writes, 2);
  });

  test(
    'preserves legacy completions when writing the versioned record',
    () async {
      stored = '{broken';
      legacy = 2;
      final progress = openProgress();
      final migrated = await progress.loadProgress();
      expect(migrated.completedLevels, [firstLevelId, 'level_02']);
      expect(migrated.highestUnlockedLevel, 3);
      expect(writes, 0);
      await progress.recordVictory('level_03', score: 170);
      expect(legacy, 2);

      // The new record includes the entire migrated history.
      legacy = null;
      final reopened = await openProgress().loadProgress();
      expect(reopened.completedLevels, [firstLevelId, 'level_02', 'level_03']);
      expect(reopened.bestScores, {'level_03': 170});
    },
  );

  test('validates stored IDs, gaps, last played and scores', () async {
    stored = '''
      {
        "version": 1,
        "highestUnlockedLevel": 99,
        "completedLevels": ["level_01", "level_01", "level_03", "level_06", 2],
        "lastPlayedLevel": "level_05",
        "bestScores": {"level_01": 25, "level_02": 30, "level_03": "50"}
      }
      ''';
    final progress = await openProgress().loadProgress();
    expect(progress.completedLevels, [firstLevelId]);
    expect(progress.highestUnlockedLevel, 2);
    expect(progress.lastPlayedLevel, firstLevelId);
    expect(progress.bestScores, {firstLevelId: 25});

    stored = '''
      {
        "version": 1,
        "completedLevels": ["level_01", "level_02"],
        "bestScores": {"level_01": -1, "level_02": 2.5}
      }
      ''';
    expect((await openProgress().loadProgress()).bestScores, isEmpty);
    expect(writes, 0);
  });

  test('an unsupported newer record is preserved', () async {
    const newer = '{"version":2,"completedLevels":["level_01"]}';
    stored = newer;
    final progress = openProgress();
    await expectLater(progress.loadProgress(), throwsUnsupportedError);
    await expectLater(
      progress.recordVictory(firstLevelId),
      throwsUnsupportedError,
    );
    expect(stored, newer);
    expect(writes, 0);
  });

  test('concurrent writes retain both wins and wait for storage', () async {
    final writeStarted = Completer<void>();
    final releaseWrite = Completer<void>();
    final progress = LevelProgress(
      read: read,
      write: (record) async {
        if (!writeStarted.isCompleted) {
          writeStarted.complete();
          await releaseWrite.future;
        }
        await write(record);
      },
    );
    final firstWin = progress.recordVictory(firstLevelId, score: 28);
    final duplicate = progress.recordVictory(firstLevelId, score: 28);
    final playNext = progress.recordPlayed('level_02');
    final secondWin = progress.recordVictory('level_02', score: 60);
    final loaded = progress.loadProgress();
    await writeStarted.future;
    expect(stored, isNull);
    releaseWrite.complete();

    await Future.wait([firstWin, duplicate, playNext, secondWin]);
    final saved = await loaded;
    expect(writes, 3);
    expect(saved.completedLevels, [firstLevelId, 'level_02']);
    expect(saved.lastPlayedLevel, 'level_02');
    expect(saved.bestScores, {firstLevelId: 28, 'level_02': 60});
  });

  test(
    'duplicate victories unlock exactly one level per save across reloads',
    () async {
      legacy = 1;
      for (final id in [secondLevelId, thirdLevelId, fourthLevelId]) {
        final progress = openProgress();
        final number = levelIds.indexOf(id) + 1;
        await Future.wait([
          progress.recordVictory(id, score: 480),
          progress.recordVictory(id, score: 480),
        ]);
        legacy = null;
        final saved = await openProgress().loadProgress();
        expect(saved.completedLevels, levelIds.take(number));
        expect(saved.highestUnlockedLevel, number + 1);
        expect(saved.bestScores[id], 480);
        expect(writes, number - 1);
      }
    },
  );

  test('a failed write keeps prior progress and permits retry', () async {
    legacy = 1;
    var shouldFail = true;
    final progress = LevelProgress(
      read: read,
      write: (record) async {
        if (shouldFail) throw StateError('Storage unavailable');
        await write(record);
      },
    );
    await expectLater(progress.recordVictory('level_02'), throwsStateError);
    expect((await progress.loadProgress()).completedLevels, [firstLevelId]);
    expect(stored, isNull);

    shouldFail = false;
    await progress.recordVictory('level_02');
    expect((await progress.loadProgress()).highestUnlockedLevel, 3);
  });
}
