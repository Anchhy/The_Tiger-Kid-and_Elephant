import 'package:shared_preferences/shared_preferences.dart';

import '../models/player_progress.dart';

/// Reads and updates the device's campaign record through one save queue.
class LevelProgress {
  LevelProgress({
    required Future<({Object? record, Object? legacy})> Function() read,
    required Future<void> Function(String record) write,
  }) : _read = read,
       _write = write;

  factory LevelProgress.local() => _local;

  static final _local = _openPreferences();

  static LevelProgress _openPreferences() {
    const key = 'player_progress';
    const legacyKey = 'highest_completed_level';
    final preferences = SharedPreferencesAsync();
    return LevelProgress(
      read: () async {
        final values = await preferences.getAll(allowList: {key, legacyKey});
        return (record: values[key], legacy: values[legacyKey]);
      },
      write: (record) => preferences.setString(key, record),
    );
  }

  final Future<({Object? record, Object? legacy})> Function() _read;
  final Future<void> Function(String record) _write;
  Future<void>? _pending;

  Future<PlayerProgress> loadProgress() async {
    await _pending;
    return _readProgress();
  }

  Future<void> recordPlayed(String levelId) =>
      _update((progress) => progress.playLevel(levelId));

  Future<void> recordVictory(String levelId, {int? score}) =>
      _update((progress) => progress.completeLevel(levelId, score: score));

  Future<void> _update(PlayerProgress Function(PlayerProgress) change) {
    final save = (_pending ?? Future<void>.value()).then((_) async {
      final previous = await _readProgress();
      final next = change(previous);
      if (identical(next, previous)) return;
      await _write(next.encode());
    });
    // Report each failure to its caller and keep the queue usable for retries.
    _pending = save.then<void>((_) {}, onError: (Object _) {});
    return save;
  }

  Future<PlayerProgress> _readProgress() async {
    final saved = await _read();
    return PlayerProgress.fromStorage(saved.record, saved.legacy);
  }
}
