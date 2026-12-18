import 'dart:math';

import '../models/puzzle_enums.dart';
import '../models/puzzle_result.dart';
import '../models/puzzle_reward.dart';
import 'game_score_manager.dart';
import 'score_calculator.dart';

/// Stateless per-round awards. The host owns streak and inventory persistence.
class PuzzleRewardService {
  const PuzzleRewardService({this.calculator = const ScoreCalculator()});

  final ScoreCalculator calculator;

  /// [currentStreak] includes this solve. A host override replaces the final
  /// score only, leaving the default breakdown available for review.
  PuzzleReward calculate(
    PuzzleResult result, {
    int currentStreak = 0,
    int? maxAttempts,
    int Function(PuzzleResult)? scoreCalculator,
  }) {
    if (!result.isSolved ||
        result.isDuplicate ||
        result.validationStatus != AnswerValidationStatus.correct ||
        result.attempts < 1 ||
        result.hintsUsed < 0 ||
        (maxAttempts != null && result.attempts > maxAttempts)) {
      return PuzzleReward.none;
    }
    final perfect = result.attempts == 1 && result.hintsUsed == 0;
    final lastRetry = result.attempts > 1 && result.attempts == maxAttempts;
    final stars = perfect
        ? 3
        : (!lastRetry && result.attempts <= 2 && result.hintsUsed <= 1 ? 2 : 1);
    final firstTry = perfect ? 10 : 0;
    final streak = GameScoreManager.streakBonusFor(currentStreak);
    final score = calculator.breakdown(
      difficulty: result.difficulty,
      attempts: result.attempts,
      hintsUsed: result.hintsUsed,
    );
    final total =
        scoreCalculator?.call(result) ?? score.total + firstTry + streak;
    return PuzzleReward(
      baseScore: score.base,
      firstTryBonus: firstTry,
      streakBonus: streak,
      attemptPenalty: score.attemptPenalty,
      hintPenalty: score.hintPenalty,
      totalScore: max(0, total),
      starsEarned: stars,
      rewardCoins: stars,
      rewardBadge: switch (stars) {
        3 => 'Word Master',
        2 => 'Golden Stele',
        _ => 'Angkor Lotus',
      },
      bonusHintAwarded: perfect && currentStreak == 5,
    );
  }
}
