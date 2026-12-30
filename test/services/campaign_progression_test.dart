import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';

/// Week 7: the full Level 1-5 campaign and its edge cases, end to end through
/// the saved record.
void main() {
  Object? stored;
  var writes = 0;

  setUp(() {
    stored = null;
    writes = 0;
  });

  LevelProgress open() => LevelProgress(
    read: () async => (record: stored, legacy: null),
    write: (record) async {
      writes++;
      stored = record;
    },
  );

  test('each win unlocks exactly the next level, up to Level 5', () async {
    for (final (index, levelId) in levelIds.indexed) {
      final before = await open().loadProgress();
      expect(before.isUnlocked(levelId), isTrue, reason: levelId);
      if (index + 1 < levelIds.length) {
        expect(before.isUnlocked(levelIds[index + 1]), isFalse);
      }
      await open().recordVictory(levelId, score: 100 + index);
      final after = await open().loadProgress();
      expect(after.completedLevels, levelIds.take(index + 1));
      expect(after.highestUnlockedLevel, (index + 2).clamp(1, 5));
    }
    expect(writes, levelIds.length);
  });

  test('winning Level 5 ends the campaign without a sixth level', () async {
    for (final levelId in levelIds) {
      await open().recordVictory(levelId, score: 300);
    }
    final done = await open().loadProgress();
    expect(done.completedLevels, levelIds);
    expect(done.highestUnlockedLevel, levelIds.length);
    expect(levelIds.every(done.isUnlocked), isTrue);
    expect(levelIds.every(done.isCompleted), isTrue);
    expect(done.isUnlocked('level_06'), isFalse);
  });

  test('replaying Level 5 only saves a better score', () async {
    for (final levelId in levelIds) {
      await open().recordVictory(levelId, score: 300);
    }
    final saved = writes;
    await open().recordVictory(fifthLevelId, score: 250);
    await open().recordVictory(fifthLevelId);
    expect(writes, saved, reason: 'a worse or missing score changes nothing');
    await open().recordVictory(fifthLevelId, score: 420);
    expect(writes, saved + 1);
    final best = await open().loadProgress();
    expect(best.bestScores[fifthLevelId], 420);
    expect(best.highestUnlockedLevel, levelIds.length);
  });

  test('a win on a locked level is refused and saves nothing', () async {
    await expectLater(
      open().recordVictory(fifthLevelId, score: 999),
      throwsStateError,
    );
    await expectLater(open().recordPlayed(thirdLevelId), throwsStateError);
    expect(writes, 0);
    final fresh = await open().loadProgress();
    expect(fresh.highestUnlockedLevel, 1);
    expect(fresh.bestScores, isEmpty);
    // Progress still saves normally afterwards.
    await open().recordVictory(firstLevelId, score: 10);
    expect((await open().loadProgress()).highestUnlockedLevel, 2);
  });
}
