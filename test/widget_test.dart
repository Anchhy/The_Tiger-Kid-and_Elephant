import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/components/maze_scenery.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_theme.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/main.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/services/game_audio.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';
import 'package:tiger_kid_elephant/ui/game_theme.dart';
import 'package:tiger_kid_elephant/ui/level_result_dialog.dart';

import 'features/gameplay/maze_test_assets.dart';
import 'services/recording_effects.dart';

void main() {
  setUpAll(() async {
    preloadTestLevels();
    // Resolve real vocabulary assets outside the widget fake clock.
    await MazeLevelLoader.instance.loadPlayable(firstLevelId);
  });

  late String? stored;
  late int? legacy;
  late int writes;
  late LevelProgress progress;

  setUp(() {
    stored = null;
    legacy = null;
    writes = 0;
    progress = LevelProgress(
      read: () async => (record: stored, legacy: legacy),
      write: (record) async {
        stored = record;
        writes++;
      },
    );
  });

  test('level themes are deterministic and preserve the classic palette', () {
    for (final id in [firstLevelId, secondLevelId, 'level_05', 'unknown']) {
      final theme = LevelTheme.forLevel(id);
      expect(theme, LevelTheme.classic);
      expect(theme.wall, const Color(0xFF34493A));
      expect(theme.floor, const Color(0xFFDBBC78));
    }
    expect(LevelTheme.forLevel('level_03'), LevelTheme.jungle);
    expect(LevelTheme.forLevel('level_04'), LevelTheme.temple);
    expect(
      LevelTheme.forLevel('level_03'),
      same(LevelTheme.forLevel('level_03')),
    );
  });

  testWidgets(
    'temple theme preview keeps real walls and gates without saving',
    (tester) async {
      final classic = await _openLevel(tester, progress);
      final walls = classic.walls.walls;
      final patrolWalls = classic.tigerWalls.walls;
      const theme = LevelTheme.temple;
      await tester.pumpWidget(
        MaterialApp(
          theme: gameTheme(),
          locale: khmerLocale,
          supportedLocales: const [khmerLocale],
          localizationsDelegates: khmerLocalizationDelegates,
          home: GameScreen(
            levelId: firstLevelId,
            puzzleAdapter: MazeLevelLoader.instance.adapter,
            gameFactory: (id, launcher) => VillageTrailGame(
              levelId: id,
              requestPuzzle: launcher,
              previewTheme: theme,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      final game = _activeGame(tester);
      expect(game.levelId, firstLevelId);
      expect(game.theme, theme);
      expect(game.world.children.whereType<MazeScenery>(), hasLength(1));
      expect(game.walls.walls, walls);
      expect(game.tigerWalls.walls, patrolWalls);
      expect(game.gateCount, 3);
      final before = writes;
      await _finishVillage(tester, game);
      await tester.pumpAndSettle();
      expect(find.text('ជ័យជម្នះ'), findsOneWidget);
      expect(writes, before);
      expect(stored, isNull);
    },
  );

  testWidgets('only accepted gates and real victory play once', (tester) async {
    final effects = RecordingEffects();
    final game = await _openLevel(tester, progress, audio: effects.open());
    expect(effects.played, [GameCue.start, GameCue.select]);
    game.reportOutcome(LevelOutcome.elephantReached);
    await tester.pump();
    expect(effects.played, isNot(contains(GameCue.victory)));
    await _finishVillage(tester, game);
    game.reportOutcome(LevelOutcome.elephantReached);
    await tester.pumpAndSettle();
    expect(effects.played.where((cue) => cue == GameCue.reward), hasLength(3));
    expect(effects.played.where((cue) => cue == GameCue.victory), hasLength(1));
    expect(find.text('បានដោះសោកម្រិតទី២'), findsOneWidget);
    expect(find.byKey(const ValueKey('damage-flash')), findsNothing);
  });

  testWidgets('collision flashes once and retry restores input and life', (
    tester,
  ) async {
    final effects = RecordingEffects();
    final game = await _openLevel(tester, progress, audio: effects.open());
    await tester.pump();
    game.kid!.position.setFrom(game.tigers.single.position);
    await tester.pump(const Duration(milliseconds: 16));
    game.reportOutcome(LevelOutcome.tigerCaughtKid);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('damage-flash')), findsOneWidget);
    expect(find.text('ជីវិត ០'), findsOneWidget);
    expect(
      effects.played.where((cue) => cue == GameCue.gameOver),
      hasLength(1),
    );
    expect(game.paused, isTrue);
    await tester.tap(find.text('សាកម្ដងទៀត'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    final retry = _activeGame(tester);
    expect(retry.remainingLives, 1);
    expect(retry.isPlaying, isTrue);
    expect(retry.puzzleScore.value, 0);
    expect(effects.played.last, GameCue.retry);
    expect(find.byKey(const ValueKey('damage-flash')), findsNothing);
    expect(stored, isNull);
  });

  testWidgets('Home and HUD share mute without writing progress', (
    tester,
  ) async {
    await loadMazeSprites(tester);
    final effects = RecordingEffects();
    await tester.pumpWidget(
      TigerKidElephantApp(progress: progress, audio: effects.open()),
    );
    await tester.tap(find.text('សំឡេងបើក'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(levelTitleKm(1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(effects.played, isEmpty);
    await tester.tap(find.byTooltip('សំឡេងបិទ'));
    await tester.pump();
    expect(effects.played, [GameCue.tap]);
    expect(effects.saved, [true, false]);
    expect(writes, 0);
  });

  testWidgets('home screen displays the play button', (tester) async {
    await tester.pumpWidget(TigerKidElephantApp(progress: progress));

    expect(find.text('ខ្លា កុមារ និងដំរី'), findsOneWidget);
    expect(find.text('ចាប់ផ្ដើមលេង'), findsOneWidget);
  });

  testWidgets('only Level 1 can launch gameplay', (tester) async {
    await tester.pumpWidget(TigerKidElephantApp(progress: progress));
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();

    expect(find.text('ជ្រើសរើសកម្រិត'), findsOneWidget);
    expect(find.text('កម្រិតទី១'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(4));
    expect(find.text('បានដោះសោ\nអាចលេងបាន'), findsOneWidget);
    for (var level = 2; level <= 5; level++) {
      final label = find.text(levelTitleKm(level));
      await tester.ensureVisible(label);
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsNothing);
      expect(find.byType(GameWidget<FlameGame>), findsNothing);
      expect(
        find.text('សូមបញ្ចប់${levelTitleKm(level - 1)}ជាមុនសិន។'),
        findsOneWidget,
      );
    }
  });

  testWidgets('selector waits for progress before showing levels', (
    tester,
  ) async {
    final loaded = Completer<({Object? record, Object? legacy})>();
    final delayed = LevelProgress(
      read: () => loaded.future,
      write: (_) async {},
    );
    await tester.pumpWidget(TigerKidElephantApp(progress: delayed));
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('កម្រិតទី១'), findsNothing);
    loaded.complete((record: null, legacy: 1));
    await tester.pumpAndSettle();
    expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(3));
  });

  testWidgets('only reaching the goal after solving all gates saves once', (
    tester,
  ) async {
    final game = await _openLevel(tester, progress);
    expect(stored, isNull);
    game.reportOutcome(LevelOutcome.elephantReached);
    expect(game.outcome, isNull);
    expect(stored, isNull);
    await _finishVillage(tester, game);
    game.reportOutcome(LevelOutcome.elephantReached);
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect((await progress.loadProgress()).highestUnlockedLevel, 2);
    expect(find.byType(LevelResultDialog), findsOneWidget);
    await tester.tap(find.text('ជ្រើសរើសកម្រិត'));
    await tester.pumpAndSettle();

    expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsOneWidget);
    expect(find.text('បានដោះសោ\nអាចលេងបាន'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(3));
    await tester.tap(find.text('កម្រិតទី២'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(_activeGame(tester).levelId, secondLevelId);
    expect(_activeGame(tester).remainingLives, 1);
    expect(_activeGame(tester).puzzleScore.value, 0);
    expect((await progress.loadProgress()).bestScores[firstLevelId], 330);
  });

  testWidgets('victory waits for storage and can retry a failed save', (
    tester,
  ) async {
    final firstSave = Completer<void>();
    final retrySave = Completer<void>();
    var attempts = 0;
    final failing = LevelProgress(
      read: () async => (record: stored, legacy: null),
      write: (record) async {
        await (++attempts == 1 ? firstSave.future : retrySave.future);
        stored = record;
      },
    );
    final game = await _openLevel(tester, failing);
    await _finishVillage(tester, game);
    await tester.pumpAndSettle();

    final levelsAction = find.ancestor(
      of: find.text('ជ្រើសរើសកម្រិត'),
      matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
    );
    expect(find.text('កំពុងរក្សាទុកវឌ្ឍនភាព…'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(levelsAction).onPressed, isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LevelResultDialog), findsOneWidget);

    firstSave.completeError(StateError('Test storage unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('មិនអាចរក្សាទុកវឌ្ឍនភាពបានទេ។'), findsOneWidget);
    expect(stored, isNull);
    await tester.tap(find.text('សាករក្សាទុកម្ដងទៀត'));
    await tester.pumpAndSettle();
    expect(find.text('កំពុងរក្សាទុកវឌ្ឍនភាព…'), findsOneWidget);
    retrySave.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(levelsAction).onPressed, isNotNull);
    await tester.tap(levelsAction);
    await tester.pumpAndSettle();
    expect(find.text('បានដោះសោ\nអាចលេងបាន'), findsOneWidget);
  });

  for (final previouslyCompleted in [false, true]) {
    testWidgets(
      'game over and Retry preserve progress ($previouslyCompleted)',
      (tester) async {
        if (previouslyCompleted) {
          await progress.recordVictory('level_01', score: 300);
        }
        final before = stored;
        final game = await _openLevel(tester, progress);
        game.reportOutcome(LevelOutcome.tigerCaughtKid);
        await tester.pumpAndSettle();
        expect(find.text('ល្បែងបានបញ្ចប់'), findsOneWidget);
        expect(stored, before);
        await tester.tap(find.text('សាកម្ដងទៀត'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        expect(_activeGame(tester), isNot(same(game)));
        expect(stored, before);
        expect(
          (await progress.loadProgress()).highestUnlockedLevel,
          previouslyCompleted ? 2 : 1,
        );
      },
    );
  }

  testWidgets('Level 1 reaches Flame and both back buttons work', (
    tester,
  ) async {
    await tester.pumpWidget(TigerKidElephantApp(progress: progress));
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('កម្រិតទី១'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final screen = tester.widget<GameScreen>(find.byType(GameScreen));
    final game =
        tester
                .widget<GameWidget<FlameGame>>(
                  find.byType(GameWidget<FlameGame>),
                )
                .game
            as VillageTrailGame;
    expect(screen.levelId, 'level_01');
    expect(game.levelId, 'level_01');
    expect(find.text('ច្រក ០ / ៣'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(GameScreen),
        matching: find.byTooltip('ថយក្រោយ'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('ជ្រើសរើសកម្រិត'), findsOneWidget);

    await tester.tap(find.byTooltip('ថយក្រោយ'));
    await tester.pumpAndSettle();
    expect(find.text('ខ្លា កុមារ និងដំរី'), findsOneWidget);
    expect(stored, isNull);
  });
}

Future<VillageTrailGame> _openLevel(
  WidgetTester tester,
  LevelProgress progress, {
  GameAudio? audio,
}) async {
  await loadMazeSprites(tester);
  await tester.pumpWidget(
    TigerKidElephantApp(progress: progress, audio: audio),
  );
  await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('កម្រិតទី១'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return _activeGame(tester);
}

VillageTrailGame _activeGame(WidgetTester tester) =>
    tester
            .widget<GameWidget<FlameGame>>(find.byType(GameWidget<FlameGame>))
            .game!
        as VillageTrailGame;

// Exercise the actual gate and goal detectors with simulated puzzle answers.
Future<void> _finishVillage(WidgetTester tester, VillageTrailGame game) async {
  final level = villageTrailLevel;
  final tile = game.size.x / level.cols;
  game.tigers.single.enabled = false;
  for (final (index, gate) in level.puzzleGates.indexed) {
    game.kid!.position.setValues(
      (gate.location.col + 0.5) * tile,
      (gate.location.row + 0.5) * tile,
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final screen = tester.widget<KhmerPuzzleScreen>(
      find.byType(KhmerPuzzleScreen),
    );
    final answer = PuzzleCompletionEvent(
      levelId: firstLevelId,
      puzzleId: gate.gateId,
      puzzleType: screen.puzzleType,
      difficulty: screen.difficulty,
      vocabularyId: gate.formedWord,
      isCompleted: true,
      isCorrect: true,
      attempts: 1,
      hintsUsed: 0,
      score: 110,
    );
    screen.onCompletionEvent!(answer);
    screen.onCompletionEvent!(answer);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(game.clearedGates.value, index + 1, reason: gate.gateId);
  }
  expect(game.puzzleScore.value, 330);
  game.kid!.position.setFrom(game.elephantGoal!.position);
  await tester.pump(const Duration(milliseconds: 16));
  expect(game.elephantGoal!.reached, isTrue);
}
