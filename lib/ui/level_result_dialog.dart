import 'package:material_ui/material_ui.dart';

import '../features/gameplay/character_sprites.dart';
import '../features/gameplay/level_outcome_events.dart';
import 'game_theme.dart';

enum LevelResultAction { restart, levels, home }

class LevelResultDialog extends StatefulWidget {
  const LevelResultDialog({
    super.key,
    required this.levelTitle,
    required this.outcome,
    required this.canLeaveLevel,
    this.progressSaved,
    this.retrySave,
  });

  final String levelTitle;
  final LevelOutcome outcome;
  final bool canLeaveLevel;
  final Future<bool>? progressSaved;
  final Future<bool> Function()? retrySave;

  @override
  State<LevelResultDialog> createState() => _LevelResultDialogState();
}

class _LevelResultDialogState extends State<LevelResultDialog> {
  late Future<bool>? _progressSaved = widget.progressSaved;

  void _retrySave() {
    final retry = widget.retrySave?.call();
    setState(() {
      _progressSaved = retry;
    });
  }

  @override
  Widget build(BuildContext context) {
    final won = widget.outcome == LevelOutcome.elephantReached;

    void choose(LevelResultAction action) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(action);
      }
    }

    return PopScope<LevelResultAction>(
      canPop: widget.canLeaveLevel,
      child: Dialog(
        backgroundColor: parchment,
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 460),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: sandstoneGold, width: 2),
        ),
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
                      height: 72,
                      excludeFromSemantics: true,
                    ),
                ],
              ),
              Text(
                won ? 'ជ័យជម្នះ' : 'ល្បែងបានបញ្ចប់',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(
                won ? 'បានបញ្ចប់${widget.levelTitle}' : widget.levelTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                won ? 'កុមារបានទៅដល់ដំរីហើយ។' : 'ខ្លាចាប់កុមារបានហើយ។',
                textAlign: TextAlign.center,
              ),
              if (_progressSaved != null)
                FutureBuilder<bool>(
                  future: _progressSaved,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Text('កំពុងរក្សាទុកវឌ្ឍនភាព…');
                    }
                    if (snapshot.data == true) return const SizedBox.shrink();
                    return Column(
                      children: [
                        const Text('មិនអាចរក្សាទុកវឌ្ឍនភាពបានទេ។'),
                        TextButton(
                          onPressed: widget.retrySave == null
                              ? null
                              : _retrySave,
                          child: const Text('សាករក្សាទុកម្ដងទៀត'),
                        ),
                      ],
                    );
                  },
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
                  if (widget.canLeaveLevel) ...[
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
