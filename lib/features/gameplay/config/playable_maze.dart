import '../../khmer_puzzle/integration/puzzle_request.dart';
import '../../khmer_puzzle/models/puzzle_enums.dart';
import '../../khmer_puzzle/services/puzzle_difficulty_service.dart';
import 'level_config.dart';

/// The maze and exact checkpoint requests used by every attempt on one route.
class PlayableMaze {
  PlayableMaze._(this.id, this.level, this.requests);

  final String id;
  final LevelConfig level;
  final Map<String, PuzzleRequest> requests;

  factory PlayableMaze(
    String id,
    LevelConfig level, {
    PuzzleDifficultyService puzzles = const PuzzleDifficultyService(),
    bool allowProfileFallback = false,
  }) {
    if (!levelIds.contains(id) ||
        levelIds.indexOf(id) + 1 != level.levelNumber) {
      throw FormatException(
        'Level number ${level.levelNumber} does not match $id',
      );
    }
    level.validateMaze();

    // Village Trail uses the original category matching rounds. All other
    // levels need an explicit assignment for every gate, unless a direct
    // fixture game opts into profile fallback.
    const lessons = {'G1': 'family', 'G2': 'food', 'G3': 'animals'};
    final requests = <String, PuzzleRequest>{};
    for (final gate in level.puzzleGates) {
      final key = gate.gateId;
      final request = id == firstLevelId && lessons.containsKey(key)
          ? PuzzleRequest(
              levelId: id,
              puzzleType: PuzzleType.wordMatching,
              difficulty: PuzzleDifficulty.easy,
              category: lessons[key],
            )
          : (puzzles.buildRequestForCheckpoint(levelId: id, gateId: key) ??
                (allowProfileFallback
                    ? puzzles.buildRequestForLevel(levelId: id)
                    : null));
      if (request == null || request.levelId != id) {
        throw FormatException('Missing or mismatched puzzle for $id/$key');
      }
      request.validate();
      requests[key] = request;
    }
    return PlayableMaze._(id, level, Map.unmodifiable(requests));
  }
}
