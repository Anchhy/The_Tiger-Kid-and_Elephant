import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/movement/movement_state.dart';
import 'package:tiger_kid_elephant/ui/direction_pad.dart';

const _idle = (x: 0.0, y: 0.0);

void main() {
  testWidgets('all four directions stay active until released', (tester) async {
    final movement = MovementState();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: DirectionPad(movement: movement, enabled: true)),
      ),
    );

    for (final (icon, direction) in [
      (Icons.keyboard_arrow_up, (x: 0.0, y: -1.0)),
      (Icons.keyboard_arrow_down, (x: 0.0, y: 1.0)),
      (Icons.keyboard_arrow_left, (x: -1.0, y: 0.0)),
      (Icons.keyboard_arrow_right, (x: 1.0, y: 0.0)),
    ]) {
      final button = find.byIcon(icon);
      final finger = await tester.startGesture(tester.getCenter(button));
      expect(movement.direction, direction);
      await tester.pump(const Duration(seconds: 1));
      expect(movement.direction, direction);
      await finger.up();
      expect(movement.direction, _idle);
    }
  });

  testWidgets('leaving, cancellation, disabling and disposal release touch', (
    tester,
  ) async {
    final movement = MovementState();
    Future<void> mount(bool enabled) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: DirectionPad(movement: movement, enabled: enabled),
        ),
      ),
    );
    await mount(true);
    final right = tester.getCenter(find.byIcon(Icons.keyboard_arrow_right));
    final up = tester.getCenter(find.byIcon(Icons.keyboard_arrow_up));

    final first = await tester.startGesture(right);
    final second = await tester.startGesture(up);
    expect(movement.direction.x, closeTo(0.707, 0.001));
    expect(movement.direction.y, closeTo(-0.707, 0.001));
    await first.moveTo(up);
    expect(movement.direction, (x: 0.0, y: -1.0));
    await first.moveTo(right);
    expect(movement.direction, (x: 0.0, y: -1.0));
    await first.up();
    await second.cancel();
    expect(movement.direction, _idle);

    final beforeCancel = await tester.startGesture(right);
    final cancelled = await tester.startGesture(up);
    await cancelled.cancel();
    expect(movement.direction, _idle);
    await beforeCancel.up();

    final held = await tester.startGesture(right);
    await mount(false);
    expect(movement.direction, _idle);
    await mount(true);
    expect(movement.direction, _idle);
    await held.up();

    final disposing = await tester.startGesture(right);
    expect(movement.direction, (x: 1.0, y: 0.0));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(movement.direction, _idle);
    await disposing.up();
  });
}
