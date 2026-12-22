import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/gameplay/config/level_config.dart';
import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/level_theme.dart';
import '../features/khmer_puzzle/widgets/puzzle_tactile_motion.dart';
import '../l10n/khmer.dart';
import '../models/player_progress.dart';
import '../services/game_audio.dart';
import '../services/level_progress.dart';
import '../ui/game_theme.dart';
import 'game_screen.dart';

class LevelSelectionScreen extends StatefulWidget {
  const LevelSelectionScreen({super.key, required this.progress});

  final LevelProgress progress;

  @override
  State<LevelSelectionScreen> createState() => _LevelSelectionScreenState();
}

class _LevelSelectionScreenState extends State<LevelSelectionScreen> {
  late Future<PlayerProgress> _progress = widget.progress.loadProgress();
  bool _openingLevel = false;

  void _refreshProgress() {
    final progress = widget.progress.loadProgress();
    setState(() {
      _progress = progress;
    });
  }

  Future<void> _selectLevel(
    int index,
    PlayerProgress progress, {
    LevelTheme? preview,
  }) async {
    if (_openingLevel || ModalRoute.of(context)?.isCurrent != true) return;

    final levelId = levelIds[index];
    final unlocked = progress.isUnlocked(levelId);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (!unlocked || !hasPlayableLevel(levelId)) {
      AudioScope.play(context, GameCue.tap);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            !unlocked
                ? 'សូមបញ្ចប់${levelTitleKm(index)}ជាមុនសិន។'
                : 'កម្រិតនេះបានដោះសោហើយ។ ល្បែងមិនទាន់រួចរាល់ទេ។',
          ),
        ),
      );
      return;
    }

    _openingLevel = true;
    try {
      await MazeLevelLoader.instance.load(levelId);
    } catch (error) {
      debugPrint('Could not load $levelId: $error');
      _openingLevel = false;
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('មិនអាចបើកកម្រិតនេះបានទេ។')),
      );
      return;
    }
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) {
      _openingLevel = false;
      return;
    }
    AudioScope.play(context, GameCue.select);
    if (preview == null) {
      unawaited(
        widget.progress.recordPlayed(levelId).catchError((Object error) {
          debugPrint('Could not save last played level: $error');
        }),
      );
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          levelId: levelId,
          onVictory: preview == null ? widget.progress.recordVictory : null,
          gameFactory: preview == null
              ? createLevelGame
              : (id, launcher) => VillageTrailGame(
                  levelId: id,
                  requestPuzzle: launcher,
                  previewTheme: preview,
                ),
          nextUnlock:
              preview == null &&
                  index + 1 < levelIds.length &&
                  !progress.isUnlocked(levelIds[index + 1])
              ? index + 2
              : null,
        ),
      ),
    );
    if (!mounted) return;
    _openingLevel = false;
    _refreshProgress();
  }

  Widget _previewButton(String id, PlayerProgress progress) {
    final theme = LevelTheme.forLevel(id);
    return OutlinedButton.icon(
      onPressed: () => _selectLevel(0, progress, preview: theme),
      style: OutlinedButton.styleFrom(
        backgroundColor: theme.background,
        foregroundColor: theme.floor,
      ),
      icon: Icon(
        theme == LevelTheme.jungle
            ? Icons.forest_outlined
            : Icons.temple_hindu_outlined,
      ),
      label: Text('${levelTitleKm(levelIds.indexOf(id) + 1)} • ${theme.label}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ជ្រើសរើសកម្រិត'),
        leading: BackButton(
          onPressed: () {
            AudioScope.play(context, GameCue.tap);
            Navigator.maybePop(context);
          },
        ),
      ),
      backgroundColor: darkJungle,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Image(
            image: AssetImage(templeBackground),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          const ColoredBox(color: Color(0xD910281D)),
          SafeArea(
            top: false,
            child: FutureBuilder<PlayerProgress>(
              future: _progress,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: FilledButton.icon(
                      onPressed: _refreshProgress,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('សាកទាញយកវឌ្ឍនភាពម្ដងទៀត'),
                    ),
                  );
                }
                final progress = snapshot.requireData;
                final previews = levelIds.where(
                  (id) =>
                      !hasPlayableLevel(id) &&
                      LevelTheme.forLevel(id) != LevelTheme.classic,
                );
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (
                              var index = 0;
                              index < levelIds.length;
                              index++
                            )
                              TactilePressScale(
                                enabled: true,
                                child: _LevelCard(
                                  number: index + 1,
                                  bestScore:
                                      progress.bestScores[levelIds[index]],
                                  unlocked: progress.isUnlocked(
                                    levelIds[index],
                                  ),
                                  completed: progress.isCompleted(
                                    levelIds[index],
                                  ),
                                  playable:
                                      progress.isUnlocked(levelIds[index]) &&
                                      hasPlayableLevel(levelIds[index]),
                                  onTap: () => _selectLevel(index, progress),
                                ),
                              ),
                          ],
                        ),
                        if (previews.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          const Text(
                            'សាករចនាប័ទ្មលើកម្រិតទី១ • មិនរក្សាពិន្ទុ',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: parchment),
                          ),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              for (final id in previews)
                                _previewButton(id, progress),
                            ],
                          ),
                        ],
                      ],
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

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.number,
    required this.bestScore,
    required this.unlocked,
    required this.completed,
    required this.playable,
    required this.onTap,
  });

  final int number;
  final int? bestScore;
  final bool unlocked;
  final bool completed;
  final bool playable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = playable ? darkJungle : parchment;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: unlocked ? sandstoneGold : const Color(0xFF637361),
      ),
    );
    final (icon, status) = switch ((unlocked, completed, playable)) {
      (false, _, _) => (Icons.lock_outline, 'បានចាក់សោ'),
      (true, true, false) => (
        Icons.check_circle_outline,
        'បានបញ្ចប់\nមិនទាន់អាចលេង',
      ),
      (true, _, false) => (Icons.lock_open_rounded, 'បានដោះសោ\nមិនទាន់អាចលេង'),
      (true, true, true) => (
        Icons.check_circle_outline,
        'បានបញ្ចប់\nលេងម្ដងទៀត',
      ),
      _ => (Icons.play_circle_outline, 'បានដោះសោ\nអាចលេងបាន'),
    };

    return SizedBox(
      width: 140,
      child: Material(
        color: playable ? sandstoneGold : const Color(0xFF263B30),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          enableFeedback: false,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: foreground, size: 26),
                const SizedBox(height: 4),
                Text(
                  levelTitleKm(number),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 42),
                  child: Text(
                    status,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: foreground,
                      height: 1.5,
                    ),
                  ),
                ),
                if (bestScore case final score?)
                  Text(
                    'ពិន្ទុខ្ពស់ ${khmerNumber(score)}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: foreground,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
