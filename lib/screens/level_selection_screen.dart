import 'package:material_ui/material_ui.dart';

import '../features/gameplay/config/level_config.dart';
import '../features/gameplay/level_game_factory.dart';
import '../ui/game_theme.dart';
import 'game_screen.dart';

class LevelSelectionScreen extends StatelessWidget {
  const LevelSelectionScreen({super.key});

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
    const level = level1VillageTrailConfig;
    return Scaffold(
      appBar: AppBar(title: const Text('Select Level')),
      backgroundColor: darkJungle,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Image(
            image: AssetImage(templeBackground),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          const ColoredBox(color: Color(0xCF10281D)),
          SafeArea(
            top: false,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/levels/level_stele_checkpoint.png',
                      height: 62,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      level.levelNameEn,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: sandstoneGold,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      level.levelNameKm,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: parchment,
                        fontSize: 18,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _openFirstLevel(context),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Level 1'),
                        ),
                        for (var level = 2; level <= 5; level++)
                          FilledButton.icon(
                            onPressed: null,
                            style: FilledButton.styleFrom(
                              disabledBackgroundColor: const Color(0xE244513F),
                              disabledForegroundColor: parchment,
                            ),
                            icon: const Icon(Icons.lock),
                            label: Text('Level $level'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
