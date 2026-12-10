import 'package:material_ui/material_ui.dart';

import '../features/gameplay/character_sprites.dart';
import '../features/gameplay/level_outcome_events.dart';
import 'game_theme.dart';

enum LevelResultAction { restart, levels, home }

class LevelResultDialog extends StatelessWidget {
  const LevelResultDialog({
    super.key,
    required this.levelTitle,
    required this.outcome,
    required this.canLeaveLevel,
  });

  final String levelTitle;
  final LevelOutcome outcome;
  final bool canLeaveLevel;

  @override
  Widget build(BuildContext context) {
    final won = outcome == LevelOutcome.elephantReached;

    void choose(LevelResultAction action) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(action);
      }
    }

    return PopScope<LevelResultAction>(
      canPop: canLeaveLevel,
      child: Dialog(
        backgroundColor: parchment,
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (final sprite
                      in won
                          ? [
                              CharacterSprites.kidCelebrate,
                              CharacterSprites.elephant,
                            ]
                          : [CharacterSprites.kidStartled])
                    Image.asset(
                      CharacterSprites.asset(sprite),
                      height: 84,
                      excludeFromSemantics: true,
                    ),
                ],
              ),
              Text(
                won ? 'ជ័យជម្នះ' : 'ល្បែងបានបញ្ចប់',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(won ? 'បានបញ្ចប់$levelTitle' : levelTitle),
              const SizedBox(height: 4),
              Text(
                won ? 'កុមារបានទៅដល់ដំរីហើយ។' : 'ខ្លាចាប់កុមារបានហើយ។',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => choose(LevelResultAction.restart),
                    icon: const Icon(Icons.replay),
                    label: Text(won ? 'លេងម្ដងទៀត' : 'សាកម្ដងទៀត'),
                  ),
                  if (canLeaveLevel) ...[
                    OutlinedButton.icon(
                      onPressed: () => choose(LevelResultAction.levels),
                      icon: const Icon(Icons.list_alt_rounded),
                      label: const Text('ជ្រើសរើសកម្រិត'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => choose(LevelResultAction.home),
                      icon: const Icon(Icons.home_outlined),
                      label: const Text('ទំព័រដើម'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
