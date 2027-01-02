import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/main.dart';
import 'package:tiger_kid_elephant/screens/credits_screen.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/services/game_audio.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';
import 'package:tiger_kid_elephant/ui/game_theme.dart';

import '../features/gameplay/maze_test_assets.dart';
import '../services/recording_effects.dart';

void main() {
  setUpAll(() async {
    preloadTestLevels();
    for (final id in levelIds) {
      await MazeLevelLoader.instance.loadPlayable(id);
    }
  });

  testWidgets('Home, offline credits and all five cards scroll at 200% text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 480);
    await tester.pumpWidget(
      TigerKidElephantApp(
        progress: LevelProgress(
          read: () async => (record: null, legacy: null),
          write: (_) async {},
        ),
        audio: RecordingEffects().open(),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tapVisible(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await tapVisible(find.byTooltip(creditsTitle));
    expect(find.textContaining('Lorc & Delapouite'), findsOneWidget);
    expect(find.textContaining('Microsoft Corporation'), findsOneWidget);
    expect(find.textContaining('Noto Sans Khmer'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapVisible(find.text('ចាប់ផ្ដើមលេង'));
    for (var i = 1; i <= 5; i++) {
      expect(find.text(levelTitleKm(i)), findsOneWidget);
    }
    await tapVisible(find.text(levelTitleKm(5)));
    expect(find.text('សូមបញ្ចប់កម្រិតទី៤ជាមុនសិន។'), findsOneWidget);
  });

  for (final id in levelIds) {
    testWidgets('$id keeps board and accessible controls usable at 200% text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await loadMazeSprites(tester);
      await tester.pumpWidget(
        AudioScope(
          audio: RecordingEffects().open(),
          child: MaterialApp(
            theme: gameTheme(),
            locale: khmerLocale,
            supportedLocales: const [khmerLocale],
            localizationsDelegates: khmerLocalizationDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                padding: const EdgeInsets.only(top: 24, bottom: 16),
              ),
              child: child!,
            ),
            home: GameScreen(levelId: id),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      final board = find.byType(GameWidget<FlameGame>);
      final game =
          tester.widget<GameWidget<FlameGame>>(board).game! as VillageTrailGame;
      for (final size in const [
        Size(320, 480),
        Size(568, 320),
        Size(480, 280),
        Size(480, 260),
        Size(800, 1280),
      ]) {
        tester.view.physicalSize = size;
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$id at $size');
        expect(
          tester.getSize(board).shortestSide,
          greaterThan(90),
          reason: '$id at $size',
        );
        expect(
          tester.getSize(board).aspectRatio,
          closeTo(game.boardAspectRatio, 0.01),
        );
        expect(
          tester
              .getRect(board)
              .overlaps(tester.getRect(find.byIcon(Icons.keyboard_arrow_up))),
          isFalse,
        );
        await expectLater(
          tester,
          meetsGuideline(androidTapTargetGuideline),
          reason: '$id at $size',
        );
      }
      final initialX = game.kid!.position.x;
      final left = id == fifthLevelId;
      tester.semantics.tap(
        find.semantics.byLabel(left ? 'ដើរទៅឆ្វេង' : 'ដើរទៅស្ដាំ'),
      );
      expect(game.movement.direction.x, left ? -1 : 1);
      await tester.pump(const Duration(seconds: 1));
      expect(
        game.kid!.position.x,
        left ? lessThan(initialX) : greaterThan(initialX),
      );
      expect(game.movement.direction.x, 0);
    });
  }
}
