import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/session/gameplay_session.dart';

/// Kid box 48x84, Tiger box 64x44, as in the game.
bool _caught(
  Vector2 tigerFrom,
  Vector2 tigerTo,
  Vector2 kidFrom,
  Vector2 kidTo,
) => sweptBoxesOverlap(
  aFrom: tigerFrom,
  aTo: tigerTo,
  aSize: Vector2(64, 44),
  bFrom: kidFrom,
  bTo: kidTo,
  bSize: Vector2(48, 84),
);

void main() {
  group('sweptBoxesOverlap', () {
    test('without movement it is a plain overlap test', () {
      final tiger = Vector2(400, 300);
      expect(
        _caught(tiger, tiger, Vector2(345, 300), Vector2(345, 300)),
        isTrue,
      );
      // Exactly touching (56px apart) does not count.
      expect(
        _caught(tiger, tiger, Vector2(344, 300), Vector2(344, 300)),
        isFalse,
      );
      expect(
        _caught(tiger, tiger, Vector2(400, 364), Vector2(400, 364)),
        isFalse,
      );
    });

    test('the Kid running through a standing Tiger is caught', () {
      final tiger = Vector2(400, 300);
      expect(
        _caught(tiger, tiger, Vector2(300, 300), Vector2(500, 300)),
        isTrue,
      );
    });

    test('a Kid and a Tiger crossing head-on in one frame are caught', () {
      expect(
        _caught(
          Vector2(420, 300),
          Vector2(374, 300),
          Vector2(300, 300),
          Vector2(480, 300),
        ),
        isTrue,
      );
    });

    test('parallel paths a row apart never touch', () {
      expect(
        _caught(
          Vector2(400, 300),
          Vector2(300, 300),
          Vector2(300, 428),
          Vector2(500, 428),
        ),
        isFalse,
      );
    });

    test('moving together side by side never touches', () {
      expect(
        _caught(
          Vector2(400, 300),
          Vector2(500, 300),
          Vector2(330, 300),
          Vector2(430, 300),
        ),
        isFalse,
      );
    });

    test('paths that cross at different times do not count', () {
      // The Kid crosses x=400 early, the Tiger crosses y=300 late.
      expect(
        _caught(
          Vector2(400, 100),
          Vector2(400, 320),
          Vector2(300, 300),
          Vector2(700, 300),
        ),
        isFalse,
      );
    });
  });
}
