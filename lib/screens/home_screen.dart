import 'package:material_ui/material_ui.dart';

import '../features/khmer_puzzle/widgets/puzzle_tactile_motion.dart';
import '../features/level_updates/services/level_update_service.dart';
import '../l10n/khmer.dart';
import '../services/game_audio.dart';
import '../services/level_progress.dart';
import '../ui/game_theme.dart';
import '../ui/sound_toggle.dart';
import 'credits_screen.dart';
import 'level_selection_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.progress, this.updateService});

  final LevelProgress progress;
  final LevelUpdateService? updateService;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).aspectRatio > 1.15;
    final menu = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 196,
          child: Row(
            children: [
              Expanded(child: Divider(color: sandstoneGold)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Icon(Icons.spa_rounded, color: sandstoneGold, size: 32),
              ),
              Expanded(child: Divider(color: sandstoneGold)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            gameTitleKm,
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              fontSize: 54,
              fontWeight: FontWeight.bold,
              height: 1.55,
              color: parchment,
              shadows: const [
                Shadow(
                  color: Color(0xAA06160F),
                  offset: Offset(0, 4),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        TactilePressScale(
          enabled: true,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(214, 56),
              side: const BorderSide(color: Color(0xFFFFEAB1), width: 2),
              elevation: 7,
              shadowColor: const Color(0xFF100C05),
              textStyle: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            onPressed: () {
              if (ModalRoute.of(context)?.isCurrent != true) return;
              AudioScope.play(context, GameCue.start);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LevelSelectionScreen(
                    progress: progress,
                    updateService: updateService,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.play_circle_fill_rounded, size: 30),
            label: const Text('ចាប់ផ្ដើមលេង'),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            const SoundToggle(),
            IconButton.outlined(
              tooltip: creditsTitle,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                backgroundColor: darkJungle,
                foregroundColor: parchment,
                side: const BorderSide(color: sandstoneGold),
              ),
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: () {
                AudioScope.play(context, GameCue.tap);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CreditsScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );

    return Scaffold(
      backgroundColor: darkJungle,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            sceneForLevel(3),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: wide ? Alignment.centerLeft : Alignment.bottomCenter,
                end: wide ? Alignment.centerRight : Alignment.topCenter,
                colors: const [
                  Color(0xFF071D17),
                  Color(0xE30D3025),
                  Color(0x18082014),
                ],
                stops: const [0, .35, .84],
              ),
            ),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1160),
                child: wide
                    ? Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: menu,
                            ),
                          ),
                          const Expanded(child: _Characters()),
                        ],
                      )
                    : SingleChildScrollView(
                        child: Column(
                          children: [
                            const _Characters(),
                            const SizedBox(height: 12),
                            menu,
                          ],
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

class _Characters extends StatelessWidget {
  const _Characters();

  @override
  Widget build(BuildContext context) {
    Widget hero(String name, double width, double x, double y) => Align(
      alignment: Alignment(x, y),
      child: FractionallySizedBox(
        widthFactor: width,
        child: Image.asset(
          'assets/images/characters/${name}_hero.png',
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      ),
    );

    return AspectRatio(
      aspectRatio: 1.22,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, .62),
                radius: .52,
                colors: [Color(0xCF0B1B11), Color(0x000B1B11)],
              ),
            ),
          ),
          hero('elephant', .74, -.92, -.25),
          hero('tiger', .44, .98, .76),
          hero('kid', .35, -.22, 1),
        ],
      ),
    );
  }
}
