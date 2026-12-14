import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';

void main() {
  Object? saved;
  var writes = 0;

  setUp(() {
    saved = null;
    writes = 0;
  });

  LevelProgress openProgress() => LevelProgress(
    read: () async => saved,
    write: (level) async {
      writes++;
      saved = level;
    },
  );

  test('missing or invalid progress starts at Level 1', () async {
    for (final invalid in [null, -1, 6, '3', true]) {
      saved = invalid;
      expect(await openProgress().highestCompleted(), 0);
    }
    expect(writes, 0);
  });

  test(
    'victory persists across reopen and duplicate events write once',
    () async {
      final progress = openProgress();
      await Future.wait([
        progress.recordVictory(firstLevelId),
        progress.recordVictory(firstLevelId),
      ]);
      final reopened = openProgress();
      expect(await reopened.highestCompleted(), 1);
      await reopened.recordVictory(firstLevelId);
      expect(writes, 1);
      expect(saved, 1);
    },
  );

  test('levels unlock in order and Level 5 is the final level', () async {
    final progress = openProgress();
    await expectLater(progress.recordVictory('level_02'), throwsStateError);
    await expectLater(progress.recordVictory('level_06'), throwsArgumentError);
    for (var index = 0; index < levelIds.length; index++) {
      await progress.recordVictory(levelIds[index]);
      expect(await progress.highestCompleted(), index + 1);
    }
    expect(await openProgress().highestCompleted(), 5);
    await progress.recordVictory(firstLevelId);
    await progress.recordVictory('level_05');
    expect(writes, 5);
  });

  test('a failed write leaves progress intact and a retry can save', () async {
    final progress = LevelProgress(
      read: () async => saved,
      write: (level) async {
        if (writes++ == 0) throw StateError('Storage unavailable');
        saved = level;
      },
    );
    await expectLater(progress.recordVictory(firstLevelId), throwsStateError);
    expect(await progress.highestCompleted(), 0);
    await progress.recordVictory(firstLevelId);
    expect(await progress.highestCompleted(), 1);
  });
}
