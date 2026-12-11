import 'package:material_ui/material_ui.dart';

import '../../../l10n/khmer.dart';
import '../utils/khmer_puzzle_assets.dart';
import '../utils/khmer_text_utils.dart';
import 'angkor_puzzle_theme.dart';

/// Reusable button for requesting progressive educational hints.
class HintButton extends StatelessWidget {
  const HintButton({
    super.key,
    required this.remainingHints,
    required this.maxHints,
    required this.onPressed,
    this.enabled = true,
  });

  final int remainingHints;
  final int maxHints;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final canTap = enabled && remainingHints > 0 && onPressed != null;
    final angkor = AngkorPuzzleTheme.of(context);
    final khmer = usesKhmer(context);
    final label = khmer
        ? 'តម្រុយ (${khmerNumber(remainingHints)}/${khmerNumber(maxHints)})'
        : 'Hint ($remainingHints/$maxHints)';

    return Semantics(
      button: true,
      enabled: canTap,
      label: khmer
          ? 'នៅសល់តម្រុយ ${khmerNumber(remainingHints)} ក្នុងចំណោម ${khmerNumber(maxHints)}'
          : 'Hint, $remainingHints of $maxHints remaining',
      child: OutlinedButton.icon(
        onPressed: canTap ? onPressed : null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: canTap
              ? angkor.stoneSelected.withValues(alpha: 0.55)
              : angkor.recessedTray,
          foregroundColor: angkor.inkText,
          side: BorderSide(
            color: canTap
                ? angkor.goldAccent
                : angkor.sandstoneBorder.withValues(alpha: 0.6),
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Opacity(
          opacity: canTap ? 1.0 : 0.45,
          child: Image.asset(
            KhmerPuzzleAssets.hintLanternIcon,
            width: 22,
            height: 22,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Icon(
              Icons.lightbulb_outline,
              color: canTap ? angkor.goldAccent : angkor.mutedInk,
            ),
          ),
        ),
        label: Text(label),
      ),
    );
  }
}

/// Reusable card displaying active hint text with Khmer-safe line height.
class PuzzleHintBanner extends StatelessWidget {
  const PuzzleHintBanner({
    super.key,
    required this.hintText,
    this.hintNumber,
    this.maxHints,
    this.isExhausted = false,
  });

  final String hintText;
  final int? hintNumber;
  final int? maxHints;
  final bool isExhausted;

  @override
  Widget build(BuildContext context) {
    final angkor = AngkorPuzzleTheme.of(context);
    final khmer = usesKhmer(context);
    final hasStepCount =
        hintNumber != null && maxHints != null && maxHints! > 0;
    final badgeTitle = khmer
        ? (hasStepCount
              ? 'តម្រុយចង្កៀង ${khmerNumber(hintNumber!)}/${khmerNumber(maxHints!)}'
              : 'តម្រុយចង្កៀង')
        : (hasStepCount
              ? 'Lantern Hint $hintNumber/$maxHints'
              : 'Lantern Hint');

    return Semantics(
      liveRegion: true,
      child: Container(
        decoration: BoxDecoration(
          color: isExhausted
              ? angkor.recessedTray
              : angkor.stoneSelected.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isExhausted
                ? angkor.sandstoneBorder
                : angkor.goldAccent.withValues(alpha: 0.8),
            width: 1.5,
          ),
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Image.asset(
              KhmerPuzzleAssets.hintLanternIcon,
              width: 24,
              height: 24,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  Icon(Icons.lightbulb, color: angkor.goldAccent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: angkor.goldAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeTitle,
                      style: KhmerTextUtils.khmerTextStyle(
                        Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: angkor.inkText,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hintText,
                    style: KhmerTextUtils.khmerTextStyle(
                      Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: angkor.inkText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
