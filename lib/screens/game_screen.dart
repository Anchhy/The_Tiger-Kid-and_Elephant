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
import '../ui/feedback_pop.dart';
import '../ui/game_theme.dart';
import '../ui/gameplay_hud.dart';
import '../ui/level_result_dialog.dart';
import '../ui/maze_layout.dart';
import '../ui/sound_toggle.dart';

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
  Timer? _feedbackTimer;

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
    _feedbackTimer?.cancel();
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

  Future<void> _confirmRestart() async {
    AudioScope.play(context, GameCue.tap);
    final restart = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: parchment,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: sandstoneGold, width: 2),
        ),
        title: const Text('ចាប់ផ្ដើមកម្រិតនេះម្ដងទៀត?'),
        content: const Text(
          'ពិន្ទុនិងពាក្យក្នុងជុំនេះនឹងត្រូវកំណត់ឡើងវិញ។\nRestart this attempt and reset its score and scrolls?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              AudioScope.play(context, GameCue.tap);
              Navigator.pop(context, false);
            },
            child: const Text('បោះបង់ • Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ចាប់ផ្ដើមម្ដងទៀត • Restart'),
          ),
        ],
      ),
    );
    if (!mounted || restart != true || !_userPaused) return;
    AudioScope.play(context, GameCue.retry);
    _endAttempt();
    setState(_startAttempt);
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
        skin: game is VillageTrailGame ? game.skin : null,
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
    final skin = game is VillageTrailGame ? game.skin : null;
    final puzzle = KhmerPuzzleScreen.fromRequest(
      request: request,
      adapter: widget.puzzleAdapter,
      onCompletionEvent: (event) => completion ??= event,
      completionActionLabel: 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង',
    );
    final route = MaterialPageRoute<void>(
      builder: (_) => Theme(
        data: puzzleTheme(
          game is VillageTrailGame ? game.theme : LevelTheme.classic,
          skin: skin,
        ),
        child: skin == null
            ? puzzle
            : ColoredBox(
                color: skin.dark,
                child: SafeArea(
                  minimum: const EdgeInsets.all(8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: FeedbackPop(
                        celebrate: false,
                        child: Container(
                          decoration: mazePanel(skin, radius: 20),
                          padding: const EdgeInsets.all(2),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(17),
                            child: puzzle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
    _feedbackTimer?.cancel();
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
      if (skin != null) {
        _feedbackTimer = Timer(const Duration(seconds: 4), () {
          if (mounted && _attempt == attempt) {
            setState(() => _puzzleMessage = null);
          }
        });
      }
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
    final skin = maze?.skin;
    final blocked = _puzzleRoute != null || _levelOutcome != null;
    final navigator = Navigator.of(context);

    void leaveLevel() {
      AudioScope.play(context, GameCue.tap);
      navigator.maybePop();
    }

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
        color: skin == null ? const Color(0xFF86754D) : sandstoneGold,
        borderRadius: BorderRadius.circular(12),
        boxShadow: skin == null
            ? null
            : const [
                BoxShadow(
                  color: Color(0x66000000),
                  offset: Offset(0, 4),
                  blurRadius: 10,
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9.5),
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
              if (skin == null && _userPaused && !blocked)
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
            if (maze != null && skin != null) ...[
              MazeLayout(
                game: maze,
                board: playfield,
                onBack: !blocked && !_userPaused && navigator.canPop()
                    ? leaveLevel
                    : null,
                onPause: blocked || _userPaused ? null : _togglePause,
                enabled: !blocked && !_userPaused,
                message: _puzzleMessage,
                correct: _puzzleCorrect,
              ),
              if (_userPaused && !blocked)
                ColoredBox(
                  color: const Color(0xB4000000),
                  child: SafeArea(
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 360),
                        decoration: mazePanel(skin, radius: 22),
                        margin: const EdgeInsets.all(12),
                        padding: const EdgeInsets.all(16),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'បានផ្អាក • Paused',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: parchment,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${skin.nameKm} • ${skin.nameEn}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: sandstoneGold,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Tooltip(
                                message: 'បន្តលេង',
                                child: FilledButton.icon(
                                  onPressed: _togglePause,
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('បន្តលេង • Resume'),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const SoundToggle(),
                              const SizedBox(height: 4),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: parchment,
                                ),
                                onPressed: _confirmRestart,
                                icon: const Icon(Icons.restart_alt),
                                label: const Text('ចាប់ផ្ដើមម្ដងទៀត • Restart'),
                              ),
                              if (navigator.canPop())
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: parchment,
                                  ),
                                  onPressed: leaveLevel,
                                  icon: const Icon(Icons.grid_view_rounded),
                                  label: const Text('ជ្រើសរើសកម្រិត • Levels'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ] else ...[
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
                          ? leaveLevel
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
                              constraints.maxWidth >= 400 &&
                              constraints.maxWidth > constraints.maxHeight;
                          final pad = DirectionPad(
                            key: GlobalObjectKey(game),
                            movement: game.movement,
                            onStep: maze?.stepDirection,
                            enabled: !blocked && !_userPaused,
                            buttonSize: constraints.maxHeight >= 300 ? 58 : 48,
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
                                  bottom:
                                      landscape && constraints.maxHeight >= 112
                                      ? 8
                                      : 0,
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
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: MediaQuery.sizeOf(context).height < 300
                                  ? 34
                                  : 48,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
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
                                Flexible(
                                  child: LayoutBuilder(
                                    builder: (context, space) => FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: SizedBox(
                                        width: space.maxWidth,
                                        child: Text(
                                          status,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: parchment,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
