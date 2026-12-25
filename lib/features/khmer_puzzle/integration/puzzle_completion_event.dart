import '../models/puzzle_enums.dart';
import '../models/puzzle_result.dart';
import '../models/puzzle_reward.dart';

/// Standardized completion event emitted by M3 for M2 gameplay and M5 saving.
class PuzzleCompletionEvent {
  const PuzzleCompletionEvent({
    required this.levelId,
    required this.puzzleId,
    required this.puzzleType,
    required this.difficulty,
    required this.vocabularyId,
    required this.isCompleted,
    required this.isCorrect,
    required this.attempts,
    required this.hintsUsed,
    this.score,
    this.starsEarned,
    this.reward,
    this.feedbackMessage = '',
    this.educationalNote = '',
  });

  final String levelId;
  final String puzzleId;
  final PuzzleType puzzleType;
  final PuzzleDifficulty difficulty;
  final String vocabularyId;

  /// Whether the puzzle round reached a terminal state (solved or attempts exhausted).
  final bool isCompleted;

  /// Whether the player solved the puzzle correctly.
  final bool isCorrect;

  final int attempts;
  final int hintsUsed;

  /// Older save files may omit all three fields.
  final int? score;
  final int? starsEarned;
  final PuzzleReward? reward;

  final String feedbackMessage;
  final String educationalNote;

  /// Whether the round concluded with a solved answer.
  bool get isPassed => isCompleted && isCorrect;

  /// Whether the round concluded unsuccessfully (e.g. attempts exhausted).
  bool get isFailed => isCompleted && !isCorrect;

  factory PuzzleCompletionEvent.fromResult({
    required String levelId,
    required PuzzleResult result,
    String? roundVocabularyId,
    required bool isCompleted,
    int? score,
    int? starsEarned,
    PuzzleReward? reward,
  }) {
    return PuzzleCompletionEvent(
      levelId: levelId,
      puzzleId: result.puzzleId,
      puzzleType: result.puzzleType,
      difficulty: result.difficulty,
      vocabularyId: roundVocabularyId ?? result.vocabularyId,
      isCompleted: isCompleted,
      isCorrect: result.isSolved,
      attempts: result.attempts,
      hintsUsed: result.hintsUsed,
      score: score ?? reward?.totalScore,
      starsEarned: starsEarned ?? reward?.starsEarned,
      reward: reward,
      feedbackMessage: result.feedbackMessage,
      educationalNote: result.educationalNote,
    );
  }

  /// Restores a [PuzzleCompletionEvent] from a persisted JSON map.
  factory PuzzleCompletionEvent.fromJson(Map<String, dynamic> json) {
    final levelId = _readRequiredString(json, 'levelId');
    final puzzleId = _readRequiredString(json, 'puzzleId');
    final rawType = _readRequiredString(json, 'puzzleType');
    final rawDifficulty = _readRequiredString(json, 'difficulty');
    final vocabularyId = _readRequiredString(json, 'vocabularyId');

    final isCompleted = json['isCompleted'];
    if (isCompleted is! bool) {
      throw const FormatException('"isCompleted" must be a boolean.');
    }
    final isCorrect = json['isCorrect'];
    if (isCorrect is! bool) {
      throw const FormatException('"isCorrect" must be a boolean.');
    }

    final attempts = json['attempts'];
    if (attempts is! int || attempts < 0) {
      throw const FormatException('"attempts" must be a non-negative integer.');
    }
    final hintsUsed = json['hintsUsed'];
    if (hintsUsed is! int || hintsUsed < 0) {
      throw const FormatException(
        '"hintsUsed" must be a non-negative integer.',
      );
    }

    final rawScore = json['score'];
    if (rawScore != null && rawScore is! int) {
      throw const FormatException('"score" must be an integer when provided.');
    }

    final stars = json['starsEarned'];
    if (stars != null && (stars is! int || stars < 0 || stars > 3)) {
      throw const FormatException('Invalid starsEarned.');
    }
    final rawReward = json['reward'];
    if (rawReward != null && rawReward is! Map<String, dynamic>) {
      throw const FormatException('Invalid reward.');
    }
    final reward = rawReward == null
        ? null
        : PuzzleReward.fromJson(rawReward as Map<String, dynamic>);
    if (reward != null &&
        (!isCompleted ||
            (reward.starsEarned > 0) != isCorrect ||
            (stars != null && reward.starsEarned != stars) ||
            (rawScore != null && reward.totalScore != rawScore))) {
      throw const FormatException('Reward does not match completion event.');
    }
    final rawFeedback = json['feedbackMessage'] ?? '';
    if (rawFeedback is! String) {
      throw const FormatException('"feedbackMessage" must be a string.');
    }
    final rawEducationalNote = json['educationalNote'] ?? '';
    if (rawEducationalNote is! String) {
      throw const FormatException('"educationalNote" must be a string.');
    }

    return PuzzleCompletionEvent(
      levelId: levelId,
      puzzleId: puzzleId,
      puzzleType: _parsePuzzleType(rawType),
      difficulty: PuzzleDifficulty.fromString(rawDifficulty),
      vocabularyId: vocabularyId,
      isCompleted: isCompleted,
      isCorrect: isCorrect,
      attempts: attempts,
      hintsUsed: hintsUsed,
      score: rawScore as int? ?? reward?.totalScore,
      starsEarned: stars as int? ?? reward?.starsEarned,
      reward: reward,
      feedbackMessage: rawFeedback,
      educationalNote: rawEducationalNote,
    );
  }

  static String _readRequiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('"$key" must be a non-empty string.');
    }
    return value;
  }

  static PuzzleType _parsePuzzleType(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'picturematching' || 'picture_matching' => PuzzleType.pictureMatching,
      'wordmatching' || 'word_matching' => PuzzleType.wordMatching,
      'syllableordering' || 'syllable_ordering' => PuzzleType.syllableOrdering,
      'shortwordbuilding' ||
      'short_word_building' ||
      'wordbuilding' ||
      'word_building' => PuzzleType.shortWordBuilding,
      _ => throw FormatException('Unknown puzzleType: $raw'),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'levelId': levelId,
      'puzzleId': puzzleId,
      'puzzleType': puzzleType.name,
      'difficulty': difficulty.name,
      'vocabularyId': vocabularyId,
      'isCompleted': isCompleted,
      'isCorrect': isCorrect,
      'attempts': attempts,
      'hintsUsed': hintsUsed,
      if (score != null) 'score': score,
      if (starsEarned != null) 'starsEarned': starsEarned,
      if (reward != null) 'reward': reward!.toJson(),
      'feedbackMessage': feedbackMessage,
      'educationalNote': educationalNote,
    };
  }
}
