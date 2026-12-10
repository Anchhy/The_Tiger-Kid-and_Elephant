import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import '../character_sprites.dart';
import '../collision/wall_map.dart';
import '../movement/movement_state.dart';

const double _targetHeight = 100;

/// Default wall-collision box, centred on the Kid.
///
/// It stays fixed while the Kid's pose changes during movement.
const double defaultKidCollisionWidth = 48;
const double defaultKidCollisionHeight = 84;

/// The player character.
///
/// Shows the Kid reading a map, walking, or running according to [MovementState].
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
  Map<KidMotionState, SpriteAnimationTicker> _animations = const {};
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

    _animations = {
      KidMotionState.idle: await _loadAnimation([
        CharacterSprites.kidReadMap,
      ], stepTime: 1),
      KidMotionState.walking: await _loadAnimation(
        CharacterSprites.kidWalk,
        stepTime: 0.12,
      ),
      KidMotionState.running: await _loadAnimation(
        CharacterSprites.kidRun,
        stepTime: 0.075,
      ),
    };

    if (_initialPosition == null) {
      position = findGame()!.size / 2;
    }
    _spawnPosition = position.clone();
    _applyMotion(_movement.motionState);
    final frameSize = sprite!.srcSize;
    size = frameSize * (_targetHeight / frameSize.y);
  }

  Future<SpriteAnimationTicker> _loadAnimation(
    List<String> paths, {
    required double stepTime,
  }) async {
    // Use the same crop for every pose so the feet keep their alignment.
    final frames = await Future.wait([
      for (final path in paths)
        Sprite.load(
          path,
          srcPosition: Vector2(28, 28),
          srcSize: Vector2(182, 206),
        ),
    ]);
    return SpriteAnimation.spriteList(
      frames,
      stepTime: stepTime,
      loop: frames.length > 1,
    ).createTicker();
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
    _applyMotion(_movement.motionState, dt: dt);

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

  void _applyMotion(KidMotionState motion, {double dt = 0}) {
    final animation = _animations[motion];
    if (animation == null) return;
    if (motion != _motion) animation.reset();
    animation.update(dt);
    sprite = animation.getSprite();
    _motion = motion;
  }
}
