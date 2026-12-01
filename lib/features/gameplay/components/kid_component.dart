import 'package:flame/components.dart';

import '../movement/movement_state.dart';

// Flame's Sprite.load resolves paths relative to `assets/images/`.
const String _spriteDirectory = 'characters';
const double _targetHeight = 100;

/// The player character.
///
/// Renders one of the existing Kid illustrations depending on whether the
/// player is idle, walking, or sprinting, and moves according to the supplied
/// [MovementState].
class Kid extends SpriteComponent {
  Kid({
    required this._movement,
    Vector2? initialPosition,
    super.anchor = Anchor.center,
  }) : _initialPosition = initialPosition,
       super(position: initialPosition ?? Vector2.zero(), size: Vector2.zero());

  final MovementState _movement;
  final Vector2? _initialPosition;

  late final Map<KidMotionState, Sprite> _sprites;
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
    _applyMotion(_movement.motionState);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!_enabled || !isMounted) {
      return;
    }

    final direction = _movement.direction;
    final gameSize = findGame()!.size;
    final next = _movement.step(
      x: position.x,
      y: position.y,
      dt: dt,
      bounds: (width: gameSize.x, height: gameSize.y),
      size: (width: size.x, height: size.y),
    );
    position.x = next.x;
    position.y = next.y;

    _applyMotion(_movement.motionState);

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
