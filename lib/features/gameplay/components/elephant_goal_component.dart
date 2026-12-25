import 'package:flame/components.dart';

import '../character_sprites.dart';
import '../goal/goal_detector.dart';

/// The Elephant waiting at the level exit, and the goal the Kid must reach.
///
/// Each frame it checks whether [visitor] (normally the Kid) has entered the
/// goal area around the Elephant and, the first time it has, calls
/// [onReached]. It never fires twice until [reset].
///
/// Integration: in a game using `LevelOutcomeEvents`, connect it with
///
/// ```dart
/// ElephantGoal(
///   position: exitPosition, // TODO(level-data): from M1's level definition
///   visitor: kid,
///   onReached: () => reportOutcome(LevelOutcome.elephantReached),
/// );
/// ```
///
/// The Elephant does not move; this component only displays it and detects
/// arrival. Completion UI, scoring, audio and rewards are handled elsewhere.
class ElephantGoal extends SpriteComponent {
  ElephantGoal({
    required Vector2 position,
    this.visitor,
    super.sprite,
    void Function()? onReached,
    Vector2? goalSize,
    this.targetHeight = 110,
    super.anchor = Anchor.center,
  }) : _goalSize = goalSize ?? Vector2(150, 130),
       super(position: position, size: Vector2.zero()) {
    detector = GoalDetector.centered(
      x: position.x,
      y: position.y,
      width: _goalSize.x,
      height: _goalSize.y,
      onReached: onReached,
    );
  }

  final Vector2 _goalSize;

  /// The character that completes the level by reaching the Elephant.
  PositionComponent? visitor;

  /// Rendered height; width follows the artwork's aspect ratio.
  final double targetHeight;

  /// The goal area and its fire-once state.
  late final GoalDetector detector;

  /// Called once when [visitor] first enters the goal area.
  void Function()? get onReached => detector.onReached;
  set onReached(void Function()? callback) => detector.onReached = callback;

  bool get reached => detector.reached;

  /// Size of the goal area, centred on the Elephant.
  Vector2 get goalSize => _goalSize.clone();

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final art =
        sprite ??
        await Sprite.load(
          CharacterSprites.elephant,
          srcPosition: Vector2(10, 62),
          srcSize: Vector2(232, 172),
        );
    sprite = art;
    size = art.srcSize * (targetHeight / art.srcSize.y);
  }

  @override
  void update(double dt) {
    super.update(dt);
    detector.centerOn(position.x, position.y);
    final arriving = visitor;
    if (arriving == null || !arriving.isMounted) {
      return;
    }
    detector.check(arriving.position.x, arriving.position.y);
  }

  /// Lets the goal fire again, for example when the level is retried.
  void reset() => detector.reset();
}
