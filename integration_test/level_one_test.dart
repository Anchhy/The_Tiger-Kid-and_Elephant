import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/main.dart' as app;
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';
import 'package:tiger_kid_elephant/ui/direction_pad.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Level 1 touch controls, gates, victory, and game over', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();
    expect(find.text('ជ្រើសរើសកម្រិត'), findsOneWidget);
    final progress = LevelProgress.local();
    final before = await progress.loadProgress();
    expect(
      find.byIcon(Icons.lock_outline),
      findsNWidgets(levelIds.length - before.highestUnlockedLevel),
    );

    await tester.tap(find.text('កម្រិតទី១'));
    final scene = find.byType(GameWidget<FlameGame>);
    await _pumpUntil(tester, () => scene.evaluate().length == 1, 'កម្រិតទី១');
    var game =
        tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
    await _pumpUntil(
      tester,
      () => game.kid?.isMounted == true && game.tigers.single.isMounted,
      'the player and tiger sprites',
    );
    expect(
      (await progress.loadProgress()).completedLevels,
      before.completedLevels,
    );

    expect(find.text('ច្រក ០ / ៣'), findsOneWidget);
    final rightArrow = find.byIcon(Icons.keyboard_arrow_right);
    final quickTap = await tester.startGesture(tester.getCenter(rightArrow));
    expect(game.movement.direction.x, 1);
    await quickTap.up();
    expect(game.movement.direction.x, 0);

    final cancelled = await tester.startGesture(tester.getCenter(rightArrow));
    final spawnX = game.kid!.position.x;
    await _pumpUntil(
      tester,
      () => game.kid!.position.x > spawnX + 8,
      'the held touch to move the player',
    );
    await cancelled.cancel();
    final stoppedX = game.kid!.position.x;
    await tester.pump(const Duration(milliseconds: 150));
    expect(game.kid!.position.x, stoppedX);

    final heldDuringPause = await tester.startGesture(
      tester.getCenter(rightArrow),
    );
    await tester.tap(find.byTooltip('ផ្អាក'));
    await tester.pump();
    expect(game.paused, isTrue);
    expect(game.movement.direction.x, 0);
    await tester.tap(find.byTooltip('បន្តលេង'));
    await tester.pump();
    expect(game.paused, isFalse);
    expect(game.movement.direction.x, 0);
    await heldDuringPause.up();

    const config = level1VillageTrailConfig;
    final tileSize = game.size.x / config.cols;
    final firstGateX = (config.puzzleGates.first.location.col + 0.5) * tileSize;
    final matching = find.byType(WordMatchingWidget);
    final solved = find.text('ដោះស្រាយល្បែងផ្គុំបានហើយ!');
    bool gatesShown(int count) =>
        find.text('ច្រក ${khmerNumber(count)} / ៣').evaluate().length == 1;
    bool puzzleReady() =>
        matching.evaluate().isNotEmpty &&
        tester.widget<WordMatchingWidget>(matching).puzzle != null;

    Future<void> walkTo(IconData arrow, GridCoord cell) {
      final x = (cell.col + 0.5) * tileSize;
      final y = (cell.row + 0.5) * tileSize;
      bool reached() {
        if (!game.isPlaying) return true;
        final position = game.kid!.position;
        return switch (arrow) {
          Icons.keyboard_arrow_left => position.x <= x,
          Icons.keyboard_arrow_right => position.x >= x,
          Icons.keyboard_arrow_up => position.y <= y,
          _ => position.y >= y,
        };
      }

      return _walk(tester, arrow, reached, 'the player to reach $cell');
    }

    await _walk(tester, Icons.keyboard_arrow_right, () {
      if (!game.paused) return false;
      expect(game.movement.direction.x, 0);
      expect(game.movement.direction.y, 0);
      return true;
    }, 'the checkpoint to open');
    await _pumpUntil(tester, puzzleReady, 'the word matching puzzle');
    expect(find.text('ផ្គូផ្គងពាក្យ'), findsOneWidget);
    expect(find.text('និយមន័យ'), findsOneWidget);
    await _tapOption(tester, 'តម្រុយ (៣/៣)');
    final hint = tester.widget<PuzzleHintBanner>(find.byType(PuzzleHintBanner));
    expect(hint.hintText, contains('ព្យាង្គ'));
    _expectKhmerText();

    final close = find.byTooltip('បិទ');
    await tester.ensureVisible(close);
    await tester.pump();
    await tester.tap(close);
    await _pumpUntil(tester, () => !game.paused, 'gameplay to resume');
    expect(matching, findsNothing);
    expect(solved, findsNothing);

    bool leftOfCheckpoint() => game.kid!.position.x < firstGateX - 38;
    await _walk(
      tester,
      Icons.keyboard_arrow_left,
      leftOfCheckpoint,
      'the player to leave the checkpoint',
    );
    await _walk(
      tester,
      Icons.keyboard_arrow_right,
      () => game.paused,
      'the checkpoint to reopen',
    );
    await _pumpUntil(tester, puzzleReady, 'the retried word matching puzzle');

    await _solveAndReturn(tester, matching);
    await _pumpUntil(
      tester,
      () => !game.paused && solved.evaluate().isNotEmpty && gatesShown(1),
      'gameplay to resume with the solved puzzle status',
    );

    await _walk(
      tester,
      Icons.keyboard_arrow_left,
      leftOfCheckpoint,
      'the player to leave the solved checkpoint',
    );
    await _walk(
      tester,
      Icons.keyboard_arrow_right,
      () => game.kid!.position.x > firstGateX + 82,
      'the player to pass the solved checkpoint',
    );
    expect(matching, findsNothing);

    await walkTo(Icons.keyboard_arrow_right, const GridCoord(1, 5));
    final tiger = game.tigers.single;
    final lastWaypoint = config.tigers.single.patrolWaypoints.last;
    // Cross the patrol loop after the tiger turns west along its bottom edge.
    await _pumpUntil(
      tester,
      () =>
          tiger.brain.patrolIndex == 0 &&
          tiger.position.x >= lastWaypoint.col * tileSize,
      'the tiger to leave the crossing',
      timeout: const Duration(seconds: 15),
    );
    await walkTo(Icons.keyboard_arrow_down, const GridCoord(3, 5));
    await walkTo(Icons.keyboard_arrow_left, const GridCoord(3, 4));
    await walkTo(Icons.keyboard_arrow_down, const GridCoord(5, 4));

    await _walk(
      tester,
      Icons.keyboard_arrow_right,
      puzzleReady,
      'the second gate to open',
    );
    await _solveAndReturn(tester, matching);
    await _pumpUntil(
      tester,
      () => !game.paused && gatesShown(2),
      'the second path to open',
    );
    await walkTo(Icons.keyboard_arrow_right, const GridCoord(5, 7));
    await walkTo(Icons.keyboard_arrow_down, const GridCoord(7, 7));

    await _walk(
      tester,
      Icons.keyboard_arrow_left,
      puzzleReady,
      'the final gate to open',
    );
    await _solveAndReturn(tester, matching);
    await _pumpUntil(
      tester,
      () => !game.paused && gatesShown(3),
      'all gates cleared',
    );
    await _walk(
      tester,
      Icons.keyboard_arrow_left,
      () => find.text('ជ័យជម្នះ').evaluate().isNotEmpty,
      'ជ័យជម្នះ',
    );
    expect(game.paused, isTrue);
    expect(game.puzzleScore.value, greaterThan(0));
    expect(game.movement.direction.x, 0);
    await _pumpUntil(
      tester,
      () => find.text('កំពុងរក្សាទុកវឌ្ឍនភាព…').evaluate().isEmpty,
      'the victory save to finish',
    );
    expect(find.text('មិនអាចរក្សាទុកវឌ្ឍនភាពបានទេ។'), findsNothing);
    final won = await progress.loadProgress();
    expect(won.isCompleted(firstLevelId), isTrue);
    expect(won.isUnlocked('level_02'), isTrue);
    expect(won.lastPlayedLevel, firstLevelId);
    expect(
      won.bestScores[firstLevelId],
      greaterThanOrEqualTo(game.puzzleScore.value!),
    );
    if (before.bestScores[firstLevelId] case final previousBest?) {
      expect(won.bestScores[firstLevelId], greaterThanOrEqualTo(previousBest));
    }

    final completedGame = game;
    await tester.tap(find.text('លេងម្ដងទៀត'));
    await _pumpUntil(tester, () {
      final current = tester.widget<GameWidget<FlameGame>>(scene).game;
      return current is VillageTrailGame &&
          current != completedGame &&
          current.kid?.isMounted == true &&
          current.tigers.single.isMounted;
    }, 'the new attempt');
    game =
        tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
    expect(find.text('ច្រក ០ / ៣'), findsOneWidget);

    Future<void> catchKid() async {
      await _walk(
        tester,
        Icons.keyboard_arrow_right,
        puzzleReady,
        'the first gate to open',
      );
      await _solveAndReturn(tester, matching);
      await _pumpUntil(tester, () => !game.paused, 'the first path to open');
      await walkTo(Icons.keyboard_arrow_right, const GridCoord(1, 5));
      await walkTo(Icons.keyboard_arrow_down, const GridCoord(3, 5));
      // Wait in the open crossing for the patrolling tiger to spot the Kid.
      await _pumpUntil(
        tester,
        () => find.text('ល្បែងបានបញ្ចប់').evaluate().isNotEmpty,
        'ល្បែងបានបញ្ចប់',
        timeout: const Duration(seconds: 15),
      );
      expect(game.paused, isTrue);
    }

    await catchKid();
    final lostGame = game;
    await tester.tap(find.text('សាកម្ដងទៀត'));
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
    await tester.tap(find.text('ទំព័រដើម').last);
    await tester.pumpAndSettle();
    expect(find.text('ចាប់ផ្ដើមលេង'), findsOneWidget);
    expect(find.byType(GameScreen), findsNothing);
    expect((await progress.loadProgress()).encode(), won.encode());

    await tester.pumpWidget(const SizedBox.shrink());
    await app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();
    expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsOneWidget);
    expect(find.text('បានដោះសោ\nមិនទាន់អាចលេង'), findsOneWidget);
    await tester.tap(find.text('កម្រិតទី២'));
    await tester.pumpAndSettle();
    expect(find.byType(GameWidget<FlameGame>), findsNothing);
  });
}

Future<void> _solveAndReturn(WidgetTester tester, Finder matching) async {
  final puzzle = tester.widget<WordMatchingWidget>(matching).puzzle!;
  expect(puzzle.answerKey.expectedPairs, hasLength(3));
  for (final pair in puzzle.answerKey.expectedPairs.entries) {
    final word = puzzle.prompt.options.singleWhere(
      (option) => option.id == pair.key,
    );
    final meaning = puzzle.prompt.rightOptions.singleWhere(
      (option) => option.id == pair.value,
    );
    expect(
      meaning.label,
      puzzle.answerKey.itemsByOptionId[pair.key]!.definitionKm,
    );
    await _tapOption(tester, word.label);
    await _tapOption(tester, meaning.label);
  }

  expect(find.text('គូដែលបានផ្គូផ្គង: ៣/៣'), findsOneWidget);
  _expectKhmerText();
  await tester.tap(find.text('ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង'));
}

void _expectKhmerText() {
  final latin = RegExp(r'[A-Za-z]');
  final english = find.byType(Text).evaluate().where((element) {
    final text = element.widget as Text;
    return latin.hasMatch(text.data ?? text.textSpan?.toPlainText() ?? '');
  });
  expect(english, isEmpty);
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
  IconData direction,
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
  final arrow = find.byIcon(direction);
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
  String description, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  // Flame schedules frames continuously, so wait for the specific state.
  final timer = Stopwatch()..start();
  while (!ready()) {
    if (timer.elapsed >= timeout) {
      fail('Timed out waiting for $description.');
    }
    await tester.pump(const Duration(milliseconds: 25));
  }
}
