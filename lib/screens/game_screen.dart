import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../features/gameplay/level_game_factory.dart';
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
  bool _puzzleOpen = false;
  PuzzleCompletionEvent? _demoResult;

  @override
  void initState() {
    super.initState();
    _game = widget.gameFactory(widget.levelId, _requestPuzzle);
  }

  Future<PuzzleCompletionEvent?> _requestPuzzle(PuzzleRequest request) async {
    // A Flame update can run while the GameWidget is still building.
    await Future<void>.value();
    if (!mounted || _puzzleOpen || ModalRoute.of(context)?.isCurrent != true) {
      return null;
    }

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
      return completion;
    } finally {
      _puzzleOpen = false;
      if (mounted && shouldResume) {
        _game.resumeEngine();
        final appState = WidgetsBinding.instance.lifecycleState;
        if (appState != null) _game.lifecycleStateChange(appState);
      }
    }
  }

  Future<void> _openPuzzleDemo() async {
    final result = await _requestPuzzle(
      PuzzleRequest(
        levelId: widget.levelId,
        puzzleType: PuzzleType.pictureMatching,
        difficulty: PuzzleDifficulty.easy,
        category: 'animals',
        configuration: const PuzzleRequestConfig(targetVocabularyId: 'tiger'),
      ),
    );
    if (mounted && result != null) {
      setState(() => _demoResult = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final levelNumber = int.tryParse(widget.levelId.split('_').last);
    final demoResult = _demoResult;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          levelNumber == null ? widget.levelId : 'Level $levelNumber',
        ),
        actions: [
          if (kDebugMode && _game is LevelPreviewGame)
            TextButton(
              onPressed: _openPuzzleDemo,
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
            if (_game is LevelPreviewGame)
              const Align(
                alignment: Alignment.topCenter,
                child: IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Movement preview · Maze layout pending',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            if (demoResult != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    demoResult.isCorrect
                        ? 'Puzzle solved'
                        : 'Puzzle attempts exhausted',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
