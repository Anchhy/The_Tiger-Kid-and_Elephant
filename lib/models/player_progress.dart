import 'dart:convert';
import 'dart:math';

import '../features/gameplay/config/level_config.dart';

/// Progress through the ordered campaign and the best score from each victory.
class PlayerProgress {
  factory PlayerProgress.fromStorage(
    Object? record,
    Object? legacy, {
    List<String> campaignIds = levelIds,
  }) {
    // The original save stored a count of consecutive completed levels.
    final legacyCount =
        legacy is int && legacy >= 0 && legacy <= campaignIds.length
        ? legacy
        : 0;
    final data = _decode(record);
    final savedLevels = data['completedLevels'];
    final completed = savedLevels is List
        ? savedLevels.toSet()
        : const <Object?>{};
    final prefixLength = campaignIds.takeWhile(completed.contains).length;
    final completedCount = max(prefixLength, legacyCount);

    final savedScores = data['bestScores'];
    final bestScores = <String, int>{};
    if (savedScores is Map) {
      for (final levelId in campaignIds.take(completedCount)) {
        final score = savedScores[levelId];
        if (score is int && score >= 0) bestScores[levelId] = score;
      }
    }

    final savedLastPlayed = data['lastPlayedLevel'];
    final lastPlayed =
        savedLastPlayed is String &&
            campaignIds.take(completedCount + 1).contains(savedLastPlayed)
        ? savedLastPlayed
        : firstLevelId;
    return PlayerProgress._(
      completedCount,
      lastPlayed,
      Map.unmodifiable(bestScores),
      campaignIds,
    );
  }

  const PlayerProgress._(
    this._completedCount,
    this.lastPlayedLevel,
    this.bestScores, [
    this._campaignIds = levelIds,
  ]);

  static const _version = 1;

  // A valid newer record belongs to a newer app and must survive a downgrade.
  static Map<String, dynamic> _decode(Object? record) {
    if (record is! String) return const {};
    try {
      final decoded = jsonDecode(record);
      if (decoded is Map<String, dynamic> && decoded['version'] is int) {
        final version = decoded['version'] as int;
        if (version == _version) return decoded;
        if (version > _version) {
          throw UnsupportedError(
            'Unsupported player progress version $version',
          );
        }
      }
    } on FormatException {
      return const {};
    }
    return const {};
  }

  final int _completedCount;
  final String lastPlayedLevel;
  final Map<String, int> bestScores;
  final List<String> _campaignIds;

  int get highestUnlockedLevel => min(_completedCount + 1, _campaignIds.length);

  List<String> get completedLevels =>
      List.unmodifiable(_campaignIds.take(_completedCount));

  bool isUnlocked(String levelId) {
    final index = _campaignIds.indexOf(levelId);
    return index >= 0 && index < highestUnlockedLevel;
  }

  bool isCompleted(String levelId) {
    final index = _campaignIds.indexOf(levelId);
    return index >= 0 && index < _completedCount;
  }

  PlayerProgress playLevel(String levelId) {
    _requireUnlocked(levelId);
    if (lastPlayedLevel == levelId) return this;
    return PlayerProgress._(_completedCount, levelId, bestScores, _campaignIds);
  }

  PlayerProgress completeLevel(String levelId, {int? score}) {
    final index = _requireUnlocked(levelId);
    if (score != null && score < 0) {
      throw ArgumentError.value(score, 'score', 'Score must be nonnegative');
    }

    final previousBest = bestScores[levelId];
    final improved =
        score != null && (previousBest == null || score > previousBest);
    if (index < _completedCount && !improved) return this;

    return PlayerProgress._(
      max(_completedCount, index + 1),
      lastPlayedLevel,
      improved ? Map.unmodifiable({...bestScores, levelId: score}) : bestScores,
      _campaignIds,
    );
  }

  int _requireUnlocked(String levelId) {
    final index = _campaignIds.indexOf(levelId);
    if (index < 0) throw ArgumentError.value(levelId, 'levelId');
    if (index >= highestUnlockedLevel) {
      throw StateError('Level $levelId is locked.');
    }
    return index;
  }

  String encode() => jsonEncode({
    'version': _version,
    'completedLevels': completedLevels,
    'lastPlayedLevel': lastPlayedLevel,
    'bestScores': bestScores,
  });
}
