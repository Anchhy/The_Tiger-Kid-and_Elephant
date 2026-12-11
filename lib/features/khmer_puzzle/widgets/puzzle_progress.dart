import 'package:material_ui/material_ui.dart';

import '../../../l10n/khmer.dart';
import 'angkor_puzzle_theme.dart';

/// Reusable progress and remaining-attempts indicator for M3 puzzles.
class PuzzleProgress extends StatelessWidget {
  const PuzzleProgress({
    super.key,
    required this.attemptsUsed,
    required this.maxAttempts,
    this.completedSteps,
    this.totalSteps,
    this.stepLabel,
  });

  final int attemptsUsed;
  final int maxAttempts;
  final int? completedSteps;
  final int? totalSteps;
  final String? stepLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final angkor = AngkorPuzzleTheme.of(context);
    final khmer = usesKhmer(context);
    String number(int value) => khmer ? khmerNumber(value) : '$value';
    final steps = stepLabel ?? (khmer ? 'គូដែលបានផ្គូផ្គង' : 'Pairs matched');
    final attempts = khmer ? 'ឱកាសនៅសល់' : 'Attempts left';
    final remaining = (maxAttempts - attemptsUsed).clamp(0, maxAttempts);
    final hasSteps =
        completedSteps != null && totalSteps != null && totalSteps! > 0;
    final attemptsText =
        '$attempts: ${number(remaining)}/${number(maxAttempts)}';
    final stepsText = hasSteps
        ? '$steps: ${number(completedSteps!)}/${number(totalSteps!)}'
        : null;
    final progressValue = hasSteps
        ? (completedSteps! / totalSteps!).clamp(0.0, 1.0)
        : (maxAttempts > 0 ? (remaining / maxAttempts).clamp(0.0, 1.0) : 0.0);
    final lowAttempts = remaining <= 1;
    final fillColor = hasSteps
        ? angkor.mossAccent
        : (lowAttempts ? angkor.terracottaAccent : angkor.goldAccent);

    return Semantics(
      label: [?stepsText, attemptsText].join('. '),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                if (stepsText != null)
                  Text(
                    stepsText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: angkor.inkText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: lowAttempts
                        ? angkor.terracottaAccent.withValues(alpha: 0.14)
                        : angkor.stoneTile.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: lowAttempts
                          ? angkor.terracottaAccent.withValues(alpha: 0.6)
                          : angkor.sandstoneBorder.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (maxAttempts > 0 && maxAttempts <= 6) ...[
                        Row(
                          key: const Key('puzzle_attempt_hearts'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < maxAttempts; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: Icon(
                                  i < remaining
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  size: 13,
                                  color: i < remaining
                                      ? (lowAttempts
                                            ? angkor.terracottaAccent
                                            : angkor.terracottaAccent
                                                  .withValues(alpha: 0.85))
                                      : angkor.mutedInk.withValues(alpha: 0.45),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          attemptsText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: lowAttempts
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: lowAttempts
                                ? angkor.terracottaAccent
                                : angkor.inkText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: angkor.recessedTray,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: angkor.sandstoneBorder.withValues(alpha: 0.7),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progressValue,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: fillColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
