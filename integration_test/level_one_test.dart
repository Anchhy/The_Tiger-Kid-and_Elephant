import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/main.dart' as app;
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/ui/direction_pad.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Level 1 touch controls, gates, victory, and game over', (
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
    var game =
        tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
    await _pumpUntil(
      tester,
      () => game.kid?.isMounted == true,
      'the player sprite',
    );

    expect(find.text('0 / 3 gates'), findsOneWidget);
    const config = level1VillageTrailConfig;
    final tileSize = game.size.x / config.cols;
    final firstGateX = (config.puzzleGates.first.location.col + 0.5) * tileSize;
    final matching = find.byType(WordMatchingWidget);
    final solved = find.text('Puzzle solved');
    bool puzzleReady() =>
        matching.evaluate().isNotEmpty &&
        tester.widget<WordMatchingWidget>(matching).puzzle != null;

    await _walk(tester, 1, () => game.paused, 'the checkpoint to open');
    await _pumpUntil(tester, puzzleReady, 'the word matching puzzle');
    expect(find.text('Word Matching'), findsOneWidget);

    final close = find.byTooltip('Close');
    await tester.tap(close);
    await _pumpUntil(tester, () => !game.paused, 'gameplay to resume');
    expect(matching, findsNothing);
    expect(solved, findsNothing);

    bool leftOfCheckpoint() => game.kid!.position.x < firstGateX - 38;
    await _walk(
      tester,
      -1,
      leftOfCheckpoint,
      'the player to leave the checkpoint',
    );
    await _walk(tester, 1, () => game.paused, 'the checkpoint to reopen');
    await _pumpUntil(tester, puzzleReady, 'the retried word matching puzzle');

    await _solveAndClose(tester, matching, close);
    await _pumpUntil(
      tester,
      () =>
          !game.paused &&
          solved.evaluate().isNotEmpty &&
          game.clearedGates.value == 1,
      'gameplay to resume with the solved puzzle status',
    );

    expect(find.text('1 / 3 gates'), findsOneWidget);
    await _walk(
      tester,
      -1,
      leftOfCheckpoint,
      'the player to leave the solved checkpoint',
    );
    await _walk(
      tester,
      1,
      () => game.kid!.position.x > firstGateX + 82,
      'the player to pass the solved checkpoint',
    );
    expect(matching, findsNothing);

    // Place the Kid at the later gates so the test is stable across emulator
    // speeds. Flame still detects each gate, tiger collision and goal arrival.
    for (final gate in config.puzzleGates.skip(1)) {
      game.kid!.position.setValues(
        (gate.location.col + 0.5) * tileSize,
        (gate.location.row + 0.5) * tileSize,
      );
      await _pumpUntil(tester, puzzleReady, 'the next word matching puzzle');
      await _solveAndClose(tester, matching, close);
      await _pumpUntil(tester, () => !game.paused, 'the next path to open');
    }
    await _pumpUntil(
      tester,
      () => game.clearedGates.value == 3,
      'all gates cleared',
    );
    expect(find.text('3 / 3 gates'), findsOneWidget);
    game.kid!.position.setFrom(game.elephantGoal!.position);
    await _pumpUntil(
      tester,
      () => find.text('Victory').evaluate().isNotEmpty,
      'Victory',
    );
    expect(game.paused, isTrue);

    final completedGame = game;
    await tester.tap(find.text('Replay'));
    await _pumpUntil(tester, () {
      final current = tester.widget<GameWidget<FlameGame>>(scene).game;
      return current is VillageTrailGame &&
          current != completedGame &&
          current.kid?.isMounted == true &&
          current.tigers.single.isMounted;
    }, 'the new attempt');
    game =
        tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
    expect(find.text('0 / 3 gates'), findsOneWidget);

    Future<void> catchKid() async {
      game.kid!.position.setFrom(game.tigers.single.position);
      await _pumpUntil(
        tester,
        () => find.text('Game Over').evaluate().isNotEmpty,
        'Game Over',
      );
      expect(game.paused, isTrue);
    }

    await catchKid();
    final lostGame = game;
    await tester.tap(find.text('Retry'));
    await _pumpUntil(tester, () {
      final current = tester.widget<GameWidget<FlameGame>>(scene).game;
      return current is VillageTrailGame &&
          current != lostGame &&
          current.kid?.isMounted == true &&
          current.tigers.single.isMounted;
    }, 'the retried attempt');
    game =
        tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
    await catchKid();
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    expect(find.text('Play Game'), findsOneWidget);
    expect(find.byType(GameScreen), findsNothing);
  });
}

Future<void> _solveAndClose(
  WidgetTester tester,
  Finder matching,
  Finder close,
) async {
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
  int direction,
  bool Function() reached,
  String description,
) async {
  final pad = find.byType(DirectionPad);
  await _pumpUntil(
    tester,
    () =>
        pad.evaluate().length == 1 && tester.widget<DirectionPad>(pad).enabled,
    'the touch controls to be enabled',
  );
  final arrow = find.byIcon(
    direction < 0 ? Icons.keyboard_arrow_left : Icons.keyboard_arrow_right,
  );
  final touch = await tester.startGesture(tester.getCenter(arrow));
  try {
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
