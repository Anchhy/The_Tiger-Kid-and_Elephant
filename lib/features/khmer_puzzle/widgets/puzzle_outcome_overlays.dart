import 'package:material_ui/material_ui.dart';

import '../../../l10n/khmer.dart';
import '../models/puzzle_result.dart';
import '../models/puzzle_reward.dart';
import '../services/puzzle_reward_service.dart';
import '../utils/khmer_puzzle_assets.dart';
import '../utils/khmer_text_utils.dart';
import 'angkor_puzzle_theme.dart';
import 'game_asset_widgets.dart';

TextStyle _label(Color color, double size, {bool bold = true}) =>
    KhmerTextUtils.khmerTextStyle(
      TextStyle(
        fontFamily: 'Noto Sans Khmer',
        fontFamilyFallback: const ['Roboto'],
        color: color,
        fontSize: size,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    );

String _localizedRewardBadge(String badge, {required bool khmer}) {
  if (!khmer) return badge;
  return switch (badge) {
    'Word Master' => 'ម្ចាស់ពាក្យ',
    'Golden Stele' => 'សិលាចារឹកមាស',
    'Angkor Lotus' => 'ផ្កាឈូកអង្គរ',
    _ => badge,
  };
}

class PuzzleRewardSummary extends StatelessWidget {
  const PuzzleRewardSummary({
    super.key,
    required this.reward,
    this.starsEarned,
    this.score,
    this.compact = false,
  });
  final PuzzleReward reward;
  final int? starsEarned;
  final int? score;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AngkorPuzzleTheme.of(context);
    final khmer = usesKhmer(context);
    final points = score ?? reward.totalScore;
    final stars = starsEarned ?? reward.starsEarned;
    final children = <Widget>[
      PuzzleStarsRow(earnedStars: stars, starSize: compact ? 24 : 38),
      if (!compact) const SizedBox(height: 4),
      Text(
        khmer ? 'ពិន្ទុ  ${khmerNumber(points)}' : 'Score  $points',
        textAlign: TextAlign.center,
        style: _label(palette.inkText, compact ? 16 : 24),
      ),
      if (reward.rewardBadge.isNotEmpty) ...[
        if (!compact) const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: palette.stoneSelected,
            border: Border.all(color: palette.goldAccent),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                KhmerPuzzleAssets.angkorCoinIcon,
                width: 26,
                height: 26,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _localizedRewardBadge(reward.rewardBadge, khmer: khmer),
                  textAlign: TextAlign.center,
                  style: _label(palette.inkText, 16),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
    if (compact) {
      return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: children,
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: children);
  }
}

/// Shows the award delivered to the host. Standalone previews can still
/// supply their own score, stars and actions.
class PuzzleVictoryView extends StatelessWidget {
  const PuzzleVictoryView({
    super.key,
    required this.result,
    this.khmerWord = '',
    this.englishMeaning = '',
    this.starsEarned,
    this.reward,
    this.onReplay,
    this.onContinue,
    this.continueLabel = 'Next Temple',
  });
  final PuzzleResult result;
  final String khmerWord;
  final String englishMeaning;
  final int? starsEarned;
  final PuzzleReward? reward;
  final VoidCallback? onReplay;
  final VoidCallback? onContinue;
  final String continueLabel;

  @override
  Widget build(BuildContext context) {
    final palette = AngkorPuzzleTheme.of(context);
    final award = reward ?? const PuzzleRewardService().calculate(result);
    final khmer = usesKhmer(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        final artwork = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                KhmerPuzzleAssets.victoryDuo,
                height: wide ? 176 : 128,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    const PuzzleCharacterAvatar(
                      type: PuzzleCharacterType.elephant,
                      size: 112,
                    ),
              ),
            ),
            if (khmerWord.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                khmerWord,
                textAlign: TextAlign.center,
                style: _label(palette.inkText, 28),
              ),
            ],
            if (englishMeaning.isNotEmpty)
              Text(
                englishMeaning,
                textAlign: TextAlign.center,
                style: _label(palette.mutedInk, 16, bold: false),
              ),
          ],
        );
        final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              khmer ? 'ល្អណាស់!' : 'Great job!',
              textAlign: TextAlign.center,
              style: _label(palette.mossAccent, 24),
            ),
            const SizedBox(height: 8),
            PuzzleRewardSummary(
              reward: award,
              starsEarned: starsEarned,
              score: reward == null && result.score > 0 ? result.score : null,
            ),
            if (reward == null && result.educationalNote.isNotEmpty)
              Text(
                result.educationalNote,
                textAlign: TextAlign.center,
                style: _label(palette.mutedInk, 14, bold: false),
              ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onReplay != null)
                  AngkorGameButton(
                    label: 'Replay',
                    isPrimary: false,
                    icon: Icons.refresh,
                    onPressed: onReplay,
                  ),
                if (onContinue != null)
                  Tooltip(
                    message: khmer ? 'បិទ' : 'Close',
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.inkText,
                        foregroundColor: palette.parchmentSurface,
                        minimumSize: const Size(168, 48),
                      ),
                      onPressed: onContinue,
                      child: Text(
                        continueLabel,
                        textAlign: TextAlign.center,
                        style: _label(palette.parchmentSurface, 16),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Container(
              constraints: BoxConstraints(maxWidth: wide ? 660 : 380),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: palette.parchmentSurface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: palette.goldAccent, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: palette.stoneShadow.withValues(alpha: 0.28),
                    offset: const Offset(0, 5),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: wide
                  ? Row(
                      children: [
                        Expanded(child: artwork),
                        const SizedBox(width: 16),
                        Expanded(child: details),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [artwork, const SizedBox(height: 12), details],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class PuzzleGameOverView extends StatelessWidget {
  const PuzzleGameOverView({
    super.key,
    this.title = 'កុំបោះបង់! Keep Going!',
    this.message =
        'You ran out of tries on this temple stele. Take a breath and try a fresh word!',
    this.onRetry,
    this.onBack,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final angkor = AngkorPuzzleTheme.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Container(
            decoration: BoxDecoration(
              color: angkor.parchmentSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: angkor.terracottaAccent, width: 2),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PuzzleCharacterAvatar(
                      type: PuzzleCharacterType.kid,
                      poseIndex: 4,
                      size: 96,
                    ),
                    SizedBox(width: 12),
                    PuzzleCharacterAvatar(
                      type: PuzzleCharacterType.tiger,
                      poseIndex: 0,
                      size: 96,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: KhmerTextUtils.khmerTextStyle(
                    textTheme.headlineSmall?.copyWith(
                      color: angkor.inkText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: KhmerTextUtils.khmerTextStyle(
                    textTheme.bodyMedium?.copyWith(color: angkor.mutedInk),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onBack != null)
                      AngkorGameButton(
                        label: 'Back',
                        isPrimary: false,
                        icon: Icons.arrow_back,
                        onPressed: onBack,
                      ),
                    if (onRetry != null)
                      AngkorGameButton(
                        label: 'Try Again',
                        isPrimary: true,
                        icon: Icons.refresh,
                        onPressed: onRetry,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
