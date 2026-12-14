import 'package:shared_preferences/shared_preferences.dart';

import '../features/gameplay/config/level_config.dart';

/// Levels are completed in order, so one number records all earned unlocks.
class LevelProgress {
  LevelProgress({required this.read, required this.write});

  factory LevelProgress.local() {
    const key = 'highest_completed_level';
    final preferences = SharedPreferencesAsync();
    return LevelProgress(
      read: () async => (await preferences.getAll(allowList: {key}))[key],
      write: (level) => preferences.setInt(key, level),
    );
  }

  final Future<Object?> Function() read;
  final Future<void> Function(int level) write;
  Future<void>? _pending;

  Future<int> highestCompleted() async {
    await _pending;
    return _readHighestCompleted();
  }

  Future<void> recordVictory(String levelId) async {
    final level = levelIds.indexOf(levelId) + 1;
    if (level == 0) throw ArgumentError.value(levelId, 'levelId');

    final save = (_pending ?? Future<void>.value()).then((_) async {
      final previous = await _readHighestCompleted();
      if (level <= previous) return;
      if (level != previous + 1) {
        throw StateError('A locked level cannot be completed.');
      }
      await write(level);
    });
    // A failed write is reported to its caller, and a later victory can retry.
    _pending = save.then<void>((_) {}, onError: (Object _) {});
    await save;
  }

  Future<int> _readHighestCompleted() async {
    final saved = await read();
    return saved is int && saved >= 0 && saved <= levelIds.length ? saved : 0;
  }
}
