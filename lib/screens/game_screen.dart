import 'dart:async';

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../features/gameplay/input/kid_input_game.dart';
import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/level_outcome_events.dart';
import '../features/gameplay/level_theme.dart';
import '../features/khmer_puzzle/khmer_puzzle.dart';
import '../l10n/khmer.dart';
import '../services/game_audio.dart';
import '../ui/direction_pad.dart';
import '../ui/game_theme.dart';
import '../ui/gameplay_hud.dart';
import '../ui/level_result_dialog.dart';

typedef SaveLevelVictory = Future<void> Function(String levelId, {int? score});

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.levelId,
    this.gameFactory = createLevelGame,
    this.puzzleAdapter,
    this.onVictory,
    this.nextUnlock,
  });

  final String levelId;
  final LevelGameFactory gameFactory;
  final PuzzleIntegrationAdapter? puzzleAdapter;
  final SaveLevelVictory? onVictory;
  final int? nextUnlock;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late FlameGame _game;
  late Object _attempt;
  final _gameFocus = FocusNode();
  StreamSubscription<LevelOutcome>? _outcomeSubscription;
  LevelOutcome? _levelOutcome;
  MaterialPageRoute<void>? _puzzleRoute;
  String? _puzzleMessage;
  bool? _puzzleCorrect;
  bool _userPaused = false;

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
    _gameFocus.addListener(() {
      final game = _game;
      if (!_gameFocus.hasFocus && game is KidMovementGame) {
        game.movement
          ..clearKeyboard()
          ..setSprinting(false);
      }
    });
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
    _puzzleCorrect = null;
    _userPaused = false;
    if (game is VillageTrailGame) {
      game.clearedGates.addListener(_gateOpened);
    }
    if (game is LevelOutcomeEvents) {
      _outcomeSubscription = game.outcomes.listen((outcome) {
        unawaited(_showResult(attempt, outcome));
      });
    }
  }

  void _gateOpened() {
    final game = _game;
    if (mounted && game is VillageTrailGame && game.clearedGates.value > 0) {
      AudioScope.play(context, GameCue.reward);
    }
  }

  void _endAttempt() {
    final game = _game;
    if (game is VillageTrailGame) game.clearedGates.removeListener(_gateOpened);
    unawaited(_outcomeSubscription?.cancel());
    _outcomeSubscription = null;
    _game.pauseEngine();
  }

  void _resumeGame() {
    _game.resumeEngine();
    final appState = WidgetsBinding.instance.lifecycleState;
    if (appState != null) _game.lifecycleStateChange(appState);
    _gameFocus.requestFocus();
  }

  void _togglePause() {
    if (_puzzleRoute != null || _gameOutcome != null) return;
    AudioScope.play(context, GameCue.tap);
    setState(() => _userPaused = !_userPaused);
    if (_userPaused) {
      _game.pauseEngine();
    } else {
      _resumeGame();
    }
  }

  Future<void> _showResult(Object attempt, LevelOutcome outcome) async {
    if (!mounted || attempt != _attempt || _levelOutcome != null) return;
    final gameRoute = ModalRoute.of(context);
    if (gameRoute == null || !gameRoute.isActive) return;

    _game.pauseEngine();
    setState(() => _levelOutcome = outcome);
    AudioScope.play(
      context,
      outcome == LevelOutcome.elephantReached
          ? GameCue.victory
          : GameCue.gameOver,
    );
    final onVictory = widget.onVictory;
    final game = _game;
    final score = game is VillageTrailGame ? game.puzzleScore.value : null;
    final saveVictory =
        outcome == LevelOutcome.elephantReached && onVictory != null
        ? () => _saveProgress(() => onVictory(widget.levelId, score: score))
        : null;
    final progressSaved = saveVictory?.call();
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
        score: score,
        nextUnlock: widget.nextUnlock,
        canLeaveLevel: !gameRoute.isFirst,
        progressSaved: progressSaved,
        retrySave: saveVictory,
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

  Future<bool> _saveProgress(Future<void> Function() save) async {
    try {
      await save();
      return true;
    } catch (error) {
      debugPrint('Could not save level progress: $error');
      return false;
    }
  }

  @override
  void dispose() {
    _endAttempt();
    _gameFocus.dispose();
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
        _userPaused ||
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
        data: puzzleTheme(
          game is VillageTrailGame ? game.theme : LevelTheme.classic,
        ),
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
      _puzzleCorrect = null;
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
        _puzzleCorrect = result?.isCorrect;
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
        if (shouldResume && _gameOutcome == null) _resumeGame();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final maze = game is VillageTrailGame ? game : null;
    final theme = maze?.theme ?? LevelTheme.classic;
    final blocked = _puzzleRoute != null || _levelOutcome != null;
    final navigator = Navigator.of(context);
    final gameWidget = GameWidget<FlameGame>(
      key: GlobalObjectKey(_attempt),
      game: game,
      focusNode: _gameFocus,
      errorBuilder: (_, _) => const Center(
        child: Text(
          'មិនអាចបើកកម្រិតនេះបានទេ។ សូមត្រឡប់ក្រោយ រួចសាកម្ដងទៀត។',
          textAlign: TextAlign.center,
          style: TextStyle(color: parchment),
        ),
      ),
    );
    final board = DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF86754D),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              gameWidget,
              if (_levelOutcome == LevelOutcome.tigerCaughtKid &&
                  !MediaQuery.disableAnimationsOf(context))
                IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    key: const ValueKey('damage-flash'),
                    tween: Tween(begin: .65, end: 0),
                    duration: const Duration(milliseconds: 300),
                    builder: (_, alpha, _) => ColoredBox(
                      color: const Color(0xFFDE3721).withValues(alpha: alpha),
                    ),
                  ),
                ),
              if (_userPaused && !blocked)
                const IgnorePointer(
                  child: ColoredBox(
                    color: Color(0x9910281D),
                    child: Center(
                      child: Text(
                        'បានផ្អាក',
                        style: TextStyle(color: parchment, fontSize: 20),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final playfield = maze == null
        ? board
        : Center(
            child: AspectRatio(
              aspectRatio: maze.boardAspectRatio,
              child: board,
            ),
          );
    final status =
        _puzzleMessage ??
        (maze == null ? null : 'ដើរទៅច្រកថ្មដើម្បីបើកល្បែងផ្គុំ។');

    return PopScope<void>(
      canPop: _levelOutcome == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) game.pauseEngine();
      },
      child: Scaffold(
        backgroundColor: darkJungle,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Image(
              image: AssetImage(templeBackground),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
            ColoredBox(
              color: theme == LevelTheme.classic
                  ? const Color(0xE810281D)
                  : theme.background.withValues(alpha: .91),
            ),
            SafeArea(
              minimum: const EdgeInsets.all(8),
              child: Column(
                children: [
                  GameplayHud(
                    levelTitle: theme == LevelTheme.classic
                        ? _levelTitle
                        : '$_levelTitle • ${theme.label}',
                    paused: _userPaused,
                    onBack: !blocked && navigator.canPop()
                        ? () {
                            AudioScope.play(context, GameCue.tap);
                            navigator.maybePop();
                          }
                        : null,
                    onPauseToggle: blocked ? null : _togglePause,
                    clearedGates: maze?.clearedGates,
                    gateCount: maze?.gateCount ?? 0,
                    puzzleScore: maze?.puzzleScore,
                    lives: maze?.remainingLives,
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (game is! KidMovementGame) return playfield;
                        final landscape =
                            MediaQuery.orientationOf(context) ==
                            Orientation.landscape;
                        final pad = DirectionPad(
                          key: GlobalObjectKey(game),
                          movement: game.movement,
                          enabled: !blocked && !_userPaused,
                          buttonSize: constraints.maxHeight >= 240 ? 58 : 48,
                        );
                        return Flex(
                          direction: landscape
                              ? Axis.horizontal
                              : Axis.vertical,
                          crossAxisAlignment: landscape
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.center,
                          children: [
                            Expanded(child: playfield),
                            const SizedBox(width: 12, height: 8),
                            Padding(
                              padding: EdgeInsets.only(
                                right: landscape ? 8 : 0,
                                bottom: landscape ? 8 : 0,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.bottomRight,
                                child: pad,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (status != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Semantics(
                        liveRegion: true,
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            Icon(
                              switch (_puzzleCorrect) {
                                true => Icons.check_circle_outline,
                                false => Icons.refresh_rounded,
                                null => Icons.info_outline_rounded,
                              },
                              size: 18,
                              color: _puzzleCorrect == true
                                  ? const Color(0xFFB8DB9D)
                                  : sandstoneGold,
                            ),
                            Text(
                              status,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: parchment),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
