import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/components/maze_art.dart';
import 'package:tiger_kid_elephant/features/gameplay/components/maze_scenery.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/gameplay/maze_skin.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/services/game_audio.dart';
import 'package:tiger_kid_elephant/ui/game_theme.dart';

import '../features/gameplay/maze_test_assets.dart';
import '../services/recording_effects.dart';

final _levelThree = testLevel(thirdLevelId);

void main() {
  setUpAll(preloadTestLevels);

  test('MazeSkin covers only Levels 1-3 and leaves Levels 4-5 untouched', () {
    expect(MazeSkin.forLevel(1), MazeSkin.hall);
    expect(MazeSkin.forLevel(2), MazeSkin.lake);
    expect(MazeSkin.forLevel(3), MazeSkin.temple);
    expect(MazeSkin.forLevel(4), isNull);
    expect(MazeSkin.forLevel(5), isNull);
    expect(MazeSkin.forLevelId('level_04'), isNull);
    expect(MazeSkin.forLevelId('level_05'), isNull);
  });

  for (final (levelId, config, skin) in [
    (firstLevelId, villageTrailLevel, MazeSkin.hall),
    (secondLevelId, riverCrossingLevel, MazeSkin.lake),
    (thirdLevelId, _levelThree, MazeSkin.temple),
  ]) {
    testWidgets(
      '${skin.nameEn} ($levelId) renders themed HUD, hints, scenery and scroll markers',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await loadMazeSprites(tester);

        final effects = RecordingEffects();
        await tester.pumpWidget(
          AudioScope(
            audio: effects.open(),
            child: MaterialApp(
              theme: gameTheme(),
              locale: khmerLocale,
              supportedLocales: const [khmerLocale],
              localizationsDelegates: khmerLocalizationDelegates,
              home: GameScreen(
                levelId: levelId,
                gameFactory: (id, launcher) => VillageTrailGame(
                  levelId: id,
                  level: config,
                  requestPuzzle: launcher,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();

        final board = find.byType(GameWidget<FlameGame>);
        final game =
            tester.widget<GameWidget<FlameGame>>(board).game!
                as VillageTrailGame;

        expect(game.skin, skin);
        expect(game.world.children.whereType<MazeScenery>(), hasLength(1));
        expect(game.world.children.whereType<MazeEffects>(), hasLength(1));
        expect(
          game.world.children.whereType<MazeForegroundEffects>(),
          hasLength(1),
        );
        expect(
          game.world.children.whereType<ScrollMarker>(),
          hasLength(config.puzzleGates.length),
        );

        // Header, stats, bilingual objective, and level-specific hints.
        expect(find.text(skin.headerCode), findsOneWidget);
        expect(find.text(skin.nameKm), findsOneWidget);
        expect(
          find.text('ច្រក ០ / ${khmerNumber(config.puzzleGates.length)}'),
          findsOneWidget,
        );
        expect(find.text('ពិន្ទុ ០'), findsOneWidget);
        expect(find.text('ជីវិត ១'), findsOneWidget);
        expect(
          find.text(
            'ប្រមូលពាក្យទាំង${khmerNumber(config.puzzleGates.length)} រួចទៅរកដំរី។',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Solve ${config.puzzleGates.length} word puzzles, then reach the elephant.',
          ),
          findsOneWidget,
        );
        expect(find.text(skin.hintKm), findsOneWidget);
        expect(find.text(skin.hintEn), findsOneWidget);

        // Portrait board occupies >= 95% of screen width with square tiles.
        final boardSize = tester.getSize(board);
        expect(boardSize.width, greaterThanOrEqualTo(390 * 0.95));
        expect(boardSize.aspectRatio, closeTo(1.0, 0.001));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'portrait/landscape responsiveness, Swap Side, swipe, Wait, and restart confirmation work cleanly',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await loadMazeSprites(tester);

      final effects = RecordingEffects();
      await tester.pumpWidget(
        AudioScope(
          audio: effects.open(),
          child: MaterialApp(
            theme: gameTheme(),
            locale: khmerLocale,
            supportedLocales: const [khmerLocale],
            localizationsDelegates: khmerLocalizationDelegates,
            home: const GameScreen(levelId: firstLevelId),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      final board = find.byType(GameWidget<FlameGame>);
      final right = find.byIcon(Icons.keyboard_arrow_right);
      final game =
          tester.widget<GameWidget<FlameGame>>(board).game! as VillageTrailGame;

      expect(tester.getRect(board).bottom, lessThan(tester.getRect(right).top));

      // Swap Side flips D-pad between right-handed and left-handed positions.
      final initialRightX = tester.getCenter(right).dx;
      await tester.tap(find.byTooltip('ប្ដូរដៃ'));
      await tester.pump();
      expect(tester.getCenter(right).dx, lessThan(initialRightX));

      // Swipe-to-move advances one tile and Wait stops mid-swipe cleanly.
      final spawnX = game.kid!.position.x;
      await tester.drag(board, const Offset(100, 0));
      await tester.pump(const Duration(milliseconds: 120));
      expect(game.kid!.position.x, greaterThan(spawnX));
      await tester.tap(find.text('ចាំ\nWait'));
      await tester.pump();
      final stoppedX = game.kid!.position.x;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.kid!.position.x, stoppedX);

      // Full swipe finishes one tile step cleanly.
      await tester.drag(board, const Offset(100, 0));
      await tester.pump(const Duration(seconds: 1));
      expect(
        game.kid!.position.x,
        closeTo(stoppedX + game.size.x / game.level.cols, 1.0),
      );

      // Check responsive resizing across compact phone, landscape phone, and desktop.
      for (final viewport in [
        const Size(320, 568),
        const Size(640, 360),
        const Size(1280, 720),
      ]) {
        await tester.binding.setSurfaceSize(viewport);
        await tester.pump();
        expect(game.isAttached, isTrue);
        expect(tester.getSize(board).aspectRatio, closeTo(1.0, 0.001));
        expect(tester.takeException(), isNull);
      }

      // Pause menu and Restart confirmation (Cancel keeps attempt, Confirm restarts).
      await tester.tap(find.byTooltip('ផ្អាក'));
      await tester.pumpAndSettle();
      expect(find.text('បានផ្អាក • Paused'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.restart_alt));
      await tester.pumpAndSettle();
      expect(find.text('ចាប់ផ្ដើមកម្រិតនេះម្ដងទៀត?'), findsOneWidget);
      await tester.tap(find.text('បោះបង់ • Cancel'));
      await tester.pumpAndSettle();
      expect(game.paused, isTrue);

      await tester.tap(find.byIcon(Icons.restart_alt));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'ចាប់ផ្ដើមម្ដងទៀត • Restart'),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      final restarted =
          tester.widget<GameWidget<FlameGame>>(board).game! as VillageTrailGame;
      expect(restarted, isNot(same(game)));
      expect(restarted.kid!.position.x, spawnX);
      expect(game.isAttached, isFalse);

      // Game Over shows themed banner and preserves retry behavior.
      restarted.reportOutcome(LevelOutcome.tigerCaughtKid);
      await tester.pumpAndSettle();
      expect(find.text('សាលដំរី  •  Elephant Hall'), findsOneWidget);
      expect(find.text('ល្បែងបានបញ្ចប់'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Khmer HUD, objectives, and hints render without overflow at 1.5x text scale',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(360, 780));
      await loadMazeSprites(tester);

      for (final (levelId, config, skin) in [
        (firstLevelId, villageTrailLevel, MazeSkin.hall),
        (secondLevelId, riverCrossingLevel, MazeSkin.lake),
        (thirdLevelId, _levelThree, MazeSkin.temple),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: gameTheme(),
            locale: khmerLocale,
            supportedLocales: const [khmerLocale],
            localizationsDelegates: khmerLocalizationDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: GameScreen(
              key: ValueKey(levelId),
              levelId: levelId,
              gameFactory: (id, launcher) => VillageTrailGame(
                levelId: id,
                level: config,
                requestPuzzle: launcher,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();

        expect(find.text(skin.nameKm), findsOneWidget);
        expect(find.text(skin.hintKm), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
