import 'dart:async';

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../features/gameplay/input/kid_input_game.dart';
import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/level_outcome_events.dart';
import '../features/khmer_puzzle/khmer_puzzle.dart';
import '../l10n/khmer.dart';
import '../ui/direction_pad.dart';
import '../ui/game_theme.dart';
import '../ui/gameplay_hud.dart';
import '../ui/level_result_dialog.dart';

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
  MaterialPageRoute<void>? _puzzleRoute;
  String? _puzzleMessage;

  String get _levelTitle {
    final levelNumber = int.tryParse(widget.levelId.split('_').last);
    return levelNumber == null ? 'កម្រិតល្បែង' : levelTitleKm(levelNumber);
  }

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
    _puzzleRoute = null;
    _puzzleMessage = null;
    if (game is LevelOutcomeEvents) {
      _outcomeSubscription = game.outcomes.listen((outcome) {
        unawaited(_showResult(attempt, outcome));
      });
    }
  }

  void _endAttempt() {
    unawaited(_outcomeSubscription?.cancel());
    _outcomeSubscription = null;
    final game = _game;
    if (game is KidMovementGame) game.movement.clear();
  }

  Future<void> _showResult(Object attempt, LevelOutcome outcome) async {
    if (!mounted || attempt != _attempt || _levelOutcome != null) return;
    final gameRoute = ModalRoute.of(context);
    if (gameRoute == null || !gameRoute.isActive) return;

    _game.pauseEngine();
    setState(() => _levelOutcome = outcome);
    final navigator = Navigator.of(context);
    final puzzleRoute = _puzzleRoute;
    if (puzzleRoute != null) {
      if (puzzleRoute.isCurrent) navigator.pop();
      await puzzleRoute.completed;
    }
    if (!mounted || attempt != _attempt || !gameRoute.isCurrent) return;

    final resultRoute = DialogRoute<LevelResultAction>(
      context: context,
      barrierColor: const Color(0xC910281D),
      barrierDismissible: false,
      builder: (_) => LevelResultDialog(
        levelTitle: _levelTitle,
        outcome: outcome,
        canLeaveLevel: !gameRoute.isFirst,
      ),
    );
    final action = await navigator.push(resultRoute);
    await resultRoute.completed;
    if (!mounted || attempt != _attempt || !gameRoute.isCurrent) return;

    switch (action) {
      case LevelResultAction.restart:
        _endAttempt();
        setState(_startAttempt);
      case LevelResultAction.home:
        navigator.popUntil((route) => route.isFirst);
      case LevelResultAction.levels || null:
        if (!gameRoute.isFirst) navigator.pop();
    }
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
        _puzzleRoute != null ||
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
          'ល្បែងផ្គុំនេះស្ថិតនៅកម្រិតផ្សេង។',
        );
      }
    } on PuzzleRequestException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('មិនអាចបើកល្បែងផ្គុំនៅកម្រិតនេះបានទេ។')),
      );
      return null;
    }

    final game = _game;
    final shouldResume = !game.paused;
    game.pauseEngine();
    PuzzleCompletionEvent? completion;
    final route = MaterialPageRoute<void>(
      builder: (_) => Theme(
        data: AngkorPuzzleTheme.storybookThemeData(),
        child: KhmerPuzzleScreen.fromRequest(
          request: request,
          adapter: widget.puzzleAdapter,
          onCompletionEvent: (event) => completion ??= event,
          completionActionLabel: 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង',
        ),
      ),
    );
    setState(() {
      _puzzleRoute = route;
      _puzzleMessage = null;
    });

    try {
      await Navigator.of(context).push(route);
      await route.completed;
      if (!mounted ||
          attempt != _attempt ||
          gameRoute?.isActive != true ||
          _gameOutcome != null) {
        return null;
      }
      final result = completion;
      setState(() {
        _puzzleMessage = switch (result) {
          null => 'ចាកចេញពីច្រក រួចដើរចូលវិញដើម្បីសាកម្ដងទៀត។',
          _ when result.isCorrect => 'ដោះស្រាយល្បែងផ្គុំបានហើយ!',
          _ => 'អស់ឱកាសហើយ។ ចាកចេញពីច្រក រួចដើរចូលវិញដើម្បីសាកម្ដងទៀត។',
        };
      });
      return result;
    } finally {
      if (mounted && attempt == _attempt && gameRoute?.isActive == true) {
        setState(() => _puzzleRoute = null);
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
    final game = _game;
    final playfield = GameWidget<FlameGame>(
      key: ObjectKey(_attempt),
      game: game,
      errorBuilder: (_, _) => const Center(
        child: Text(
          'មិនអាចបើកកម្រិតនេះបានទេ។ សូមត្រឡប់ក្រោយ រួចសាកម្ដងទៀត។',
          textAlign: TextAlign.center,
          style: TextStyle(color: parchment),
        ),
      ),
    );
    final controls = game is KidMovementGame
        ? DirectionPad(
            key: ObjectKey(game),
            movement: game.movement,
            enabled: _puzzleRoute == null && _levelOutcome == null,
          )
        : null;
    final status =
        _puzzleMessage ??
        (game is VillageTrailGame ? 'ដើរទៅច្រកថ្មដើម្បីបើកល្បែងផ្គុំ។' : null);

    return Scaffold(
      backgroundColor: darkJungle,
      appBar: AppBar(
        title: Text(_levelTitle),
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
      body: SafeArea(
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
    );
  }
}
