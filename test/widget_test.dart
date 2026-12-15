import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/main.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';
import 'package:tiger_kid_elephant/ui/level_result_dialog.dart';

void main() {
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

  testWidgets('injected victory saves once and refreshes the selector', (
    tester,
  ) async {
    final game = await _openLevel(tester, progress);
    expect(stored, isNull);
    game.reportOutcome(LevelOutcome.elephantReached);
    game.clearOutcome(); // Exercise the screen guard with a second event.
    game.reportOutcome(LevelOutcome.elephantReached);
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect((await progress.loadProgress()).highestUnlockedLevel, 2);
    expect(find.byType(LevelResultDialog), findsOneWidget);
    await tester.tap(find.text('ជ្រើសរើសកម្រិត'));
    await tester.pumpAndSettle();

    expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsOneWidget);
    expect(find.text('បានដោះសោ\nមិនទាន់អាចលេង'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(3));
    await tester.tap(find.text('កម្រិតទី២'));
    await tester.pumpAndSettle();
    expect(
      find.text('កម្រិតនេះបានដោះសោហើយ។ ល្បែងមិនទាន់រួចរាល់ទេ។'),
      findsOneWidget,
    );
    expect(find.byType(GameWidget<FlameGame>), findsNothing);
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
    game.reportOutcome(LevelOutcome.elephantReached);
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
    expect(find.text('បានដោះសោ\nមិនទាន់អាចលេង'), findsOneWidget);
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
  LevelProgress progress,
) async {
  await tester.pumpWidget(TigerKidElephantApp(progress: progress));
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
