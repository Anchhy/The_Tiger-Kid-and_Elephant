/// Immutable snapshot for a single completed puzzle. Penalties are deductions.
class PuzzleReward {
  const PuzzleReward._({
    required this.baseScore,
    required this.firstTryBonus,
    required this.streakBonus,
    required this.attemptPenalty,
    required this.hintPenalty,
    required this.totalScore,
    required this.starsEarned,
    required this.rewardCoins,
    required this.rewardBadge,
    required this.bonusHintAwarded,
  });

  static const none = PuzzleReward._(
    baseScore: 0,
    firstTryBonus: 0,
    streakBonus: 0,
    attemptPenalty: 0,
    hintPenalty: 0,
    totalScore: 0,
    starsEarned: 0,
    rewardCoins: 0,
    rewardBadge: '',
    bonusHintAwarded: false,
  );

  factory PuzzleReward({
    required int baseScore,
    required int firstTryBonus,
    required int streakBonus,
    required int attemptPenalty,
    required int hintPenalty,
    required int totalScore,
    required int starsEarned,
    required int rewardCoins,
    required String rewardBadge,
    required bool bonusHintAwarded,
  }) {
    if ([
          baseScore,
          firstTryBonus,
          streakBonus,
          attemptPenalty,
          hintPenalty,
          totalScore,
          starsEarned,
          rewardCoins,
        ].any((n) => n < 0) ||
        starsEarned > 3 ||
        (starsEarned == 0 &&
            (totalScore != 0 ||
                rewardCoins != 0 ||
                rewardBadge.isNotEmpty ||
                bonusHintAwarded)) ||
        (starsEarned > 0 && rewardBadge.trim().isEmpty)) {
      throw const FormatException('Invalid puzzle reward.');
    }
    return PuzzleReward._(
      baseScore: baseScore,
      firstTryBonus: firstTryBonus,
      streakBonus: streakBonus,
      attemptPenalty: attemptPenalty,
      hintPenalty: hintPenalty,
      totalScore: totalScore,
      starsEarned: starsEarned,
      rewardCoins: rewardCoins,
      rewardBadge: rewardBadge,
      bonusHintAwarded: bonusHintAwarded,
    );
  }

  final int baseScore;
  final int firstTryBonus;
  final int streakBonus;
  final int attemptPenalty;
  final int hintPenalty;
  final int totalScore;
  final int starsEarned;
  final int rewardCoins;
  final String rewardBadge;
  final bool bonusHintAwarded;

  Map<String, dynamic> toJson() => {
    'baseScore': baseScore,
    'firstTryBonus': firstTryBonus,
    'streakBonus': streakBonus,
    'attemptPenalty': attemptPenalty,
    'hintPenalty': hintPenalty,
    'totalScore': totalScore,
    'starsEarned': starsEarned,
    'rewardCoins': rewardCoins,
    'rewardBadge': rewardBadge,
    'bonusHintAwarded': bonusHintAwarded,
  };

  factory PuzzleReward.fromJson(Map<String, dynamic> json) {
    int read(String key) {
      final value = json[key];
      if (value is! int) throw FormatException('Invalid reward field "$key".');
      return value;
    }

    final badge = json['rewardBadge'];
    final bonusHint = json['bonusHintAwarded'];
    if (badge is! String || bonusHint is! bool) {
      throw const FormatException('Invalid reward badge or hint.');
    }
    return PuzzleReward(
      baseScore: read('baseScore'),
      firstTryBonus: read('firstTryBonus'),
      streakBonus: read('streakBonus'),
      attemptPenalty: read('attemptPenalty'),
      hintPenalty: read('hintPenalty'),
      totalScore: read('totalScore'),
      starsEarned: read('starsEarned'),
      rewardCoins: read('rewardCoins'),
      rewardBadge: badge,
      bonusHintAwarded: bonusHint,
    );
  }
}
