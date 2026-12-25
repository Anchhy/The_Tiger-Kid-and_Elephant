import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/gameplay/config/level_config.dart';
import '../features/gameplay/config/playable_maze.dart';
import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/level_theme.dart';
import '../features/gameplay/maze_skin.dart';
import '../features/khmer_puzzle/widgets/puzzle_tactile_motion.dart';
import '../l10n/khmer.dart';
import '../models/player_progress.dart';
import '../services/game_audio.dart';
import '../services/level_progress.dart';
import '../ui/game_theme.dart';
import 'game_screen.dart';

typedef _Selection = ({
  PlayerProgress progress,
  Map<String, PlayableMaze> mazes,
});

class LevelSelectionScreen extends StatefulWidget {
  const LevelSelectionScreen({super.key, required this.progress, this.loader});

  final LevelProgress progress;
  final MazeLevelLoader? loader;

  @override
  State<LevelSelectionScreen> createState() => _LevelSelectionScreenState();
}

class _LevelSelectionScreenState extends State<LevelSelectionScreen> {
  MazeLevelLoader get _loader => widget.loader ?? MazeLevelLoader.instance;
  late Future<_Selection> _selection = _loadSelection();
  bool _openingLevel = false;

  Future<_Selection> _loadSelection() async {
    final loader = _loader;
    final progress = await widget.progress.loadProgress();
    final mazes = <String, PlayableMaze>{};
    for (final id in levelIds) {
      if (!mounted) break;
      if (!loader.hasLevel(id)) continue;
      try {
        mazes[id] = await loader.loadPlayable(id);
      } catch (error) {
        // A broken level must not disable the rest of the campaign.
        debugPrint('Could not prepare $id: $error');
      }
    }
    return (progress: progress, mazes: mazes);
  }

  void _refreshProgress() {
    final selection = _loadSelection();
    setState(() {
      _selection = selection;
    });
  }

  Future<void> _selectLevel(
    String levelId,
    _Selection selection, {
    LevelTheme? preview,
  }) async {
    if (_openingLevel || ModalRoute.of(context)?.isCurrent != true) return;

    final index = levelIds.indexOf(levelId);
    if (index < 0) return;
    final progress = selection.progress;
    final maze = selection.mazes[levelId];
    final unlocked = progress.isUnlocked(levelId);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (!unlocked || maze == null) {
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
          puzzleAdapter: _loader.adapter,
          gameFactory: (id, launcher) {
            if (id != maze.id) throw StateError('Wrong maze for $id');
            return VillageTrailGame.fromMaze(
              maze,
              launcher,
              previewTheme: preview,
            );
          },
          nextUnlock:
              preview == null &&
                  index + 1 < levelIds.length &&
                  !progress.isUnlocked(levelIds[index + 1])
              ? index + 2
              : null,
        ),
      ),
    );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _openingLevel = false;
    _refreshProgress();
  }

  Widget _previewButton(String id, _Selection selection) {
    final theme = LevelTheme.forLevel(id);
    return OutlinedButton.icon(
      onPressed: () => _selectLevel(firstLevelId, selection, preview: theme),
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
        title: const Text(
          'ជ្រើសរើសកម្រិត',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        toolbarHeight: 48,
        backgroundColor: const Color(0xFF0A241B),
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
          const ColoredBox(color: Color(0xCD071E18)),
          SafeArea(
            top: false,
            child: FutureBuilder<_Selection>(
              future: _selection,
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
                final selection = snapshot.requireData;
                final progress = selection.progress;
                final viewport = MediaQuery.sizeOf(context);
                final columns = viewport.width >= 530 ? levelIds.length : 2;
                final available =
                    viewport.width -
                    MediaQuery.paddingOf(context).horizontal -
                    24;
                final cardWidth = ((available - (columns - 1) * 10) / columns)
                    .clamp(88.0, 182.0);
                final previews = levelIds.where(
                  (id) =>
                      selection.mazes.containsKey(firstLevelId) &&
                      !selection.mazes.containsKey(id) &&
                      LevelTheme.forLevel(id) != LevelTheme.classic,
                );
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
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
                                  width: cardWidth,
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
                                      selection.mazes.containsKey(
                                        levelIds[index],
                                      ),
                                  onTap: () =>
                                      _selectLevel(levelIds[index], selection),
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
                                _previewButton(id, selection),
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
    required this.width,
    required this.bestScore,
    required this.unlocked,
    required this.completed,
    required this.playable,
    required this.onTap,
  });

  final int number;
  final double width;
  final int? bestScore;
  final bool unlocked;
  final bool completed;
  final bool playable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appearance = LevelTheme.forLevel(levelIds[number - 1]);
    final skin = MazeSkin.forLevel(number);
    final foreground = playable ? darkJungle : parchment;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: playable ? sandstoneGold : const Color(0xFF839780),
        width: playable ? 2 : 1,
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
      width: width,
      child: Material(
        color: playable ? sandstoneGold : const Color(0xFF12342B),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          enableFeedback: false,
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Ink(
                height: (MediaQuery.sizeOf(context).height * .19).clamp(
                  52.0,
                  112.0,
                ),
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage(sceneForLevel(number)),
                    fit: BoxFit.cover,
                    opacity: playable ? 1 : .72,
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 5),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xED0C2B20),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: playable ? sandstoneGold : parchment,
                      ),
                    ),
                    child: Icon(
                      icon,
                      color: playable ? sandstoneGold : parchment,
                      size: 22,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 7, 4, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      levelTitleKm(number),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      skin != null
                          ? '${skin.nameKm}\n${skin.nameEn}'
                          : switch (number) {
                              5 => 'ដំណាក់កាលចុងក្រោយ',
                              _ => appearance.label,
                            },
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: foreground,
                        height: 1.45,
                        fontWeight: skin != null ? FontWeight.w600 : null,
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
            ],
          ),
        ),
      ),
    );
  }
}
