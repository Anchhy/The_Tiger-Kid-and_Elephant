import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/main.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';

void main() {
  testWidgets('home screen displays the play button', (tester) async {
    await tester.pumpWidget(const TigerKidElephantApp());

    expect(find.text('ខ្លា កុមារ និងដំរី'), findsOneWidget);
    expect(find.text('ចាប់ផ្ដើមលេង'), findsOneWidget);
  });

  testWidgets('only Level 1 can launch gameplay', (tester) async {
    await tester.pumpWidget(const TigerKidElephantApp());
    await tester.tap(find.text('ចាប់ផ្ដើមលេង'));
    await tester.pumpAndSettle();

    expect(find.text('ជ្រើសរើសកម្រិត'), findsOneWidget);
    expect(find.text('កម្រិតទី១'), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsNWidgets(4));
    for (var level = 2; level <= 5; level++) {
      final label = find.text(levelTitleKm(level));
      final button = find.ancestor(
        of: label,
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(label, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsNothing);
    }
  });

  testWidgets('Level 1 reaches Flame and both back buttons work', (
    tester,
  ) async {
    await tester.pumpWidget(const TigerKidElephantApp());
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
  });
}
