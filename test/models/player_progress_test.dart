import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/models/player_progress.dart';

void main() {
  final fresh = PlayerProgress.fromStorage(null, null);

  test('fresh progress unlocks only Level 1', () {
    expect(fresh.highestUnlockedLevel, 1);
    expect(fresh.completedLevels, isEmpty);
    expect(fresh.bestScores, isEmpty);
    expect(fresh.lastPlayedLevel, firstLevelId);
    expect(levelIds.where(fresh.isUnlocked), [firstLevelId]);
  });

  test('each completion unlocks only the next level through Level 5', () {
    var progress = fresh;
    for (var index = 0; index < levelIds.length; index++) {
      expect(progress.isUnlocked(levelIds[index]), isTrue);
      progress = progress.completeLevel(levelIds[index]);
      expect(progress.isCompleted(levelIds[index]), isTrue);
      expect(progress.completedLevels, levelIds.take(index + 1));
      expect(levelIds.where(progress.isUnlocked), levelIds.take(index + 2));
    }
    expect(progress.highestUnlockedLevel, 5);
    expect(progress.isUnlocked('level_06'), isFalse);
  });

  test('replays preserve completions and record only improved scores', () {
    final first = fresh.completeLevel(firstLevelId, score: 60);
    final second = first.playLevel('level_02').completeLevel('level_02');
    expect(second.completeLevel(firstLevelId, score: 30), same(second));
    expect(second.completeLevel(firstLevelId, score: 60), same(second));
    expect(second.completeLevel('level_02'), same(second));

    final replay = second.playLevel(firstLevelId);
    final improved = replay.completeLevel(firstLevelId, score: 80);
    expect(improved.bestScores, {firstLevelId: 80});
    expect(improved.lastPlayedLevel, firstLevelId);
    expect(improved.completedLevels, [firstLevelId, 'level_02']);
    expect(improved.highestUnlockedLevel, 3);
  });

  test('rejects unknown and locked levels and invalid scores', () {
    expect(() => fresh.completeLevel('level_06'), throwsArgumentError);
    expect(() => fresh.playLevel('invalid'), throwsArgumentError);
    expect(() => fresh.completeLevel('level_02'), throwsStateError);
    expect(() => fresh.playLevel('level_02'), throwsStateError);
    expect(
      () => fresh.completeLevel(firstLevelId, score: -1),
      throwsArgumentError,
    );
    expect(fresh.isCompleted('level_06'), isFalse);
    expect(fresh.completedLevels, isEmpty);
  });
}
