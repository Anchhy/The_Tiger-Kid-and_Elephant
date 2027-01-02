import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/gameplay/config/level_config.dart';
import '../features/gameplay/config/playable_maze.dart';
import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/level_theme.dart';
import '../features/gameplay/maze_skin.dart';
import '../features/khmer_puzzle/widgets/puzzle_tactile_motion.dart';
import '../features/level_updates/services/level_update_service.dart';
import '../l10n/khmer.dart';
import '../models/player_progress.dart';
import '../services/game_audio.dart';
import '../services/level_progress.dart';
import '../ui/game_theme.dart';
import 'game_screen.dart';

typedef _Selection = ({
  List<String> campaignIds,
  PlayerProgress progress,
  Map<String, PlayableMaze> mazes,
});

class LevelSelectionScreen extends StatefulWidget {
  const LevelSelectionScreen({
    super.key,
    required this.progress,
    this.loader,
    this.updateService,
  });

  final LevelProgress progress;
  final MazeLevelLoader? loader;
  final LevelUpdateService? updateService;

  @override
  State<LevelSelectionScreen> createState() => _LevelSelectionScreenState();
}

class _LevelSelectionScreenState extends State<LevelSelectionScreen> {
  MazeLevelLoader get _loader => widget.loader ?? MazeLevelLoader.instance;
  late Future<_Selection> _selection = _loadSelection();
  bool _openingLevel = false;

  @override
  void initState() {
    super.initState();
    final updater = widget.updateService;
    if (updater != null) {
      updater.addListener(_onUpdaterChanged);
      if (!updater.progress.isBusy && updater.availableUpdates.isEmpty) {
        unawaited(updater.checkForLevelUpdates());
      }
    }
  }

  @override
  void didUpdateWidget(LevelSelectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.updateService != widget.updateService) {
      oldWidget.updateService?.removeListener(_onUpdaterChanged);
      widget.updateService?.addListener(_onUpdaterChanged);
    }
  }

  @override
  void dispose() {
    widget.updateService?.removeListener(_onUpdaterChanged);
    super.dispose();
  }

  void _onUpdaterChanged() {
    if (!mounted) return;
    if (widget.updateService?.progress.stage == LevelUpdateStage.completed) {
      _refreshProgress();
    } else {
      setState(() {});
    }
  }

  Future<_Selection> _loadSelection() async {
    final loader = _loader;
    final updater = widget.updateService;
    final campaignIds = updater == null
        ? levelIds
        : await updater.discoverCampaignLevelIds(levelIds);
    final progress = await widget.progress.loadProgress(
      campaignIds: campaignIds,
    );
    final mazes = <String, PlayableMaze>{};
    for (final id in campaignIds) {
      if (!mounted) break;
      final available = await loader.hasAvailableLevel(id);
      if (!available) continue;
      try {
        mazes[id] = await loader.loadPlayable(id);
      } catch (error) {
        // A broken level must not disable the rest of the campaign.
        debugPrint('Could not prepare $id: $error');
      }
    }
    return (campaignIds: campaignIds, progress: progress, mazes: mazes);
  }

  void _refreshProgress() {
    final selection = _loadSelection();
    setState(() {
      _selection = selection;
    });
  }

  Future<void> _applyAllUpdates() async {
    final updater = widget.updateService;
    if (updater == null || updater.progress.isBusy) return;
    AudioScope.play(context, GameCue.tap);
    final count = await updater.updateAllAvailableLevels();
    if (!mounted) return;
    _refreshProgress();
    if (count > 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'បានធ្វើបច្ចុប្បន្នភាពកម្រិតចំនួន ${khmerNumber(count)} ដោយជោគជ័យ!',
            ),
          ),
        );
    }
  }

  Future<void> _selectLevel(
    String levelId,
    _Selection selection, {
    LevelTheme? preview,
  }) async {
    if (_openingLevel || ModalRoute.of(context)?.isCurrent != true) return;

    final campaignIds = selection.campaignIds;
    final index = campaignIds.indexOf(levelId);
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
        widget.progress
            .recordPlayed(levelId, campaignIds: campaignIds)
            .catchError((Object error) {
              debugPrint('Could not save last played level: $error');
            }),
      );
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          levelId: levelId,
          onVictory: preview == null
              ? (id, {score}) => widget.progress.recordVictory(
                  id,
                  score: score,
                  campaignIds: campaignIds,
                )
              : null,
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
                  index + 1 < campaignIds.length &&
                  !progress.isUnlocked(campaignIds[index + 1])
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
    final index = selection.campaignIds.indexOf(id);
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
      label: Text('${levelTitleKm(index + 1)} • ${theme.label}'),
    );
  }

  Widget _buildUpdateBanner(LevelUpdateService updater) {
    final prog = updater.progress;
    final updates = updater.availableUpdates;
    if (!prog.isBusy &&
        updates.isEmpty &&
        prog.stage != LevelUpdateStage.failed) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      constraints: const BoxConstraints(maxWidth: 720),
      decoration: BoxDecoration(
        color: const Color(0xEA12342B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: sandstoneGold),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.cloud_download_outlined,
                color: sandstoneGold,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  prog.isBusy || prog.stage == LevelUpdateStage.failed
                      ? prog.message
                      : 'មានកម្រិតថ្មីចំនួន ${khmerNumber(updates.length)} អាចទាញយកបាន!',
                  style: const TextStyle(
                    color: parchment,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (!prog.isBusy && updates.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.icon(
                key: const ValueKey('ota-update-all-button'),
                onPressed: _applyAllUpdates,
                icon: const Icon(Icons.system_update_alt_rounded, size: 18),
                label: const Text('ទាញយកឥឡូវ'),
              ),
            ),
          if (prog.isBusy) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: prog.fraction,
              color: sandstoneGold,
              backgroundColor: const Color(0x44FFFFFF),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final updater = widget.updateService;
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'ជ្រើសរើសកម្រិត',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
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
        actions: [
          if (updater != null)
            IconButton(
              tooltip: 'ពិនិត្យកម្រិតថ្មី',
              onPressed: updater.progress.isBusy
                  ? null
                  : () {
                      AudioScope.play(context, GameCue.tap);
                      unawaited(updater.checkForLevelUpdates());
                    },
              icon: const Icon(Icons.cloud_sync_outlined, color: sandstoneGold),
            ),
        ],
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
            child: LayoutBuilder(
              builder: (context, constraints) => FutureBuilder<_Selection>(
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
                  final campaignIds = selection.campaignIds;
                  final progress = selection.progress;
                  final available = constraints.maxWidth - 24;
                  final minWidth =
                      128 *
                      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
                  final columns = ((available + 10) / (minWidth + 10))
                      .floor()
                      .clamp(1, 5);
                  final cardWidth = ((available - (columns - 1) * 10) / columns)
                      .clamp(0.0, minWidth + 54);
                  final previews = campaignIds.where(
                    (id) =>
                        selection.mazes.containsKey(firstLevelId) &&
                        !selection.mazes.containsKey(id) &&
                        LevelTheme.forLevel(id) != LevelTheme.classic,
                  );
                  final pendingByLevel = {
                    if (updater != null)
                      for (final u in updater.availableUpdates) u.levelId: u,
                  };
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (updater != null) _buildUpdateBanner(updater),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (
                                var index = 0;
                                index < campaignIds.length;
                                index++
                              )
                                TactilePressScale(
                                  enabled: true,
                                  child: _LevelCard(
                                    levelId: campaignIds[index],
                                    number: index + 1,
                                    width: cardWidth,
                                    otaVersion: selection
                                        .mazes[campaignIds[index]]
                                        ?.package
                                        ?.version,
                                    otaSubtitleKm: selection
                                        .mazes[campaignIds[index]]
                                        ?.package
                                        ?.maze
                                        .levelNameKm,
                                    hasRemoteUpdate: pendingByLevel.containsKey(
                                      campaignIds[index],
                                    ),
                                    bestScore:
                                        progress.bestScores[campaignIds[index]],
                                    unlocked: progress.isUnlocked(
                                      campaignIds[index],
                                    ),
                                    completed: progress.isCompleted(
                                      campaignIds[index],
                                    ),
                                    playable:
                                        progress.isUnlocked(
                                          campaignIds[index],
                                        ) &&
                                        selection.mazes.containsKey(
                                          campaignIds[index],
                                        ),
                                    onTap: () => _selectLevel(
                                      campaignIds[index],
                                      selection,
                                    ),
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
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.levelId,
    required this.number,
    required this.width,
    required this.bestScore,
    required this.unlocked,
    required this.completed,
    required this.playable,
    required this.onTap,
    this.otaVersion,
    this.otaSubtitleKm,
    this.hasRemoteUpdate = false,
  });

  final String levelId;
  final int number;
  final double width;
  final int? bestScore;
  final bool unlocked;
  final bool completed;
  final bool playable;
  final VoidCallback onTap;
  final int? otaVersion;
  final String? otaSubtitleKm;
  final bool hasRemoteUpdate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appearance = LevelTheme.forLevel(levelId);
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
          child: Semantics(
            button: true,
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
                  child: Stack(
                    children: [
                      if (otaVersion != null || hasRemoteUpdate)
                        Positioned(
                          top: 5,
                          right: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: hasRemoteUpdate
                                  ? const Color(0xFFD84315)
                                  : const Color(0xE00C2B20),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: sandstoneGold),
                            ),
                            child: Text(
                              hasRemoteUpdate ? 'ថ្មី' : 'v$otaVersion',
                              style: const TextStyle(
                                color: parchment,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      Align(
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
                    ],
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
                        otaSubtitleKm != null && otaSubtitleKm!.isNotEmpty
                            ? otaSubtitleKm!
                            : (skin != null
                                  ? '${skin.nameKm}\n${skin.nameEn}'
                                  : switch (number) {
                                      5 => 'ដំណាក់កាលចុងក្រោយ',
                                      _ => appearance.label,
                                    }),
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
      ),
    );
  }
}
