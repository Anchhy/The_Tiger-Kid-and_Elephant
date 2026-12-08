import 'dart:io';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';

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

void main() {
  testWidgets('moving onto the preview checkpoint opens the Flutter puzzle', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final image in [
        'characters/kid_idle_map.png',
        'characters/kid_walk_map.png',
        'characters/kid_run.png',
        'levels/level_stele_checkpoint.png',
      ]) {
        await Sprite.load(image);
      }
    });
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          levelId: _levelId,
          puzzleAdapter: _vocabularyAdapter(),
        ),
      ),
    );
    await _finishRouteTransition(tester);
    final game = tester
        .widget<GameWidget<FlameGame>>(find.byType(GameWidget<FlameGame>))
        .game! as LevelPreviewGame;

    Future<void> walk(LogicalKeyboardKey key, Duration duration) async {
      await tester.sendKeyDownEvent(key);
      await tester.pump();
      await tester.pump(duration);
      await tester.sendKeyUpEvent(key);
    }

    await walk(LogicalKeyboardKey.keyD, const Duration(milliseconds: 1600));
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsOneWidget);
    expect(find.byType(WordMatchingWidget), findsOneWidget);
    expect(game.paused, isTrue);

    await tester.binding.handlePopRoute();
    await _finishRouteTransition(tester);
    expect(game.paused, isFalse);
    expect(find.byType(KhmerPuzzleScreen), findsNothing);

    const shortWalk = Duration(milliseconds: 350);
    await walk(LogicalKeyboardKey.keyA, shortWalk);
    await walk(LogicalKeyboardKey.keyD, shortWalk);
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsOneWidget);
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
    await tester.binding.handlePopRoute();
    await _finishRouteTransition(tester);
    expect(game.paused, isFalse);
    expect(find.text('Puzzle solved'), findsOneWidget);

    await walk(LogicalKeyboardKey.keyA, shortWalk);
    await walk(LogicalKeyboardKey.keyD, shortWalk);
    await _finishRouteTransition(tester);
    expect(find.byType(KhmerPuzzleScreen), findsNothing);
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
      await tester.pump();

      expect(await competingPuzzle, isNull);
      expect(game.paused, isTrue);
      expect(find.byType(KhmerPuzzleScreen), findsNothing);
      final (status, otherStatus) = switch (outcome) {
        LevelOutcome.tigerCaughtKid => (
          'The tiger caught the Kid',
          'The Kid reached the elephant',
        ),
        LevelOutcome.elephantReached => (
          'The Kid reached the elephant',
          'The tiger caught the Kid',
        ),
      };
      expect(find.text(status), findsOneWidget);
      expect(find.text(otherStatus), findsNothing);
    });
  }

  testWidgets('dismissing a puzzle cannot resume a finished level', (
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

    game.reportOutcome(LevelOutcome.elephantReached);
    await tester.binding.handlePopRoute();
    await _finishRouteTransition(tester);

    expect(await puzzle, isNull);
    expect(game.paused, isTrue);
    expect(find.text('The Kid reached the elephant'), findsOneWidget);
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
          find.text(solve ? 'Puzzle solved' : 'Puzzle attempts exhausted'),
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
    expect(
      find.text('This puzzle belongs to a different level.'),
      findsOneWidget,
    );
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
      find.text('This level could not be loaded. Go back and try again.'),
      findsOneWidget,
    );
  });
}
