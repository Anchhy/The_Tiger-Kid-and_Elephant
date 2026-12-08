import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/main.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';

void main() {
  testWidgets('home screen displays the play button', (tester) async {
    await tester.pumpWidget(const TigerKidElephantApp());

    expect(find.text('The Tiger, Kid, and Elephant'), findsOneWidget);
    expect(find.text('Play Game'), findsOneWidget);
  });

  testWidgets('only Level 1 can launch gameplay', (tester) async {
    await tester.pumpWidget(const TigerKidElephantApp());
    await tester.tap(find.text('Play Game'));
    await tester.pumpAndSettle();

    expect(find.text('Select Level'), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsNWidgets(4));
    for (var level = 2; level <= 5; level++) {
      final label = find.text('Level $level');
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
    await tester.tap(find.text('Play Game'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Level 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final screen = tester.widget<GameScreen>(find.byType(GameScreen));
    final game =
        tester
                .widget<GameWidget<FlameGame>>(
                  find.byType(GameWidget<FlameGame>),
                )
                .game
            as LevelPreviewGame;
    expect(screen.levelId, 'level_01');
    expect(game.levelId, 'level_01');
    expect(find.text('Movement preview · Maze layout pending'), findsOneWidget);
    expect(find.text('Puzzle Demo (Dev)'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(GameScreen),
        matching: find.byTooltip('Back'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Select Level'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('The Tiger, Kid, and Elephant'), findsOneWidget);
  });
}
