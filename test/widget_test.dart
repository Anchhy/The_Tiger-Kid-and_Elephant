import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/main.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';

void main() {
  late int? stored;
  late LevelProgress progress;

  setUp(() {
    stored = null;
    progress = LevelProgress(
      read: () async => stored,
      write: (level) async => stored = level,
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

  testWidgets('victory saves progress and refreshes the selector', (
    tester,
  ) async {
    await tester.pumpWidget(TigerKidElephantApp(progress: progress));
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('កម្រិតទី១'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final game =
        tester
                .widget<GameWidget<FlameGame>>(
                  find.byType(GameWidget<FlameGame>),
                )
                .game!
            as VillageTrailGame;
    expect(stored, isNull);
    game.reportOutcome(LevelOutcome.elephantReached);
    game.reportOutcome(LevelOutcome.elephantReached);
    await tester.pumpAndSettle();
    expect(stored, 1);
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
