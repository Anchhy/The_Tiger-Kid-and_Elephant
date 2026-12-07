import 'package:flutter_test/flutter_test.dart';

import 'package:tiger_kid_elephant/features/gameplay/goal/goal_detector.dart';

void main() {
  late int fired;
  late GoalDetector goal;

  setUp(() {
    fired = 0;
    // Goal area x = 100..200, y = 50..150.
    goal = GoalDetector(
      left: 100,
      top: 50,
      width: 100,
      height: 100,
      onReached: () => fired++,
    );
  });

  test('a character outside the goal does not complete it', () {
    for (final (x, y) in [(50.0, 100.0), (250.0, 100.0), (150.0, 10.0)]) {
      expect(goal.check(x, y), isFalse);
    }
    expect(goal.reached, isFalse);
    expect(fired, 0);
  });

  test('a character entering the goal completes it', () {
    expect(goal.check(150, 100), isTrue);
    expect(goal.reached, isTrue);
    expect(fired, 1);
  });

  test('the goal edge counts as inside', () {
    expect(goal.check(100, 50), isTrue);
  });

  test('completion fires only once while staying inside', () {
    goal.check(150, 100);
    for (var i = 0; i < 300; i++) {
      expect(goal.check(150, 100), isFalse);
    }
    expect(fired, 1);
  });

  test('leaving and re-entering does not fire again', () {
    goal
      ..check(150, 100)
      ..check(10, 10)
      ..check(150, 100);
    expect(fired, 1);
  });

  test('approaching step by step fires exactly when entering', () {
    var firedAt = -1;
    for (var x = 0; x <= 300; x += 5) {
      if (goal.check(x.toDouble(), 100)) {
        expect(firedAt, -1, reason: 'fired twice');
        firedAt = x;
      }
    }
    expect(firedAt, 100);
    expect(fired, 1);
  });

  test('reset allows the goal to fire again', () {
    goal.check(150, 100);
    goal.reset();
    expect(goal.reached, isFalse);
    expect(goal.check(150, 100), isTrue);
    expect(fired, 2);
  });

  test('works without a callback', () {
    final silent = GoalDetector(left: 0, top: 0, width: 10, height: 10);
    expect(silent.check(5, 5), isTrue);
    expect(silent.reached, isTrue);
  });

  test('centered builds the area around a point and centerOn moves it', () {
    final centered = GoalDetector.centered(
      x: 500,
      y: 300,
      width: 100,
      height: 60,
    );
    expect(centered.left, 450);
    expect(centered.top, 270);
    expect(centered.contains(500, 300), isTrue);

    centered.centerOn(0, 0);
    expect(centered.contains(500, 300), isFalse);
    expect(centered.contains(0, 0), isTrue);
  });
}
