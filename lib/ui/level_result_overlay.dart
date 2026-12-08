import 'package:material_ui/material_ui.dart';

import '../features/gameplay/level_outcome_events.dart';
import 'game_theme.dart';

class LevelResultOverlay extends StatelessWidget {
  const LevelResultOverlay({
    super.key,
    required this.levelTitle,
    required this.outcome,
    required this.onRestart,
    required this.onHome,
  });

  final String levelTitle;
  final LevelOutcome outcome;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final won = outcome == LevelOutcome.elephantReached;
    return BlockSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ModalBarrier(dismissible: false, color: Color(0xC910281D)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Semantics(
                  liveRegion: true,
                  child: Card(
                    margin: EdgeInsets.zero,
                    color: parchment,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              won
                                  ? 'assets/images/rewards/reward_victory_duo.png'
                                  : 'assets/images/characters/kid_startled.png',
                              height: 72,
                              excludeFromSemantics: true,
                            ),
                            Text(
                              won ? 'Victory' : 'Game Over',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            Text(won ? '$levelTitle completed' : levelTitle),
                            const SizedBox(height: 4),
                            Text(
                              won
                                  ? 'The Kid reached the elephant'
                                  : 'The tiger caught the Kid',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 10,
                              runSpacing: 8,
                              children: [
                                FilledButton.icon(
                                  onPressed: onRestart,
                                  icon: const Icon(Icons.replay),
                                  label: Text(won ? 'Replay' : 'Retry'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: onHome,
                                  icon: const Icon(Icons.home_outlined),
                                  label: const Text('Home'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
