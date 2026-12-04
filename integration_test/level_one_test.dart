import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/main.dart' as app;
import 'package:tiger_kid_elephant/screens/game_screen.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Level 1 checkpoint can be dismissed, retried, and solved', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play Game'));
    await tester.pumpAndSettle();
    expect(find.text('Select Level'), findsOneWidget);

    await tester.tap(find.text('Level 1'));
    final scene = find.byType(GameWidget<FlameGame>);
    await _pumpUntil(tester, () => scene.evaluate().length == 1, 'Level 1');
    final game =
        tester.widget<GameWidget<FlameGame>>(scene).game! as LevelPreviewGame;
    await _pumpUntil(
      tester,
      () => game.kid?.isMounted == true,
      'the player sprite',
    );

    final matching = find.byType(WordMatchingWidget);
    final solved = find.text('Puzzle solved');
    bool puzzleReady() =>
        matching.evaluate().isNotEmpty &&
        tester.widget<WordMatchingWidget>(matching).puzzle != null;

    await _walk(tester, scene, 1, () => game.paused, 'the checkpoint to open');
    await _pumpUntil(tester, puzzleReady, 'the word matching puzzle');
    expect(find.text('Word Matching'), findsOneWidget);

    final close = find.byTooltip('Close');
    await tester.tap(close);
    await _pumpUntil(tester, () => !game.paused, 'gameplay to resume');
    expect(matching, findsNothing);
    expect(solved, findsNothing);

    bool leftOfCheckpoint() => game.kid!.position.x < game.size.x * 0.6;
    await _walk(
      tester,
      scene,
      -1,
      leftOfCheckpoint,
      'the player to leave the checkpoint',
    );
    await _walk(
      tester,
      scene,
      1,
      () => game.paused,
      'the checkpoint to reopen',
    );
    await _pumpUntil(tester, puzzleReady, 'the retried word matching puzzle');

    final puzzle = tester.widget<WordMatchingWidget>(matching).puzzle!;
    expect(puzzle.answerKey.expectedPairs, hasLength(3));
    for (final pair in puzzle.answerKey.expectedPairs.entries) {
      final word = puzzle.prompt.options.singleWhere(
        (option) => option.id == pair.key,
      );
      final meaning = puzzle.prompt.rightOptions.singleWhere(
        (option) => option.id == pair.value,
      );
      await _tapOption(tester, word.label);
      await _tapOption(tester, meaning.label);
    }

    expect(find.text('Pairs matched: 3/3'), findsOneWidget);
    await tester.ensureVisible(close);
    await tester.pump();
    await tester.tap(close);
    await _pumpUntil(
      tester,
      () => !game.paused && solved.evaluate().isNotEmpty,
      'gameplay to resume with the solved puzzle status',
    );

    await _walk(
      tester,
      scene,
      -1,
      leftOfCheckpoint,
      'the player to leave the solved checkpoint',
    );
    await _walk(
      tester,
      scene,
      1,
      () => game.kid!.position.x > game.size.x * 0.85,
      'the player to pass the solved checkpoint',
    );
    expect(matching, findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(GameScreen),
        matching: find.byTooltip('Back'),
      ),
    );
    await _pumpUntil(
      tester,
      () => scene.evaluate().isEmpty,
      'the level selector to return',
    );
    expect(find.text('Select Level'), findsOneWidget);
  });
}

Future<void> _tapOption(WidgetTester tester, String label) async {
  final option = find.text(label);
  await tester.ensureVisible(option);
  await tester.pump();
  await tester.tap(option);
  await tester.pump();
}

Future<void> _walk(
  WidgetTester tester,
  Finder scene,
  int direction,
  bool Function() reached,
  String description,
) async {
  final touch = await tester.startGesture(tester.getCenter(scene));
  try {
    // Cross the drag threshold, then send a delta above Flame's dead zone.
    await touch.moveBy(Offset(30.0 * direction, 0));
    await touch.moveBy(Offset(24.0 * direction, 0));
    await _pumpUntil(tester, reached, description);
  } finally {
    await touch.up();
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() ready,
  String description,
) async {
  // Flame schedules frames continuously, so wait for the specific state.
  final timer = Stopwatch()..start();
  while (!ready()) {
    if (timer.elapsed >= const Duration(seconds: 10)) {
      fail('Timed out waiting for $description.');
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
}
