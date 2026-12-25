import 'package:flame/components.dart';

import '../ai/tiger_brain.dart';
import '../character_sprites.dart';
import '../collision/wall_map.dart';

/// Default wall-collision box, centred on the Tiger.
const double defaultTigerCollisionWidth = 64;
const double defaultTigerCollisionHeight = 44;

/// The Tiger character.
///
/// Renders a six-frame walk cycle and moves according to its
/// [TigerBrain] (detection, chase, patrol). Walls and world bounds are handled
/// by the same collision routine as the Kid.
///
/// Catching the Kid is reported by `GameplaySession`.
class Tiger extends SpriteComponent {
  Tiger({
    TigerBrain? brain,
    this.target,
    Vector2? position,
    Vector2? collisionSize,
    WallMap? walls,
    this.targetHeight = 72,
    this.walkFrames,
    this.facesLeft = false,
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

  /// Returns true for positions where [target] is out of the Tiger's reach
  /// (for example a safe alcove). The Tiger ignores a target standing there,
  /// so it gives up a chase instead of waiting at the entrance.
  bool Function(Vector2 position)? isSafe;

  /// Size of the box, centred on [position], that is kept out of [walls].
  final Vector2 collisionSize;

  /// Solid geometry the Tiger cannot walk through.
  WallMap walls;

  /// Rendered height; width follows the walk cycle's shared frame size.
  final double targetHeight;

  /// Seconds per walk frame while prowling and while chasing.
  final double walkFrameDuration;
  final double chaseFrameDuration;

  final List<Sprite>? walkFrames;
  final bool facesLeft;
  final List<Sprite> _frames = [];
  int _frameIndex = 0;
  double _frameClock = 0;

  /// Set to false to freeze the Tiger (for example while a puzzle is open).
  bool enabled = true;

  Vector2? _spawnPosition;

  TigerState get state => brain.state;

  /// Where the Tiger was when it loaded. Null until loaded.
  Vector2? get spawnPosition => _spawnPosition?.clone();

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _frames.addAll(
      walkFrames ??
          await Future.wait([
            for (final path in CharacterSprites.tigerWalk)
              Sprite.load(
                path,
                srcPosition: Vector2(0, 66),
                srcSize: Vector2(250, 168),
              ),
          ]),
    );
    final frameSize = _frames.first.srcSize;
    size = frameSize * (targetHeight / frameSize.y);
    _spawnPosition = position.clone();
    _showFrame(0);
  }

  /// Puts the Tiger back at its spawn point with its behaviour reset (back to
  /// prowling from the start of its patrol route), for a level retry. Does
  /// not change [enabled].
  void respawn() {
    final spawn = _spawnPosition;
    if (spawn != null) {
      position.setFrom(spawn);
    }
    brain.reset();
    _frameClock = 0;
    if (_frames.isNotEmpty) {
      _showFrame(0);
    }
    if (isFlippedHorizontally) {
      flipHorizontally();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!enabled || !isMounted || _frames.isEmpty) {
      return;
    }

    _advanceFrame(dt);

    final hunted = target;
    final visible =
        hunted != null &&
        hunted.isMounted &&
        !(isSafe?.call(hunted.position) ?? false);
    final gameSize = findGame()!.size;
    final next = brain.step(
      self: (x: position.x, y: position.y),
      target: visible ? (x: hunted.position.x, y: hunted.position.y) : null,
      dt: dt,
      bounds: (width: gameSize.x, height: gameSize.y),
      size: (width: size.x, height: size.y),
      walls: walls,
      collisionSize: (width: collisionSize.x, height: collisionSize.y),
    );
    position.setValues(next.x, next.y);

    // Supplied Level 1-3 art faces left; default walk sheet faces right.
    final velocity = brain.velocity;
    final shouldFlip = (velocity.x < 0) != facesLeft;
    if (velocity.x != 0 && shouldFlip != isFlippedHorizontally) {
      flipHorizontally();
    }
  }

  /// Steps the walk cycle using the velocity chosen on the previous update.
  void _advanceFrame(double dt) {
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
  }

  void _showFrame(int index) {
    if (index == _frameIndex && sprite != null) {
      return;
    }
    _frameIndex = index;
    sprite = _frames[index];
  }
}
