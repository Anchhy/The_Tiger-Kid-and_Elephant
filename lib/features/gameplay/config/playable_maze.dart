import '../../khmer_puzzle/integration/puzzle_assignment.dart';
import '../../khmer_puzzle/integration/puzzle_request.dart';
import '../../khmer_puzzle/models/puzzle_enums.dart';
import '../../khmer_puzzle/services/puzzle_difficulty_service.dart';
import '../../level_updates/models/level_package.dart';
import 'level_config.dart';

/// The maze and exact checkpoint requests used by every attempt on one route.
class PlayableMaze {
  PlayableMaze._(this.id, this.level, this.requests, {this.package});

  final String id;
  final LevelConfig level;
  final Map<String, PuzzleRequest> requests;

  /// Optional versioned OTA package when loaded from [LocalLevelCache] or Admin preview.
  final LevelPackage? package;

  factory PlayableMaze(
    String id,
    LevelConfig level, {
    PuzzleDifficultyService puzzles = const PuzzleDifficultyService(),
    List<PuzzleAssignment>? gateAssignments,
    LevelPackage? package,
    bool allowProfileFallback = false,
  }) {
    final idMatch = RegExp(r'^level_([0-9]{2,3})$').firstMatch(id);
    final expectedNumber = idMatch != null
        ? int.parse(idMatch.group(1)!)
        : (levelIds.contains(id) ? levelIds.indexOf(id) + 1 : -1);
    if (expectedNumber < 1 || expectedNumber != level.levelNumber) {
      throw FormatException(
        'Level number ${level.levelNumber} does not match $id',
      );
    }
    level.validateMaze();

    final explicitByGate = gateAssignments == null
        ? null
        : <String, PuzzleAssignment>{
            for (final assignment in gateAssignments)
              assignment.gateId: assignment,
          };

    // Village Trail uses the original category matching rounds unless an
    // explicit OTA LevelPackage overrides its gate assignments.
    const lessons = {'G1': 'family', 'G2': 'food', 'G3': 'animals'};
    final requests = <String, PuzzleRequest>{};
    for (final gate in level.puzzleGates) {
      final key = gate.gateId;
      final PuzzleRequest? request;
      if (explicitByGate != null) {
        request = explicitByGate[key]?.toRequest();
      } else if (id == firstLevelId && lessons.containsKey(key)) {
        request = PuzzleRequest(
          levelId: id,
          puzzleType: PuzzleType.wordMatching,
          difficulty: PuzzleDifficulty.easy,
          category: lessons[key],
        );
      } else {
        request =
            puzzles.buildRequestForCheckpoint(levelId: id, gateId: key) ??
            (allowProfileFallback
                ? puzzles.buildRequestForLevel(levelId: id)
                : null);
      }
      if (request == null || request.levelId != id) {
        throw FormatException('Missing or mismatched puzzle for $id/$key');
      }
      request.validate();
      requests[key] = request;
    }
    return PlayableMaze._(
      id,
      level,
      Map.unmodifiable(requests),
      package: package,
    );
  }
}
