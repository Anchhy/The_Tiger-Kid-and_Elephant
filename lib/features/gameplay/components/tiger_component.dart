import 'package:flame/components.dart';

import '../ai/tiger_brain.dart';
import '../collision/wall_map.dart';

// Flame's Sprite.load resolves paths relative to `assets/images/`.
const List<String> _walkFrames = [
  'characters/tiger_walk_1.png',
  'characters/tiger_walk_2.png',
  'characters/tiger_walk_3.png',
  'characters/tiger_walk_4.png',
];

/// Default wall-collision box, centred on the Tiger. Fixed (like the Kid's)
/// because the walk frames have different widths.
const double defaultTigerCollisionWidth = 64;
const double defaultTigerCollisionHeight = 44;

/// The Tiger character.
///
/// Renders the existing four-frame walk cycle and moves according to its
/// [TigerBrain] (detection, chase, patrol). Walls and world bounds are handled
/// by the same collision routine as the Kid.
///
/// TODO(tiger-catch): reporting `LevelOutcome.tigerCaughtKid` when the Tiger
/// reaches the Kid is not part of this module; whoever owns it can compare
/// this component's position with the Kid's and call `reportOutcome`.
class Tiger extends SpriteComponent {
  Tiger({
    TigerBrain? brain,
    this.target,
    Vector2? position,
    Vector2? collisionSize,
    WallMap? walls,
    this.targetHeight = 72,
    this.walkFrameDuration = 0.16,
    this.chaseFrameDuration = 0.09,
    super.anchor = Anchor.center,
  }) : brain = brain ?? TigerBrain(),
       collisionSize =
           collisionSize ??
           Vector2(defaultTigerCollisionWidth, defaultTigerCollisionHeight),
       walls = walls ?? WallMap.empty,
       super(position: position ?? Vector2.zero(), size: Vector2.zero());

  /// Decides what the Tiger does each frame.
  final TigerBrain brain;

  /// What the Tiger hunts, normally the Kid. Null means nothing to hunt.
  PositionComponent? target;

  /// Size of the box, centred on [position], that is kept out of [walls].
  final Vector2 collisionSize;

  /// Solid geometry the Tiger cannot walk through.
  WallMap walls;

  /// Rendered height; width follows each frame's aspect ratio.
  final double targetHeight;

  /// Seconds per walk frame while prowling and while chasing.
  final double walkFrameDuration;
  final double chaseFrameDuration;

  final List<Sprite> _frames = [];
  int _frameIndex = 0;
  double _frameClock = 0;

  /// Set to false to freeze the Tiger (for example while a puzzle is open).
  bool enabled = true;

  TigerState get state => brain.state;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    for (final path in _walkFrames) {
      _frames.add(await Sprite.load(path));
    }
    _showFrame(0);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!enabled || !isMounted || _frames.isEmpty) {
      return;
    }

    final hunted = target;
    final gameSize = findGame()!.size;
    final next = brain.step(
      self: (x: position.x, y: position.y),
      target: hunted != null && hunted.isMounted
          ? (x: hunted.position.x, y: hunted.position.y)
          : null,
      dt: dt,
      bounds: (width: gameSize.x, height: gameSize.y),
      size: (width: size.x, height: size.y),
      walls: walls,
      collisionSize: (width: collisionSize.x, height: collisionSize.y),
    );
    position.setValues(next.x, next.y);

    _animate(dt);
  }

  void _animate(double dt) {
    final velocity = brain.velocity;
    if (velocity.x == 0 && velocity.y == 0) {
      _frameClock = 0;
      _showFrame(0);
    } else {
      final frameDuration = brain.isChasing
          ? chaseFrameDuration
          : walkFrameDuration;
      _frameClock += dt;
      while (_frameClock >= frameDuration) {
        _frameClock -= frameDuration;
        _showFrame((_frameIndex + 1) % _frames.length);
      }
    }

    // The source art faces right; flip it when the Tiger moves left.
    if (velocity.x > 0 && isFlippedHorizontally) {
      flipHorizontally();
    } else if (velocity.x < 0 && !isFlippedHorizontally) {
      flipHorizontally();
    }
  }

  void _showFrame(int index) {
    _frameIndex = index;
    final frame = _frames[index];
    sprite = frame;
    // Same height for every frame while keeping each frame's aspect ratio.
    size = frame.srcSize * (targetHeight / frame.srcSize.y);
  }
}
