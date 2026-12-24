import '../models/puzzle_enums.dart';
import 'puzzle_request.dart';

/// Engine configuration for one gate. Only the generated prompt is for display.
final class PuzzleAssignment {
  const PuzzleAssignment({
    required this.levelId,
    required this.gateId,
    required this.order,
    required this.puzzleType,
    required this.difficulty,
    required this.category,
    this.targetVocabularyId,
  }) : assert(order > 0),
       assert(
         puzzleType == PuzzleType.wordMatching || targetVocabularyId != null,
       );

  final String levelId;
  final String gateId;

  /// One-based position along the route, independent of the gate's name.
  final int order;
  final PuzzleType puzzleType;
  final PuzzleDifficulty difficulty;
  final String category;
  final String? targetVocabularyId;

  PuzzleRequest toRequest() => PuzzleRequest(
    levelId: levelId,
    puzzleType: puzzleType,
    difficulty: difficulty,
    category: category,
    configuration: PuzzleRequestConfig(
      targetVocabularyId: puzzleType == PuzzleType.wordMatching
          ? null
          : targetVocabularyId,
      onlyVerifiedSpelling: true,
      onlyVerifiedMeaning: true,
      requireVerifiedSyllables: true,
      requireImage: puzzleType == PuzzleType.pictureMatching,
    ),
  );

  Map<String, dynamic> toJson() => {
    'levelId': levelId,
    'gateId': gateId,
    'order': order,
    'puzzleType': puzzleType.name,
    'difficulty': difficulty.name,
    'category': category,
    if (targetVocabularyId != null) 'targetVocabularyId': targetVocabularyId,
  };

  factory PuzzleAssignment.fromJson(Map<String, dynamic> json) {
    String readString(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('"$key" must be a non-empty string.');
      }
      return value.trim();
    }

    final order = json['order'];
    if (order is! int || order < 1) {
      throw const FormatException('"order" must be a positive integer.');
    }
    final type = readString('puzzleType');
    final puzzleType = PuzzleType.values.firstWhere(
      (value) => value.name == type,
      orElse: () => throw FormatException('Unknown puzzle type "$type".'),
    );
    final rawTarget = json['targetVocabularyId'];
    final targetVocabularyId =
        puzzleType == PuzzleType.wordMatching && rawTarget == null
        ? null
        : readString('targetVocabularyId');
    return PuzzleAssignment(
      levelId: readString('levelId'),
      gateId: readString('gateId'),
      order: order,
      puzzleType: puzzleType,
      difficulty: PuzzleDifficulty.fromString(readString('difficulty')),
      category: readString('category'),
      targetVocabularyId: targetVocabularyId,
    );
  }
}
