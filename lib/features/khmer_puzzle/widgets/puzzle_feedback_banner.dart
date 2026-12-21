import 'package:material_ui/material_ui.dart';

import '../../../l10n/khmer.dart';
import '../../../ui/feedback_pop.dart';
import '../models/puzzle_result.dart';
import '../utils/khmer_text_utils.dart';
import 'angkor_puzzle_theme.dart';

/// Reusable banner displaying answer correctness and educational notes.
class PuzzleFeedbackBanner extends StatelessWidget {
  const PuzzleFeedbackBanner({
    super.key,
    required this.message,
    required this.isCorrect,
    this.answer,
    this.educationalNote = '',
    this.remainingAttempts,
    this.maxAttempts,
    this.attemptsExhausted = false,
  });

  factory PuzzleFeedbackBanner.forAnswer({
    required BuildContext context,
    required PuzzleResult result,
    required bool finished,
    String exampleKm = '',
    int? remainingAttempts,
    int? maxAttempts,
  }) {
    final khmer = usesKhmer(context);
    final exhausted = !result.isSolved && finished;
    final fallbackRetryNote = khmer
        ? 'ព្យាយាមល្អណាស់! អ្នកអាចសាកល្បងម្ដងទៀតបាន។'
        : 'Nice effort! Try again with a fresh word.';
    final note = khmer
        ? (result.isSolved ? exampleKm : (exhausted ? fallbackRetryNote : ''))
        : (result.educationalNote.isNotEmpty
              ? result.educationalNote
              : (exhausted ? fallbackRetryNote : ''));
    return PuzzleFeedbackBanner(
      answer: result,
      message: !khmer
          ? result.feedbackMessage
          : switch ((result.isSolved, finished)) {
              (true, _) => 'ត្រឹមត្រូវ!',
              (false, true) => 'អស់ឱកាសសាកល្បងហើយ។',
              (false, false) => 'មិនត្រឹមត្រូវទេ។ សូមសាកម្ដងទៀត។',
            },
      isCorrect: result.isSolved,
      educationalNote: note,
      remainingAttempts: remainingAttempts,
      maxAttempts: maxAttempts,
      attemptsExhausted: exhausted,
    );
  }

  final PuzzleResult? answer;
  final String message;
  final bool isCorrect;
  final String educationalNote;
  final int? remainingAttempts;
  final int? maxAttempts;
  final bool attemptsExhausted;

  @override
  Widget build(BuildContext context) {
    final angkor = AngkorPuzzleTheme.of(context);
    final khmer = usesKhmer(context);
    final accent = isCorrect ? angkor.mossAccent : angkor.terracottaAccent;
    final containerColor = isCorrect
        ? angkor.stoneMatched
        : (attemptsExhausted
              ? angkor.recessedTray
              : angkor.terracottaAccent.withValues(alpha: 0.13));
    final foregroundColor = angkor.inkText;
    final iconData = isCorrect
        ? Icons.check_circle_outline
        : (attemptsExhausted ? Icons.refresh_rounded : Icons.cancel_outlined);

    final String? statusPill;
    if (isCorrect) {
      statusPill = khmer ? 'បានដោះស្រាយ' : 'Solved';
    } else if (remainingAttempts != null &&
        maxAttempts != null &&
        maxAttempts! > 0) {
      final left = remainingAttempts!.clamp(0, maxAttempts!);
      statusPill = khmer
          ? 'នៅសល់ ${khmerNumber(left)}/${khmerNumber(maxAttempts!)}'
          : '$left/$maxAttempts left';
    } else {
      statusPill = null;
    }

    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: containerColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.75), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.16),
              offset: const Offset(0, 2),
              blurRadius: 0,
            ),
          ],
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FeedbackPop(
              key: ObjectKey(answer),
              celebrate: isCorrect,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(iconData, color: accent, size: 22),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        message,
                        style: KhmerTextUtils.khmerTextStyle(
                          Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: foregroundColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (statusPill != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Text(
                            statusPill,
                            style: KhmerTextUtils.khmerTextStyle(
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (educationalNote.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      educationalNote,
                      style: KhmerTextUtils.khmerTextStyle(
                        Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: angkor.mutedInk),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
