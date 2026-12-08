import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Kid sprites are bundled where the component expects them', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      for (final name in [
        'characters/kid_idle_map.png',
        'characters/kid_walk_map.png',
        'characters/kid_run.png',
      ]) {
        final sprite = await Sprite.load(name);
        expect(sprite.srcSize.x, greaterThan(0));
        expect(sprite.srcSize.y, greaterThan(0));
      }
    });
  });
}
