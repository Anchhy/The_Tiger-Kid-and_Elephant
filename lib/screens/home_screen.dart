import 'package:material_ui/material_ui.dart';

import '../features/gameplay/character_sprites.dart';
import '../features/khmer_puzzle/widgets/puzzle_tactile_motion.dart';
import '../l10n/khmer.dart';
import '../services/game_audio.dart';
import '../services/level_progress.dart';
import '../ui/game_theme.dart';
import '../ui/sound_toggle.dart';
import 'level_selection_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.progress});

  final LevelProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: darkJungle,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Image(
            image: AssetImage(templeBackground),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFA10281D),
                  Color(0xC410281D),
                  Color(0x6510281D),
                ],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 600;
                final title = Text(
                  gameTitleKm,
                  textAlign: wide ? TextAlign.start : TextAlign.center,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontSize: wide ? 46 : 36,
                    fontWeight: FontWeight.w800,
                    color: parchment,
                    height: 1.4,
                  ),
                );
                final play = FilledButton.icon(
                  onPressed: () {
                    if (ModalRoute.of(context)?.isCurrent != true) return;
                    AudioScope.play(context, GameCue.start);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            LevelSelectionScreen(progress: progress),
                      ),
                    );
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('ចាប់ផ្ដើមលេង'),
                );
                final content = Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: wide
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    title,
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: wide
                          ? WrapAlignment.start
                          : WrapAlignment.center,
                      children: [
                        TactilePressScale(enabled: true, child: play),
                        const SoundToggle(),
                      ],
                    ),
                  ],
                );
                final characters = SizedBox(
                  height: wide ? 176 : 152,
                  child: Row(
                    textDirection: TextDirection.ltr,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Expanded(
                        child: _HomeCharacter(CharacterSprites.kidReady),
                      ),
                      const Expanded(
                        child: _HomeCharacter(CharacterSprites.elephant),
                      ),
                      Expanded(
                        child: _HomeCharacter(CharacterSprites.tigerWalk.first),
                      ),
                    ],
                  ),
                );
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: wide
                          ? Row(
                              children: [
                                Expanded(child: content),
                                const SizedBox(width: 20),
                                Expanded(child: characters),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                characters,
                                const SizedBox(height: 20),
                                content,
                              ],
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeCharacter extends StatelessWidget {
  const _HomeCharacter(this.asset);

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      CharacterSprites.asset(asset),
      alignment: Alignment.bottomCenter,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
  }
}
