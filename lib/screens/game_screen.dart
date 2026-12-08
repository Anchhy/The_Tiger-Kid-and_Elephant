import 'dart:async';

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../features/gameplay/input/kid_input_game.dart';
import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/level_outcome_events.dart';
import '../features/khmer_puzzle/khmer_puzzle.dart';
import '../ui/direction_pad.dart';
import '../ui/game_theme.dart';
import '../ui/gameplay_hud.dart';
import '../ui/level_result_overlay.dart';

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
  late FlameGame _game;
  late Object _attempt;
  StreamSubscription<LevelOutcome>? _outcomeSubscription;
  LevelOutcome? _levelOutcome;
  bool _puzzleOpen = false;
  String? _puzzleMessage;

  LevelOutcome? get _gameOutcome {
    final game = _game;
    return game is LevelOutcomeEvents ? game.outcome : null;
  }

  @override
  void initState() {
    super.initState();
    _startAttempt();
  }

  void _startAttempt() {
    final attempt = _attempt = Object();
    final game = _game = widget.gameFactory(
      widget.levelId,
      (request) => _requestPuzzle(attempt, request),
    );
    _levelOutcome = null;
    _puzzleOpen = false;
    _puzzleMessage = null;
    if (game is LevelOutcomeEvents) {
      _outcomeSubscription = game.outcomes.listen((outcome) {
        if (mounted &&
            _attempt == attempt &&
            _levelOutcome == null &&
            ModalRoute.of(context)?.isActive == true) {
          game.pauseEngine();
          setState(() => _levelOutcome = outcome);
        }
      });
    }
  }

  void _endAttempt() {
    unawaited(_outcomeSubscription?.cancel());
    _outcomeSubscription = null;
    final game = _game;
    if (game is KidMovementGame) game.movement.clear();
  }

  void _restart() {
    if (_levelOutcome == null || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _endAttempt();
    setState(_startAttempt);
  }

  @override
  void dispose() {
    _endAttempt();
    super.dispose();
  }

  Future<PuzzleCompletionEvent?> _requestPuzzle(
    Object attempt,
    PuzzleRequest request,
  ) async {
    // Flame may call the launcher during a frame.
    await Future<void>.value();
    if (!mounted ||
        attempt != _attempt ||
        _puzzleOpen ||
        _gameOutcome != null) {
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
      return null;
    }

    final game = _game;
    final shouldResume = !game.paused;
    game.pauseEngine();
    setState(() {
      _puzzleOpen = true;
      _puzzleMessage = null;
    });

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
      if (!mounted || attempt != _attempt || gameRoute?.isActive != true) {
        return null;
      }
      final result = completion;
      setState(() {
        _puzzleMessage = switch (result) {
          null => 'Step off the gate and return to try again.',
          _ when result.isCorrect => 'Puzzle solved',
          _ => 'Puzzle attempts exhausted',
        };
      });
      return result;
    } finally {
      if (mounted && attempt == _attempt && gameRoute?.isActive == true) {
        setState(() => _puzzleOpen = false);
        if (shouldResume && _gameOutcome == null) {
          game.resumeEngine();
          final appState = WidgetsBinding.instance.lifecycleState;
          if (appState != null) game.lifecycleStateChange(appState);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final levelNumber = int.tryParse(widget.levelId.split('_').last);
    final levelTitle = levelNumber == null
        ? widget.levelId
        : 'Level $levelNumber';
    final game = _game;
    final outcome = _levelOutcome;
    final playfield = GameWidget<FlameGame>(
      key: ObjectKey(_attempt),
      game: game,
      errorBuilder: (_, _) => const Center(
        child: Text(
          'This level could not be loaded. Go back and try again.',
          textAlign: TextAlign.center,
          style: TextStyle(color: parchment),
        ),
      ),
    );
    final controls = game is KidMovementGame
        ? DirectionPad(
            key: ObjectKey(game),
            movement: game.movement,
            enabled: !_puzzleOpen && outcome == null,
          )
        : null;
    final status =
        _puzzleMessage ??
        (game is VillageTrailGame
            ? 'Step onto a stone gate to open a puzzle.'
            : null);

    return Scaffold(
      backgroundColor: darkJungle,
      appBar: AppBar(
        title: Text(levelTitle),
        actions: [
          if (game is VillageTrailGame)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: GameplayHud(
                clearedGates: game.clearedGates,
                gateCount: game.gateCount,
              ),
            ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: controls == null
                      ? playfield
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 500;
                            return Flex(
                              direction: wide ? Axis.horizontal : Axis.vertical,
                              verticalDirection: VerticalDirection.up,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: controls,
                                ),
                                Expanded(child: playfield),
                              ],
                            );
                          },
                        ),
                ),
                if (status != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 5, 12, 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: parchment),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (outcome != null)
            LevelResultOverlay(
              levelTitle: levelTitle,
              outcome: outcome,
              onRestart: _restart,
              onHome: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
            ),
        ],
      ),
    );
  }
}
