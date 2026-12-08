import 'package:flame/components.dart';

import '../collision/wall_map.dart';
import '../movement/movement_state.dart';

// Flame's Sprite.load resolves paths relative to `assets/images/`.
const String _spriteDirectory = 'characters';
const double _targetHeight = 100;

/// Default wall-collision box, centred on the Kid.
///
/// It is fixed rather than taken from the sprite because the idle, walk and
/// run artwork have different widths (about 59, 61 and 78 px at 100 px tall);
/// a sprite-sized box would grow into a wall when the Kid starts running.
const double defaultKidCollisionWidth = 48;
const double defaultKidCollisionHeight = 84;

/// The player character.
///
/// Renders one of the existing Kid illustrations depending on whether the
/// player is idle, walking, or sprinting, and moves according to the supplied
/// [MovementState].
class Kid extends SpriteComponent {
  Kid({
    required MovementState movement,
    Vector2? initialPosition,
    Vector2? collisionSize,
    WallMap? walls,
    super.anchor = Anchor.center,
  }) : _movement = movement,
       _initialPosition = initialPosition,
       collisionSize =
           collisionSize ??
           Vector2(defaultKidCollisionWidth, defaultKidCollisionHeight),
       walls = walls ?? WallMap.empty,
       super(position: initialPosition ?? Vector2.zero(), size: Vector2.zero());

  final MovementState _movement;
  final Vector2? _initialPosition;

  /// Size of the box, centred on [position], that is kept out of [walls].
  final Vector2 collisionSize;

  /// Solid geometry the Kid cannot walk through. Usually set by the game.
  WallMap walls;

  // Empty until loaded, so disabling the Kid before onLoad is safe.
  Map<KidMotionState, Sprite> _sprites = const {};
  Vector2? _spawnPosition;
  KidMotionState _motion = KidMotionState.idle;
  bool _enabled = true;

  bool get enabled => _enabled;

  /// Set to false to freeze the player (for example while a puzzle is open).
  set enabled(bool value) {
    if (_enabled == value) {
      return;
    }
    _enabled = value;
    if (!value) {
      _applyMotion(KidMotionState.idle);
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    _sprites = <KidMotionState, Sprite>{
      KidMotionState.idle: await Sprite.load(
        '$_spriteDirectory/kid_idle_map.png',
      ),
      KidMotionState.walking: await Sprite.load(
        '$_spriteDirectory/kid_walk_map.png',
      ),
      KidMotionState.running: await Sprite.load(
        '$_spriteDirectory/kid_run.png',
      ),
    };

    if (_initialPosition == null) {
      position = findGame()!.size / 2;
    }
    _spawnPosition = position.clone();
    _applyMotion(_movement.motionState);
  }

  /// Where the Kid started the level: [initialPosition], or the centre of the
  /// game if none was given. Null until the Kid has loaded.
  Vector2? get spawnPosition => _spawnPosition?.clone();

  /// Puts the Kid back at its spawn point, idle and facing right, for a level
  /// retry. Does not change [enabled].
  void respawn() {
    final spawn = _spawnPosition;
    if (spawn != null) {
      position.setFrom(spawn);
    }
    _applyMotion(KidMotionState.idle);
    if (isFlippedHorizontally) {
      flipHorizontally();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!_enabled || !isMounted) {
      return;
    }

    final direction = _movement.direction;
    // Pick the sprite before moving: the idle, walk and run artwork differ in
    // width, and the world bounds below must use the size actually drawn.
    _applyMotion(_movement.motionState);

    final gameSize = findGame()!.size;
    final next = _movement.step(
      x: position.x,
      y: position.y,
      dt: dt,
      bounds: (width: gameSize.x, height: gameSize.y),
      size: (width: size.x, height: size.y),
      walls: walls,
      collisionSize: (width: collisionSize.x, height: collisionSize.y),
    );
    position.x = next.x;
    position.y = next.y;

    // The source art faces right; flip it when the player moves left.
    if (direction.x > 0 && isFlippedHorizontally) {
      flipHorizontally();
    } else if (direction.x < 0 && !isFlippedHorizontally) {
      flipHorizontally();
    }
  }

  void _applyMotion(KidMotionState motion) {
    final nextSprite = _sprites[motion];
    if (nextSprite == null || (motion == _motion && sprite == nextSprite)) {
      return;
    }
    sprite = nextSprite;
    // Keep the artwork's aspect ratio while giving all states the same height.
    size = nextSprite.srcSize * (_targetHeight / nextSprite.srcSize.y);
    _motion = motion;
  }
}
