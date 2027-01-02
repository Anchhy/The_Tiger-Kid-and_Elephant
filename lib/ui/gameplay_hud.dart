import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/khmer.dart';
import 'feedback_pop.dart';
import 'game_theme.dart';
import 'sound_toggle.dart';

class GameplayHud extends StatelessWidget {
  const GameplayHud({
    super.key,
    required this.levelTitle,
    required this.paused,
    required this.onPauseToggle,
    this.onBack,
    this.clearedGates,
    this.gateCount = 0,
    this.puzzleScore,
    this.lives,
  });

  final String levelTitle;
  final bool paused;
  final VoidCallback? onPauseToggle;
  final VoidCallback? onBack;
  final ValueListenable<int>? clearedGates;
  final int gateCount;
  final ValueListenable<int>? puzzleScore;
  final int? lives;

  @override
  Widget build(BuildContext context) {
    final gates = clearedGates;
    final score = puzzleScore;
    final viewport = MediaQuery.sizeOf(context);
    final stacked = viewport.width < 600 && viewport.height >= 340;
    final counters = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (gates != null)
            ValueListenableBuilder<int>(
              valueListenable: gates,
              builder: (context, cleared, _) => _HudCounter(
                label:
                    'បានបើក ${khmerNumber(cleared)} ក្នុងចំណោមច្រកទាំង ${khmerNumber(gateCount)}',
                text:
                    'ច្រក ${khmerNumber(cleared)} / ${khmerNumber(gateCount)}',
                icon: Icons.door_front_door_outlined,
              ),
            ),
          if (score != null)
            ValueListenableBuilder<int>(
              valueListenable: score,
              builder: (context, points, _) => FeedbackPop(
                key: ValueKey(points),
                child: _HudCounter(
                  label: 'ពិន្ទុល្បែងផ្គុំ ${khmerNumber(points)}',
                  text: 'ពិន្ទុ ${khmerNumber(points)}',
                  icon: Icons.star_outline_rounded,
                ),
              ),
            ),
          if (lives case final remaining?)
            _HudCounter(
              label: 'ជីវិត ${khmerNumber(remaining)}',
              text: 'ជីវិត ${khmerNumber(remaining)}',
              icon: remaining == 0 ? Icons.heart_broken : Icons.favorite,
            ),
        ],
      ),
    );
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        levelTitle,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: parchment,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return Material(
      color: const Color(0xF510281D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF647451)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (onBack != null)
                  _action(Icons.arrow_back_rounded, 'ថយក្រោយ', onBack),
                const SizedBox(width: 8),
                Expanded(child: title),
                if (!stacked) Expanded(flex: 2, child: counters),
                const SizedBox(width: 8),
                const SoundToggle(compact: true),
                _action(
                  paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  paused ? 'បន្តលេង' : 'ផ្អាក',
                  onPauseToggle,
                ),
              ],
            ),
            if (stacked) SizedBox(height: 38, child: counters),
          ],
        ),
      ),
    );
  }

  Widget _action(IconData icon, String tooltip, VoidCallback? onPressed) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(48),
        backgroundColor: jungleGreen,
        foregroundColor: sandstoneGold,
        disabledForegroundColor: parchment.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon),
    );
  }
}

class _HudCounter extends StatelessWidget {
  const _HudCounter({
    required this.label,
    required this.text,
    required this.icon,
  });

  final String label;
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: jungleGreen,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: sandstoneGold),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: parchment),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
