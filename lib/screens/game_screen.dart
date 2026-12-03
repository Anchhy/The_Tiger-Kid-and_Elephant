import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/level_outcome_events.dart';
import '../features/khmer_puzzle/khmer_puzzle.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.levelId,
    this.gameFactory = createLevelGame,
    this.puzzleAdapter,
  });

  final String levelId;
  final LevelGameFactory gameFactory;
  final PuzzleIntegrationAdapter? puzzleAdapter;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final FlameGame _game;
  LevelOutcomeEvents? _outcomeEvents;
  StreamSubscription<LevelOutcome>? _outcomeSubscription;
  LevelOutcome? _levelOutcome;
  bool _puzzleOpen = false;
  PuzzleCompletionEvent? _puzzleResult;

  @override
  void initState() {
    super.initState();
    final game = _game = widget.gameFactory(widget.levelId, _requestPuzzle);
    if (game is LevelOutcomeEvents) {
      _outcomeEvents = game;
      _outcomeSubscription = game.outcomes.listen(_showOutcome);
    }
  }

  @override
  void dispose() {
    unawaited(_outcomeSubscription?.cancel());
    super.dispose();
  }

  void _showOutcome(LevelOutcome outcome) {
    if (!mounted || ModalRoute.of(context)?.isActive != true) return;
    _game.pauseEngine();
    setState(() => _levelOutcome = outcome);
  }

  Future<PuzzleCompletionEvent?> _requestPuzzle(PuzzleRequest request) async {
    // A Flame update can run while the GameWidget is still building.
    await Future<void>.value();
    if (!mounted || _puzzleOpen || _outcomeEvents?.outcome != null) {
      return null;
    }
    final gameRoute = ModalRoute.of(context);
    if (gameRoute?.isCurrent != true) return null;

    try {
      request.validate();
      if (request.levelId != widget.levelId) {
        throw const PuzzleRequestException(
          'INVALID_REQUEST',
          'This puzzle belongs to a different level.',
        );
      }
    } on PuzzleRequestException catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
      return null;
    }

    _puzzleOpen = true;
    final shouldResume = !_game.paused;
    if (shouldResume) _game.pauseEngine();

    PuzzleCompletionEvent? completion;
    try {
      final route = MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: AngkorPuzzleTheme.storybookThemeData(),
          child: KhmerPuzzleScreen.fromRequest(
            request: request,
            adapter: widget.puzzleAdapter,
            onCompletionEvent: (event) => completion ??= event,
          ),
        ),
      );
      await Navigator.of(context).push(route);
      await route.completed;
      if (!mounted || gameRoute?.isActive != true) return null;
      setState(() => _puzzleResult = completion);
      return completion;
    } finally {
      _puzzleOpen = false;
      if (mounted &&
          gameRoute?.isActive == true &&
          shouldResume &&
          _outcomeEvents?.outcome == null) {
        _game.resumeEngine();
        final appState = WidgetsBinding.instance.lifecycleState;
        if (appState != null) _game.lifecycleStateChange(appState);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final levelNumber = int.tryParse(widget.levelId.split('_').last);
    final game = _game;
    final puzzleResult = _puzzleResult;
    final previewCheckpointAvailable =
        _levelOutcome == null && puzzleResult?.isCorrect != true;
    final status = switch (_levelOutcome) {
      LevelOutcome.tigerCaughtKid => 'The tiger caught the Kid',
      LevelOutcome.elephantReached => 'The Kid reached the elephant',
      null when puzzleResult != null =>
        puzzleResult.isCorrect ? 'Puzzle solved' : 'Puzzle attempts exhausted',
      null => null,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
          levelNumber == null ? widget.levelId : 'Level $levelNumber',
        ),
        actions: [
          if (kDebugMode && game is LevelPreviewGame)
            TextButton(
              onPressed: previewCheckpointAvailable
                  ? game.openCheckpoint
                  : null,
              child: const Text('Puzzle Demo (Dev)'),
            ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GameWidget<FlameGame>(
              game: _game,
              errorBuilder: (_, _) => const Center(
                child: Text(
                  'This level could not be loaded. Go back and try again.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            if (game is LevelPreviewGame)
              Align(
                alignment: Alignment.topCenter,
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Colors.white),
                      textAlign: TextAlign.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Movement preview · Maze layout pending'),
                          if (previewCheckpointAvailable)
                            const Text(
                              'Move onto the stone marker to open a puzzle.',
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (status != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      status,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
