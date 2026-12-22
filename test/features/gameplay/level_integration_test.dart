import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/gameplay/movement/movement_state.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/ui/level_result_dialog.dart';

import 'maze_test_assets.dart';

const _levelId = 'level_01';
const _request = PuzzleRequest(
  levelId: _levelId,
  puzzleType: PuzzleType.pictureMatching,
  difficulty: PuzzleDifficulty.easy,
  category: 'animals',
  configuration: PuzzleRequestConfig(targetVocabularyId: 'tiger'),
);

class _VocabularyFixtureBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();
}

class _MissingVocabularyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    throw FlutterError('Unable to load asset: $key');
  }
}

class _MissingLevelGame extends FlameGame {
  @override
  Future<void> onLoad() async {
    throw const FormatException('Missing level_01.json');
  }
}

class _OutcomeGame extends FlameGame with LevelOutcomeEvents {}

PuzzleIntegrationAdapter _vocabularyAdapter() => PuzzleIntegrationAdapter(
  repository: KhmerPuzzleRepository(
    loader: KhmerVocabularyLoader(assetBundle: _VocabularyFixtureBundle()),
  ),
);

Future<PuzzleLauncher> _mountGame(
  WidgetTester tester,
  FlameGame game, {
  PuzzleIntegrationAdapter? adapter,
}) async {
  late PuzzleLauncher launchPuzzle;
  var instances = 0;
  await tester.pumpWidget(
    MaterialApp(
      home: GameScreen(
        levelId: _levelId,
        gameFactory: (levelId, launcher) {
          expect(levelId, _levelId);
          instances++;
          launchPuzzle = launcher;
          return game;
        },
        puzzleAdapter: adapter,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  expect(instances, 1);
  return launchPuzzle;
}

Future<void> _submitAnswer(WidgetTester tester, String label) async {
  final choice = find.text(label);
  await tester.ensureVisible(choice);
  await tester.tap(choice);
  await tester.pump();

  final submit = find.text('Submit Answer');
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pump();
}

Future<void> _matchWordPair(
  WidgetTester tester, {
  required String khmerWord,
  required String englishMeaning,
}) async {
  final khmer = find.text(khmerWord);
  await tester.ensureVisible(khmer);
  await tester.tap(khmer);
  await tester.pump();

  final english = find.text(englishMeaning);
  await tester.ensureVisible(english);
  await tester.tap(english);
  await tester.pump();
}

Future<void> _finishRouteTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
}

Future<void> _solveWordMatching(WidgetTester tester) async {
  final puzzle = tester
      .widget<WordMatchingWidget>(find.byType(WordMatchingWidget))
      .puzzle!;
  for (final entry in puzzle.answerKey.expectedPairs.entries) {
    final khmerWord = puzzle.prompt.options
        .singleWhere((option) => option.id == entry.key)
        .label;
    final englishMeaning = puzzle.prompt.rightOptions
        .singleWhere((option) => option.id == entry.value)
        .label;
    await _matchWordPair(
      tester,
      khmerWord: khmerWord,
      englishMeaning: englishMeaning,
    );
  }
}

VillageTrailGame _villageGame(WidgetTester tester) =>
    tester
            .widget<GameWidget<FlameGame>>(find.byType(GameWidget<FlameGame>))
            .game!
        as VillageTrailGame;

void main() {
  setUpAll(preloadTestLevels);

  testWidgets('long Khmer labels fit at large text sizes and remain tappable', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vocabulary = await KhmerVocabularyLoader(
      assetBundle: _VocabularyFixtureBundle(),
    ).loadVocabulary();
    final puzzle = WordMatchingGenerator().generate(
      vocabularyPool: vocabulary
          .where((item) => {'bus', 'lamp', 'lemon'}.contains(item.id))
          .toList(),
      difficulty: PuzzleDifficulty.easy,
      useKhmerDefinitions: true,
    );
    for (final viewport in [const Size(320, 640), const Size(640, 320)]) {
      await tester.binding.setSurfaceSize(viewport);
      await tester.pumpWidget(
        MaterialApp(
          locale: khmerLocale,
          supportedLocales: const [khmerLocale],
          localizationsDelegates: khmerLocalizationDelegates,
          theme: AngkorPuzzleTheme.storybookThemeData(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: WordMatchingWidget(key: ValueKey(viewport), puzzle: puzzle),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final word = find.text('រថយន្តក្រុង');
      await tester.ensureVisible(word);
      expect(word.hitTestable(), findsOneWidget);
      expect(tester.widget<Text>(word).style?.height, 1.5);
      final definition = find.text(
        vocabulary.singleWhere((item) => item.id == 'bus').definitionKm,
      );
      await tester.ensureVisible(definition);
      expect(definition.hitTestable(), findsOneWidget);
      expect(tester.widget<Text>(definition).style?.height, 1.5);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('holding the touch controls opens, closes and retries a gate', (
    tester,
  ) async {
    await loadMazeSprites(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          levelId: _levelId,
          puzzleAdapter: _vocabularyAdapter(),
        ),
      ),
    );
    await _finishRouteTransition(tester);
    final game = _villageGame(tester);

    Future<void> walk(IconData arrow, Duration duration) async {
      final control = find.byIcon(arrow);
      final finger = await tester.startGesture(tester.getCenter(control));
      await tester.pump();
      await tester.pump(duration);
      await finger.up();
    }

    expect(find.text('ច្រក ០ / ៣'), findsOneWidget);
    await walk(Icons.keyboard_arrow_right, const Duration(milliseconds: 1600));
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsOneWidget);
    expect(find.byType(WordMatchingWidget), findsOneWidget);
    expect(game.paused, isTrue);

    await tester.binding.handlePopRoute();
    await _finishRouteTransition(tester);
    expect(game.paused, isFalse);
    expect(find.byType(KhmerPuzzleScreen), findsNothing);

    const shortWalk = Duration(milliseconds: 350);
    await walk(Icons.keyboard_arrow_left, shortWalk);
    await walk(Icons.keyboard_arrow_right, shortWalk);
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsOneWidget);
    final puzzle = tester
        .widget<WordMatchingWidget>(find.byType(WordMatchingWidget))
        .puzzle!;
    final word = puzzle.prompt.options.first;
    final wrongMeaning = puzzle.prompt.rightOptions.firstWhere(
      (option) => option.id != puzzle.answerKey.expectedPairs[word.id],
    );
    for (var attempt = 0; attempt < puzzle.prompt.maxAttempts; attempt++) {
      await _matchWordPair(
        tester,
        khmerWord: word.label,
        englishMeaning: wrongMeaning.label,
      );
    }
    await tester.tap(find.text('ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង'));
    await _finishRouteTransition(tester);
    expect(game.paused, isFalse);
    expect(find.text('ច្រក ០ / ៣'), findsOneWidget);
    expect(find.textContaining('អស់ឱកាសហើយ'), findsOneWidget);

    await walk(Icons.keyboard_arrow_left, shortWalk);
    await walk(Icons.keyboard_arrow_right, shortWalk);
    await _finishRouteTransition(tester);
    expect(find.byType(WordMatchingWidget), findsOneWidget);
    await _solveWordMatching(tester);
    await tester.tap(find.text('ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង'));
    await _finishRouteTransition(tester);
    expect(game.paused, isFalse);
    expect(find.text('ដោះស្រាយល្បែងផ្គុំបានហើយ!'), findsOneWidget);
    expect(find.text('ច្រក ១ / ៣'), findsOneWidget);
    expect(game.puzzleScore.value, greaterThan(0));
    expect(
      find.text('ពិន្ទុ ${khmerNumber(game.puzzleScore.value)}'),
      findsOneWidget,
    );

    await walk(Icons.keyboard_arrow_left, shortWalk);
    await walk(Icons.keyboard_arrow_right, shortWalk);
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsNothing);
    final gateCount = game.clearedGates.value;
    await tester.binding.setSurfaceSize(const Size(390, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pump();
    expect(game.isAttached, isTrue);
    expect(game.clearedGates.value, gateCount);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pause clears held input and the landscape board stays square', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(520, 260));
    await loadMazeSprites(tester);
    await tester.pumpWidget(
      MaterialApp(home: const GameScreen(levelId: _levelId)),
    );
    await _finishRouteTransition(tester);
    final game = _villageGame(tester);
    final board = find.byType(GameWidget<FlameGame>);
    final right = find.byIcon(Icons.keyboard_arrow_right);
    expect(tester.getSize(board).aspectRatio, closeTo(1, 0.001));
    expect(tester.getRect(board).right, lessThan(tester.getRect(right).left));
    expect(tester.getSize(right).width, greaterThanOrEqualTo(48));

    final finger = await tester.startGesture(tester.getCenter(right));
    await tester.pump();
    final start = game.kid!.position.x;
    await tester.pump(const Duration(milliseconds: 130));
    expect(game.kid!.position.x, greaterThan(start));
    await tester.tap(find.byTooltip('ផ្អាក'));
    await tester.pump();
    final pausedAt = game.kid!.position.x;
    await tester.pump(const Duration(seconds: 1));
    expect(game.paused, isTrue);
    expect(game.kid!.position.x, pausedAt);
    expect(game.movement.direction.x, 0);

    await tester.tap(find.byTooltip('បន្តលេង'));
    await tester.pump(const Duration(milliseconds: 130));
    expect(game.paused, isFalse);
    expect(game.kid!.position.x, pausedAt);
    await finger.up();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    expect(game.movement.direction.x, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    expect(game.movement.direction.x, 0);

    final disposing = await tester.startGesture(tester.getCenter(right));
    expect(game.movement.direction.x, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(game.movement.direction.x, 0);
    await disposing.up();
    expect(tester.takeException(), isNull);
  });

  testWidgets('River Crossing validates gate rewards and freezes on capture', (
    tester,
  ) async {
    await loadMazeSprites(tester);
    final config = riverCrossingLevel;
    var puzzleId = 'round-1';
    var score = 160;
    var correct = false;
    final game = VillageTrailGame(
      levelId: secondLevelId,
      requestPuzzle: (request) async => PuzzleCompletionEvent(
        levelId: request.levelId,
        puzzleId: puzzleId,
        puzzleType: request.puzzleType,
        difficulty: request.difficulty,
        vocabularyId: request.configuration.targetVocabularyId!,
        isCompleted: true,
        isCorrect: correct,
        attempts: 1,
        hintsUsed: 0,
        score: score,
      ),
    );

    await tester.pumpWidget(MaterialApp(home: GameWidget(game: game)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    final player = game.kid!;
    final tiger = game.tigers.single;
    final tile = game.size.x / config.cols;
    final spawn = player.position.clone();
    expect(game.remainingLives, 1);
    expect(game.puzzleScore.value, 0);
    expect(tiger.spawnPosition, Vector2(7.5 * tile, 3.5 * tile));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump(const Duration(seconds: 1));

    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    expect(player.position.x, tile + player.collisionSize.x / 2);
    expect(tiger.position, isNot(tiger.spawnPosition));
    expect(
      game.walls.overlaps(
        tiger.position.x,
        tiger.position.y,
        tiger.collisionSize.x,
        tiger.collisionSize.y,
      ),
      isFalse,
    );

    Future<void> visit(int index) async {
      player.position.setFrom(spawn);
      await tester.pump(const Duration(milliseconds: 16));
      final gate = config.puzzleGates[index].location;
      player.position.setValues(
        (gate.col + 0.5) * tile,
        (gate.row + 0.5) * tile,
      );
      await tester.pump(const Duration(milliseconds: 16));
    }

    await visit(0);
    expect(game.puzzleScore.value, 0);
    correct = true;
    await visit(0);
    await visit(0);
    expect(game.puzzleScore.value, 160);
    await visit(1); // Reuse the first puzzle ID at a different gate.
    expect(game.clearedGates.value, 1);
    expect(game.puzzleScore.value, 160);
    puzzleId = 'round-2';
    score = -20;
    await visit(1);
    expect(game.puzzleScore.value, 160);
    expect(game.clearedGates.value, 1);
    score = 160;
    await visit(1);
    expect(game.puzzleScore.value, 320);
    player.position.setFrom(game.elephantGoal!.position);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.outcome, isNull);

    final events = <LevelOutcome>[];
    game.outcomes.listen(events.add);
    game.pauseEngine();
    tiger.position.setFrom(player.position);
    await tester.pump(const Duration(seconds: 1));
    expect(game.remainingLives, 1);
    game.resumeEngine();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    await visit(2);
    expect(events, [LevelOutcome.tigerCaughtKid]);
    expect(game.remainingLives, 0);
    expect(player.enabled, isFalse);
    expect(tiger.enabled, isFalse);
    expect(game.puzzleScore.value, 320);

    game.retry();
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.remainingLives, 1);
    expect(game.puzzleScore.value, 0);
    expect(game.clearedGates.value, 0);
    expect(game.elephantGoal!.visitor, isNull);
    final bridge = config.puzzleGates.first.tilesToReveal.first;
    final x = (bridge.col + 0.5) * tile;
    final y = (bridge.row + 0.5) * tile;
    expect(game.walls.overlaps(x, y, 1, 1), isTrue);
    puzzleId = 'round-1';
    await visit(0);
    expect(game.puzzleScore.value, 160);
    expect(game.walls.overlaps(x, y, 1, 1), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('all gates unlock paths and the elephant triggers Victory', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(640, 320));
    await loadMazeSprites(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          levelId: _levelId,
          puzzleAdapter: _vocabularyAdapter(),
        ),
      ),
    );
    await _finishRouteTransition(tester);
    final game = _villageGame(tester);

    final config = villageTrailLevel;
    final tileSize = game.size.x / config.cols;
    Vector2 center(GridCoord cell) =>
        Vector2((cell.col + 0.5) * tileSize, (cell.row + 0.5) * tileSize);

    // Check the goal detector before the final path opens, then restore spawn.
    final player = game.kid!;
    final goal = game.elephantGoal!;
    player.position.setFrom(goal.position);
    goal.update(0);
    expect(goal.reached, isFalse);
    expect(game.outcome, isNull);
    player.position.setFrom(center(config.kidSpawn));

    // The separate loss test exercises the moving tiger. Hold its patrol here
    // so this test can verify the complete route through the walls and gates.
    game.tigers.single.enabled = false;
    Future<void> walkTo(GridCoord cell) async {
      final delta = center(cell) - game.kid!.position;
      final horizontal = delta.x.abs() >= delta.y.abs();
      final distance = horizontal ? delta.x : delta.y;
      final direction = switch ((horizontal, distance > 0)) {
        (true, true) => MovementDirection.right,
        (true, false) => MovementDirection.left,
        (false, true) => MovementDirection.down,
        (false, false) => MovementDirection.up,
      };
      game.movement.setTouchDirections([direction]);
      await tester.pump();
      await tester.pump(
        Duration(
          milliseconds: (distance.abs() * 1000 / game.movement.walkSpeed)
              .round(),
        ),
      );
      game.movement.setTouchDirections(const []);
      await _finishRouteTransition(tester);
      expect((game.kid!.position - center(cell)).length, lessThan(2));
    }

    const approaches = [
      <GridCoord>[],
      [GridCoord(1, 5), GridCoord(3, 5), GridCoord(3, 4), GridCoord(5, 4)],
      [GridCoord(5, 7), GridCoord(7, 7)],
    ];
    for (var i = 0; i < config.puzzleGates.length; i++) {
      final gate = config.puzzleGates[i];
      final path = center(gate.tilesToReveal.first);
      expect(game.walls.overlaps(path.x, path.y, 1, 1), isTrue);
      for (final cell in approaches[i]) {
        await walkTo(cell);
      }
      await walkTo(gate.location);
      expect(game.paused, isTrue);
      expect(find.byType(WordMatchingWidget), findsOneWidget);
      await _solveWordMatching(tester);
      await tester.binding.handlePopRoute();
      await _finishRouteTransition(tester);
      expect(game.paused, isFalse);
      expect(game.walls.overlaps(path.x, path.y, 1, 1), isFalse);
      expect(
        find.text(['ច្រក ១ / ៣', 'ច្រក ២ / ៣', 'ច្រក ៣ / ៣'][i]),
        findsOneWidget,
      );
    }

    await walkTo(config.elephantGoal);
    expect(game.outcome, LevelOutcome.elephantReached);
    expect(game.paused, isTrue);
    expect(find.text('ជ័យជម្នះ'), findsOneWidget);
    expect(find.text('បានបញ្ចប់កម្រិតទី១'), findsOneWidget);
    expect(find.text('កម្រិតបន្ទាប់'), findsNothing);
    expect(tester.takeException(), isNull);

    var oldOutcomeStreamClosed = false;
    game.outcomes.listen((_) {}, onDone: () => oldOutcomeStreamClosed = true);
    await tester.tap(find.text('លេងម្ដងទៀត'));
    await _finishRouteTransition(tester);
    final replay = _villageGame(tester);
    expect(replay, isNot(same(game)));
    expect(oldOutcomeStreamClosed, isTrue);
    expect(replay.kid!.position, center(config.kidSpawn));
    expect(replay.outcome, isNull);
    expect(find.text('ច្រក ០ / ៣'), findsOneWidget);
    final locked = center(config.puzzleGates.first.tilesToReveal.first);
    expect(replay.walls.overlaps(locked.x, locked.y, 1, 1), isTrue);
    expect(find.text('ជ័យជម្នះ'), findsNothing);
  });

  testWidgets('tiger catch supports Retry, Levels, Back, and Home', (
    tester,
  ) async {
    await loadMazeSprites(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => Scaffold(
                    body: FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const GameScreen(levelId: _levelId),
                        ),
                      ),
                      child: const Text('Open Level 1'),
                    ),
                  ),
                ),
              ),
              child: const Text('Test Home'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Test Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Level 1'));
    await _finishRouteTransition(tester);

    Future<VillageTrailGame> catchKid() async {
      final game = _villageGame(tester);
      final arrow = find.byIcon(Icons.keyboard_arrow_right);
      final finger = await tester.startGesture(tester.getCenter(arrow));
      expect(game.movement.direction.x, 1);
      game.kid!.position.setFrom(game.tigers.single.position);
      await _finishRouteTransition(tester);
      expect(game.outcome, LevelOutcome.tigerCaughtKid);
      expect(game.paused, isTrue);
      expect(game.movement.direction.x, 0);
      expect(find.text('ល្បែងបានបញ្ចប់'), findsOneWidget);
      await finger.cancel();
      return game;
    }

    final firstGame = await catchKid();
    await tester.tap(find.text('សាកម្ដងទៀត'));
    await _finishRouteTransition(tester);
    expect(find.text('ល្បែងបានបញ្ចប់'), findsNothing);
    expect(_villageGame(tester), isNot(same(firstGame)));
    await catchKid();

    await tester.tap(find.text('ជ្រើសរើសកម្រិត'));
    await tester.pumpAndSettle();
    expect(find.text('Open Level 1'), findsOneWidget);
    expect(find.byType(GameScreen, skipOffstage: false), findsNothing);

    await tester.tap(find.text('Open Level 1'));
    await _finishRouteTransition(tester);
    await catchKid();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Open Level 1'), findsOneWidget);
    expect(find.byType(LevelResultDialog), findsNothing);

    await tester.tap(find.text('Open Level 1'));
    await _finishRouteTransition(tester);
    await catchKid();
    await tester.tap(find.text('ទំព័រដើម'));
    await tester.pumpAndSettle();
    expect(find.text('Test Home'), findsOneWidget);
    expect(find.byType(GameScreen, skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final outcome in LevelOutcome.values) {
    testWidgets('Flutter shows ${outcome.name} and stops gameplay', (
      tester,
    ) async {
      final game = _OutcomeGame();
      final launchPuzzle = await _mountGame(tester, game);
      final competingPuzzle = launchPuzzle(_request);
      game.reportOutcome(outcome);
      for (final otherOutcome in LevelOutcome.values.where(
        (it) => it != outcome,
      )) {
        game.reportOutcome(otherOutcome);
      }
      await _finishRouteTransition(tester);

      expect(await competingPuzzle, isNull);
      expect(game.paused, isTrue);
      expect(find.byType(KhmerPuzzleScreen), findsNothing);
      final dialog = find.byType(LevelResultDialog);
      expect(dialog, findsOneWidget);
      final route = ModalRoute.of(tester.element(dialog));
      expect(route, isA<DialogRoute<LevelResultAction>>());
      expect(route!.isCurrent, isTrue);
      await tester.tapAt(const Offset(8, 8));
      await tester.binding.handlePopRoute();
      await _finishRouteTransition(tester);
      expect(dialog, findsOneWidget);
      final (status, otherStatus) = switch (outcome) {
        LevelOutcome.tigerCaughtKid => (
          'ខ្លាចាប់កុមារបានហើយ។',
          'កុមារបានទៅដល់ដំរីហើយ។',
        ),
        LevelOutcome.elephantReached => (
          'កុមារបានទៅដល់ដំរីហើយ។',
          'ខ្លាចាប់កុមារបានហើយ។',
        ),
      };
      expect(find.text(status), findsOneWidget);
      expect(find.text(otherStatus), findsNothing);
    });
  }

  testWidgets('a level outcome replaces the puzzle and discards its result', (
    tester,
  ) async {
    final game = _OutcomeGame();
    final launchPuzzle = await _mountGame(
      tester,
      game,
      adapter: _vocabularyAdapter(),
    );
    final puzzle = launchPuzzle(_request);
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsOneWidget);
    await _submitAnswer(tester, 'ខ្លា');

    game.reportOutcome(LevelOutcome.elephantReached);
    await _finishRouteTransition(tester);
    await _finishRouteTransition(tester);

    expect(await puzzle, isNull);
    expect(game.paused, isTrue);
    expect(find.byType(KhmerPuzzleScreen, skipOffstage: false), findsNothing);
    expect(find.text('កុមារបានទៅដល់ដំរីហើយ។'), findsOneWidget);
  });

  for (final solve in [true, false]) {
    testWidgets(
      solve
          ? 'game receives a solved puzzle'
          : 'game receives exhausted attempts',
      (tester) async {
        final game = FlameGame();
        final launchPuzzle = await _mountGame(
          tester,
          game,
          adapter: _vocabularyAdapter(),
        );

        final completions = <PuzzleCompletionEvent?>[];
        launchPuzzle(_request).then(completions.add);
        await tester.pumpAndSettle();

        expect(game.paused, isTrue);
        expect(await launchPuzzle(_request), isNull);
        expect(find.byType(KhmerPuzzleScreen), findsOneWidget);

        final puzzle = tester
            .widget<PictureMatchingWidget>(find.byType(PictureMatchingWidget))
            .puzzle!;
        final wrongChoices = puzzle.prompt.options
            .where((option) => option.label != 'ខ្លា')
            .toList();
        final maxAttempts = puzzle.prompt.maxAttempts;
        if (solve) {
          await _submitAnswer(tester, wrongChoices.first.label);
          await _submitAnswer(tester, 'ខ្លា');
        } else {
          for (var attempt = 0; attempt < maxAttempts; attempt++) {
            await _submitAnswer(
              tester,
              wrongChoices[attempt % wrongChoices.length].label,
            );
          }
        }

        final submit = find.ancestor(
          of: find.text('Submit Answer'),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton),
        );
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        await tester.binding.handlePopRoute();
        await _finishRouteTransition(tester);

        expect(completions, hasLength(1));
        final event = completions.single;
        expect(event?.levelId, _levelId);
        expect(event?.vocabularyId, 'tiger');
        expect(event?.isCompleted, isTrue);
        expect(event?.isCorrect, solve);
        expect(event?.attempts, solve ? 2 : maxAttempts);
        expect(game.paused, isFalse);
        expect(find.byType(KhmerPuzzleScreen), findsNothing);
        expect(
          solve
              ? find.text('ដោះស្រាយល្បែងផ្គុំបានហើយ!')
              : find.textContaining('អស់ឱកាសហើយ'),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('game rejects a puzzle for a different level', (tester) async {
    final game = FlameGame();
    final launchPuzzle = await _mountGame(tester, game);
    final result = await launchPuzzle(
      const PuzzleRequest(
        levelId: 'level_02',
        puzzleType: PuzzleType.pictureMatching,
        difficulty: PuzzleDifficulty.easy,
      ),
    );
    await _finishRouteTransition(tester);

    expect(result, isNull);
    expect(game.paused, isFalse);
    expect(find.byType(KhmerPuzzleScreen), findsNothing);
    expect(find.text('មិនអាចបើកល្បែងផ្គុំនៅកម្រិតនេះបានទេ។'), findsOneWidget);
  });

  testWidgets('missing puzzle data can be retried or closed', (tester) async {
    final game = FlameGame();
    final launchPuzzle = await _mountGame(
      tester,
      game,
      adapter: PuzzleIntegrationAdapter(
        repository: KhmerPuzzleRepository(
          loader: KhmerVocabularyLoader(
            assetBundle: _MissingVocabularyBundle(),
          ),
        ),
      ),
    );
    game.pauseEngine();

    final completions = <PuzzleCompletionEvent?>[];
    launchPuzzle(_request).then(completions.add);
    await tester.pumpAndSettle();
    final message = find.text(
      'The bundled Khmer vocabulary could not be loaded.',
    );
    expect(message, findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);

    await tester.tap(find.text('Close'));
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsNothing);
    expect(completions, [null]);
    expect(game.paused, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed game load displays a recovery message', (tester) async {
    await _mountGame(tester, _MissingLevelGame());
    expect(
      find.text('មិនអាចបើកកម្រិតនេះបានទេ។ សូមត្រឡប់ក្រោយ រួចសាកម្ដងទៀត។'),
      findsOneWidget,
    );
  });
}
