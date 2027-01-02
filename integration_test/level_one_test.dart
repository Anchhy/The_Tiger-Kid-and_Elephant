import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_theme.dart';
import 'package:tiger_kid_elephant/features/gameplay/maze_skin.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/main.dart' as app;
import 'package:tiger_kid_elephant/screens/credits_screen.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/services/game_audio.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';
import 'package:tiger_kid_elephant/ui/direction_pad.dart';

// Cached sprites can mount before the route stops sliding into place.
// Wait for its final touch coordinates before starting a gesture.
bool _routeReady(WidgetTester tester, Finder scene) =>
    ModalRoute.of(tester.element(scene))?.animation?.isCompleted == true;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('offline cues, mute and Level 1 audio feedback', (tester) async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    final progress = LevelProgress.local();
    final before = await progress.loadProgress();
    final effects = _ObservedEffects();
    final audio = GameAudio.local(player: effects);
    await audio.initialize();
    expect(effects.ready, unorderedEquals(GameCue.values));
    final previousMute = audio.muted;
    await audio.setMuted(false);
    await tester.pumpWidget(
      app.TigerKidElephantApp(progress: progress, audio: audio),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('សំឡេងបើក'));
    await tester.pumpAndSettle();
    expect(audio.muted, isTrue);
    // Wait for the preference write started by the tap.
    await audio.setMuted(true);
    final reopened = GameAudio.local(player: _ObservedEffects());
    await reopened.initialize();
    expect(reopened.muted, isTrue);
    reopened.dispose();
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();

    final scene = find.byType(GameWidget<FlameGame>);
    VillageTrailGame current() =>
        tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
    // Play Level 1 muted first, which must stay silent and ends by turning
    // sound back on, then with sound, which must play the cues. Backing out
    // after one gate leaves campaign progress unchanged.
    for (final muted in [true, false]) {
      await _tapOption(tester, levelTitleKm(1));
      await _pumpUntil(
        tester,
        () =>
            scene.evaluate().isNotEmpty &&
            current().kid?.isMounted == true &&
            current().tigers.single.isMounted &&
            _routeReady(tester, scene),
        'level 1 audio run',
      );
      final game = current();
      expect(game.theme, LevelTheme.classic);
      expect(game.skin, MazeSkin.hall);
      expect(game.levelId, firstLevelId);
      expect(find.text('ជីវិត ១'), findsOneWidget);
      expect(find.text('ពិន្ទុ ០'), findsOneWidget);
      final kid = game.kid!;
      final tiger = game.tigers.single.position.clone();
      final up = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.keyboard_arrow_up)),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await up.up();
      expect(
        kid.position.y,
        closeTo(game.size.x / game.level.cols + kid.collisionSize.y / 2, .1),
      );
      expect(game.tigers.single.position, isNot(tiger));
      await _walk(
        tester,
        Icons.keyboard_arrow_right,
        () => game.paused,
        'themed puzzle',
      );
      final matching = find.byType(WordMatchingWidget);
      await _pumpUntil(
        tester,
        () =>
            matching.evaluate().isNotEmpty &&
            _routeReady(tester, matching) &&
            tester.widget<WordMatchingWidget>(matching).puzzle != null,
        'puzzle load',
      );
      expect(
        AngkorPuzzleTheme.of(tester.element(matching)).inkText,
        MazeSkin.hall.dark,
      );
      final puzzle = tester.widget<WordMatchingWidget>(matching).puzzle!;
      final word = puzzle.prompt.options.first;
      final wrong = puzzle.prompt.rightOptions.firstWhere(
        (option) => option.id != puzzle.answerKey.expectedPairs[word.id],
      );
      await _tapOption(tester, word.label);
      await _tapOption(tester, wrong.label);
      expect(find.text('មិនត្រឹមត្រូវទេ។ សូមសាកម្ដងទៀត។'), findsOneWidget);
      expect(game.puzzleScore.value, 0);
      await _solveAndReturn(tester, matching);
      await _pumpUntil(
        tester,
        () => !game.paused && game.clearedGates.value == 1,
        'accepted gate',
      );
      expect(game.puzzleScore.value, greaterThan(0));
      if (muted) {
        expect(effects.played, isEmpty);
        await tester.tap(find.byTooltip('សំឡេងបិទ'));
        await tester.pump();
        expect(audio.muted, isFalse);
      } else {
        await _pumpUntil(
          tester,
          () => effects.played.contains(GameCue.reward),
          'reward audio',
        );
        expect(
          effects.played.where((cue) => cue == GameCue.incorrect),
          hasLength(1),
        );
        expect(
          effects.played.where((cue) => cue == GameCue.correct),
          hasLength(3),
        );
        expect(
          effects.played.where((cue) => cue == GameCue.reward),
          hasLength(1),
        );
      }
      await tester.tap(
        find.descendant(
          of: find.byType(GameScreen),
          matching: find.byTooltip('ថយក្រោយ'),
        ),
      );
      await tester.pumpAndSettle();
    }
    expect((await progress.loadProgress()).encode(), before.encode());
    await audio.setMuted(previousMute);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Village Trail and River Crossing offline campaign', (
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

    if (!before.isUnlocked(secondLevelId)) {
      await tester.tap(find.text(levelTitleKm(2)));
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsNothing);
      expect(find.text('សូមបញ្ចប់កម្រិតទី១ជាមុនសិន។'), findsOneWidget);
    }
    await tester.tap(find.text('កម្រិតទី១'));
    final scene = find.byType(GameWidget<FlameGame>);
    await _pumpUntil(tester, () => scene.evaluate().length == 1, 'កម្រិតទី១');
    var game =
        tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
    await _pumpUntil(
      tester,
      () =>
          game.kid?.isMounted == true &&
          game.tigers.single.isMounted &&
          _routeReady(tester, scene),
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

    final config = MazeLevelLoader.instance.levelFor(firstLevelId);
    final tileSize = game.size.x / config.cols;
    final firstGateX = (config.puzzleGates.first.location.col + 0.5) * tileSize;
    final matching = find.byType(WordMatchingWidget);
    final solved = find.text('ដោះស្រាយល្បែងផ្គុំបានហើយ!');
    bool gatesShown(int count) =>
        find.text('ច្រក ${khmerNumber(count)} / ៣').evaluate().length == 1;
    bool puzzleReady() =>
        matching.evaluate().isNotEmpty &&
        _routeReady(tester, matching) &&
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
      greaterThanOrEqualTo(game.puzzleScore.value),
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
      // (3, 5) is a safe alcove where the Tiger cannot catch the Kid, so step
      // onto the patrol corner and wait there for the Tiger to spot the Kid.
      await walkTo(Icons.keyboard_arrow_left, const GridCoord(3, 4));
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
    expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsWidgets);
    await _playRiverCrossing(tester, progress);
  });

  testWidgets('portrait credits and Levels 3–5 navigation, pause and resume', (
    tester,
  ) async {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    // Exercise the final levels without changing the device's campaign record.
    final progress = LevelProgress(
      read: () async => (record: null, legacy: 4),
      write: (_) async {},
    );
    await tester.pumpWidget(app.TigerKidElephantApp(progress: progress));
    await tester.pumpAndSettle();
    final credits = find.byTooltip(creditsTitle);
    await tester.ensureVisible(credits);
    await tester.tap(credits);
    await tester.pumpAndSettle();
    await _tapOption(tester, 'Game-icons.net · CC BY 3.0');
    await _pumpUntil(
      tester,
      () => find.byType(SelectableText).evaluate().isNotEmpty,
      'offline attribution',
    );
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      contains('delapouite'),
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await _tapOption(tester, 'ចាប់ផ្ដើមលេង');
    await tester.pumpAndSettle();
    for (final number in [3, 4, 5]) {
      await _tapOption(tester, levelTitleKm(number));
      final scene = find.byType(GameWidget<FlameGame>);
      VillageTrailGame current() =>
          tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
      await _pumpUntil(
        tester,
        () =>
            scene.evaluate().isNotEmpty &&
            current().kid?.isMounted == true &&
            _routeReady(tester, scene),
        'level $number',
      );
      final game = current();
      expect(game.levelId, levelIds[number - 1]);
      expect(game.gateCount, 3);
      expect(tester.getSize(scene).shortestSide, greaterThan(100));
      await tester.tap(find.byTooltip('ផ្អាក'));
      await tester.pump();
      expect(game.paused, isTrue);
      expect(
        tester.widget<DirectionPad>(find.byType(DirectionPad)).enabled,
        isFalse,
      );
      await tester.tap(find.byTooltip('បន្តលេង'));
      await tester.pump();
      expect(game.paused, isFalse);
      final start = game.kid!.position.x;
      if (number == 3) {
        await _walk(
          tester,
          Icons.keyboard_arrow_right,
          () => game.kid!.position.x > start + 32,
          'Level 3 movement',
        );
      } else {
        final puzzle = number == 4
            ? find.byType(PictureMatchingWidget)
            : find.byType(SyllableOrderingWidget);
        await _walk(
          tester,
          number == 4 ? Icons.keyboard_arrow_right : Icons.keyboard_arrow_left,
          () => game.paused,
          'Level $number first gate',
        );
        await _pumpUntil(
          tester,
          () => puzzle.evaluate().isNotEmpty && _routeReady(tester, puzzle),
          'Level $number puzzle',
        );
        _expectKhmerText();
        await tester.tap(find.byTooltip('បិទ'));
        await _pumpUntil(tester, () => !game.paused, 'Level $number resume');
        expect(game.clearedGates.value, 0);
      }
      await tester.tap(find.byTooltip('ថយក្រោយ'));
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsNothing);
    }
  });
}

Future<void> _playRiverCrossing(
  WidgetTester tester,
  LevelProgress progress,
) async {
  final before = await progress.loadProgress();
  final scene = find.byType(GameWidget<FlameGame>);
  VillageTrailGame current() =>
      tester.widget<GameWidget<FlameGame>>(scene).game! as VillageTrailGame;
  Future<VillageTrailGame> waitForGame([VillageTrailGame? old]) async {
    await _pumpUntil(
      tester,
      () =>
          scene.evaluate().isNotEmpty &&
          current() != old &&
          current().kid?.isMounted == true &&
          current().tigers.single.isMounted &&
          _routeReady(tester, scene),
      'River Crossing characters',
    );
    final game = current();
    expect(game.levelId, secondLevelId);
    expect(game.remainingLives, 1);
    expect(game.puzzleScore.value, 0);
    expect(game.clearedGates.value, 0);
    expect(find.text('ជីវិត ១'), findsOneWidget);
    expect(find.text('ពិន្ទុ ០'), findsOneWidget);
    return game;
  }

  await tester.tap(find.text(levelTitleKm(2)));
  var game = await waitForGame();
  final config = MazeLevelLoader.instance.levelFor(secondLevelId);
  final tile = game.size.x / config.cols;
  final kid = game.kid!;
  expect(kid.position.x, 1.5 * tile);
  expect(kid.position.y, 1.5 * tile);
  expect(game.tigers.single.spawnPosition!.x, 7.5 * tile);
  expect(game.elephantGoal!.position.y, 7.5 * tile);
  expect(tester.getSize(scene).aspectRatio, closeTo(1, 0.001));

  const up = Icons.keyboard_arrow_up;
  const down = Icons.keyboard_arrow_down;
  const right = Icons.keyboard_arrow_right;
  const left = Icons.keyboard_arrow_left;

  // Hold into the north wall beyond the time it would take to cross a tile.
  final north = await tester.startGesture(tester.getCenter(find.byIcon(up)));
  await tester.pump(const Duration(milliseconds: 900));
  await north.up();
  expect(kid.position.y, closeTo(tile + kid.collisionSize.y / 2, 0.1));
  await tester.tap(find.byTooltip('ផ្អាក'));
  await tester.pump();
  final tigerAtPause = game.tigers.single.position.clone();
  await tester.pump(const Duration(milliseconds: 300));
  expect(game.tigers.single.position, tigerAtPause);
  await tester.tap(find.byTooltip('បន្តលេង'));
  await tester.pump();

  Future<void> move(IconData arrow, int index) async {
    final target = (index + 0.5) * tile;
    await _walk(tester, arrow, () {
      final pos = game.kid!.position;
      return switch (arrow) {
        right => pos.x >= target,
        left => pos.x <= target,
        down => pos.y >= target,
        _ => pos.y <= target,
      };
    }, 'River Crossing $arrow to $index');
  }

  Future<void> solveGate(
    IconData arrow,
    int gate, {
    bool wrongFirst = false,
  }) async {
    final puzzleView = find.byType(SyllableOrderingWidget);
    await _walk(tester, arrow, () => game.paused, 'gate $gate to pause');
    await _pumpUntil(
      tester,
      () =>
          puzzleView.evaluate().isNotEmpty &&
          _routeReady(tester, puzzleView) &&
          tester.widget<SyllableOrderingWidget>(puzzleView).puzzle != null,
      'gate $gate tiles',
    );
    final puzzle = tester.widget<SyllableOrderingWidget>(puzzleView).puzzle!;
    final expected = puzzle.answerKey.expectedSyllables;
    final previous = game.puzzleScore.value;
    final frozenTiger = game.tigers.single.position.clone();
    Future<void> submit(Iterable<String> tiles) async {
      final bank = [...puzzle.prompt.syllableChips];
      for (final tile in tiles) {
        final index = bank.indexOf(tile);
        expect(index, isNonNegative);
        bank[index] = '';
        final button = find.byKey(ValueKey('bank_$index'));
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pump();
      }
      await _tapOption(tester, 'ពិនិត្យចម្លើយ');
    }

    if (wrongFirst) {
      await submit(expected.reversed);
      expect(find.text('មិនត្រឹមត្រូវទេ។ សូមសាកម្ដងទៀត។'), findsOneWidget);
      expect(game.puzzleScore.value, previous);
      await _tapOption(tester, 'រៀបឡើងវិញ');
    }
    await submit(expected);
    expect(game.tigers.single.position, frozenTiger);
    expect(game.remainingLives, 1);
    expect(game.movement.direction, (x: 0.0, y: 0.0));
    await _tapOption(tester, 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង');
    await _pumpUntil(
      tester,
      () => !game.paused && game.clearedGates.value == gate,
      'bridge $gate to open',
    );
    // Medium awards 150 less 20 per retry, plus 10 for a perfect solve.
    final total = previous + (wrongFirst ? 130 : 160);
    expect(game.puzzleScore.value, total);
    await _pumpUntil(
      tester,
      () => find.text('ពិន្ទុ ${khmerNumber(total)}').evaluate().isNotEmpty,
      'HUD score $total',
    );
  }

  await solveGate(right, 1, wrongFirst: true);
  await move(right, 3);
  await move(down, 3);
  await _pumpUntil(
    tester,
    () => find.text('ល្បែងបានបញ្ចប់').evaluate().isNotEmpty,
    'the patrolling Tiger to catch the Kid',
    timeout: const Duration(seconds: 22),
  );
  expect(game.remainingLives, 0);
  expect(game.paused, isTrue);
  expect(find.text('ជីវិត ០'), findsOneWidget);
  expect(game.puzzleScore.value, 130);
  final lost = await progress.loadProgress();
  expect(lost.completedLevels, before.completedLevels);
  expect(lost.bestScores, before.bestScores);

  await _tapOption(tester, 'សាកម្ដងទៀត');
  game = await waitForGame(game);
  await solveGate(right, 1);
  await move(right, 3);
  // Follow the upper bank east while the Tiger travels west on the lower bank.
  await move(down, 3);
  await move(right, 7);
  await move(down, 5);
  await move(left, 3);
  await solveGate(down, 2);
  await move(down, 6);
  await solveGate(right, 3);
  await move(right, 5);
  await move(down, 7);
  await _walk(
    tester,
    right,
    () => find.text('ជ័យជម្នះ').evaluate().isNotEmpty,
    'the Elephant to trigger victory',
  );
  expect(game.elephantGoal!.reached, isTrue);
  expect(game.puzzleScore.value, 480);
  expect(game.remainingLives, 1);
  expect(game.paused, isTrue);
  await _pumpUntil(
    tester,
    () => find.text('កំពុងរក្សាទុកវឌ្ឍនភាព…').evaluate().isEmpty,
    'River Crossing save',
  );
  final saved = await progress.loadProgress();
  expect(saved.isCompleted(secondLevelId), isTrue);
  expect(saved.bestScores[secondLevelId], greaterThanOrEqualTo(480));
  expect(saved.isUnlocked('level_03'), isTrue);
  await _tapOption(tester, 'ជ្រើសរើសកម្រិត');
  await tester.pumpAndSettle();
  expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsNWidgets(2));
  await tester.tap(find.text(levelTitleKm(3)));
  await _pumpUntil(
    tester,
    () =>
        scene.evaluate().isNotEmpty &&
        current().kid?.isMounted == true &&
        current().tigers.single.isMounted &&
        _routeReady(tester, scene),
    'Level 3 characters',
  );
  expect(current().levelId, thirdLevelId);
  await tester.tap(find.byTooltip('ថយក្រោយ'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(levelTitleKm(4)));
  await tester.pumpAndSettle();
  expect(find.text('សូមបញ្ចប់កម្រិតទី៣ជាមុនសិន។'), findsOneWidget);
  // Opening Level 3 records it as the last level played; that is what a cold
  // start must bring back.
  final beforeRestart = await progress.loadProgress();
  expect(beforeRestart.lastPlayedLevel, thirdLevelId);
  expect(beforeRestart.completedLevels, saved.completedLevels);
  expect(beforeRestart.bestScores, saved.bestScores);
  await tester.pumpWidget(const SizedBox.shrink());
  await app.main();
  await tester.pumpAndSettle();
  await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
  await tester.pumpAndSettle();
  expect((await progress.loadProgress()).encode(), beforeRestart.encode());
  expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsNWidgets(2));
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
  await _tapOption(tester, 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង');
}

void _expectKhmerText() {
  final latin = RegExp(r'[A-Za-z]');
  final puzzle = find.byType(KhmerPuzzleScreen);
  expect(puzzle, findsOneWidget);
  final english = find
      .descendant(of: puzzle, matching: find.byType(Text))
      .evaluate()
      .where((element) {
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

/// Records successful native calls without replacing the Android backend.
class _ObservedEffects extends FlameEffects {
  final ready = <GameCue>[];
  final played = <GameCue>[];

  @override
  Future<void> prepare(GameCue cue) async {
    await super.prepare(cue);
    ready.add(cue);
  }

  @override
  Future<void> play(GameCue cue) async {
    await super.play(cue);
    played.add(cue);
  }
}
