import 'package:material_ui/material_ui.dart';

import 'game_screen.dart';

/// Temporary level selector until the level UI and progress tracking arrive.
class LevelSelectionScreen extends StatelessWidget {
  const LevelSelectionScreen({super.key});

  static const firstLevelId = 'level_01';

  void _openFirstLevel(BuildContext context) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const GameScreen(levelId: firstLevelId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Select Level')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () => _openFirstLevel(context),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Level 1'),
                ),
                for (var level = 2; level <= 5; level++)
                  FilledButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.lock),
                    label: Text('Level $level'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
