import 'dart:math' as math;
import 'dart:ui';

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

typedef KidPoses = ({
  Sprite idle,
  List<Sprite> walk,
  List<Sprite> run,
  Sprite happy,
});

/// The player character.
///
/// Shows the Kid reading a map, walking, or running according to [MovementState].
class Kid extends SpriteComponent {
  Kid({
    required MovementState movement,
    this.poses,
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

  final KidPoses? poses;
  static const _jumpDuration = 0.6;
  double _jumpLeft = 0;
  double _idleTime = 0;
  double _stride = 0;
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
      _resetPose();
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    if (poses != null) {
      paint.filterQuality = FilterQuality.medium;
    } else {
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
    }

    if (_initialPosition == null) {
      position = findGame()!.size / 2;
    }
    _spawnPosition = position.clone();
    _applyMotion(_movement.motionState);
    final frameSize = sprite!.srcSize;
    size = poses != null
        ? Vector2.all(118)
        : frameSize * (_targetHeight / frameSize.y);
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
    _resetPose();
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
    final motion = _movement.motionState;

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
    final dx = next.x - position.x;
    final dy = next.y - position.y;
    position.setValues(next.x, next.y);
    _applyMotion(motion, dt: dt, distance: math.sqrt(dx * dx + dy * dy));

    // The source art faces right; flip it when the player moves left.
    if (direction.x > 0 && isFlippedHorizontally) {
      flipHorizontally();
    } else if (direction.x < 0 && !isFlippedHorizontally) {
      flipHorizontally();
    }
  }

  /// Plays a celebratory hop when a scroll puzzle gate is solved.
  void celebrate() {
    final art = poses;
    if (art == null || !_enabled) return;
    _resetPose();
    _jumpLeft = _jumpDuration;
    sprite = art.happy;
  }

  void _resetPose() {
    _jumpLeft = 0;
    _idleTime = 0;
    _applyMotion(KidMotionState.idle);
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    if (poses != null) {
      if (_jumpLeft > 0) {
        final t = 1 - _jumpLeft / _jumpDuration;
        canvas.translate(0, -height * .2 * 4 * t * (1 - t));
      } else if (_motion == KidMotionState.idle) {
        canvas.translate(width / 2, height);
        canvas.rotate(.022 * math.sin(_idleTime * 2));
        canvas.scale(1, 1 + .018 * math.sin(_idleTime * 3));
        canvas.translate(-width / 2, -height);
      } else if (_motion == KidMotionState.walking) {
        final lift = math.sin(_stride * 2 * math.pi);
        canvas.translate(0, -3 * lift * lift);
      }
    }
    super.render(canvas);
    canvas.restore();
  }

  void _applyMotion(
    KidMotionState motion, {
    double dt = 0,
    double distance = 0,
  }) {
    if (poses case final art?) {
      if (motion == KidMotionState.idle || (dt > 0 && distance < .001)) {
        _motion = KidMotionState.idle;
        _stride = 0;
        _jumpLeft = math.max(0, _jumpLeft - dt);
        if (_jumpLeft == 0) _idleTime += dt;
        sprite = _jumpLeft > 0 ? art.happy : art.idle;
        return;
      }
      _jumpLeft = 0;
      _idleTime = 0;
      _motion = motion;
      final running = motion == KidMotionState.running;
      final frames = running ? art.run : art.walk;
      final strideLength = running ? 144.0 : 108.0;
      _stride = (_stride + distance / strideLength) % 1;
      sprite = frames[(_stride * frames.length).floor()];
      return;
    }
    final animation = _animations[motion];
    if (animation == null) return;
    if (motion != _motion) animation.reset();
    animation.update(dt);
    sprite = animation.getSprite();
    _motion = motion;
  }
}
