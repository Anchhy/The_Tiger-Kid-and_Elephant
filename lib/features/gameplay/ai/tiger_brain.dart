import 'dart:math' as math;

import '../collision/move_resolver.dart';
import '../collision/wall_map.dart';
import 'tiger_navigator.dart';

/// The Tiger's behaviour states covered by this module.
///
/// The game design also describes *Alerted* (a wrong puzzle answer) and
/// *Blocked* (a correct answer) states. Those are driven by puzzle events and
/// are not implemented here.
enum TigerState {
  /// Walking its patrol route, or standing still when it has none.
  prowling,

  /// Hunting the target it detected.
  chasing,
}

/// Tunable Tiger behaviour. All distances are in game pixels and all speeds in
/// pixels per second.
class TigerConfig {
  const TigerConfig({
    this.prowlSpeed = 80,
    this.chaseSpeed = 150,
    this.detectionRange = 220,
    this.loseRange = 300,
    this.loseDelay = 1.0,
    this.requireLineOfSight = true,
    this.waypointTolerance = 4,
    this.stopDistance = 2,
  }) : assert(prowlSpeed >= 0, 'prowlSpeed must not be negative'),
       assert(chaseSpeed >= 0, 'chaseSpeed must not be negative'),
       assert(detectionRange >= 0, 'detectionRange must not be negative'),
       assert(
         loseRange >= detectionRange,
         'loseRange must be at least detectionRange',
       ),
       assert(loseDelay >= 0, 'loseDelay must not be negative');

  /// Speed while patrolling.
  final double prowlSpeed;

  /// Speed while chasing. The default is below the Kid's walk speed (170) so a
  /// moving player can always escape.
  final double chaseSpeed;

  /// The Tiger starts chasing a target that comes within this distance.
  final double detectionRange;

  /// While chasing, the target counts as seen up to this (larger) distance.
  /// The gap between the two ranges stops the Tiger flickering between states
  /// when the target hovers near the edge of [detectionRange].
  final double loseRange;

  /// Seconds the target must stay unseen before the Tiger gives up. Meanwhile
  /// it heads to where it last saw the target.
  final double loseDelay;

  /// Whether walls block the Tiger's view of the target.
  final bool requireLineOfSight;

  /// How close counts as having reached a patrol waypoint.
  final double waypointTolerance;

  /// The Tiger stops moving when this close to where it is heading, so it does
  /// not jitter on top of the target.
  final double stopDistance;
}

typedef GamePoint = ({double x, double y});

/// Detection, chase and patrol decisions for the Tiger, plus its movement.
///
/// Has no Flutter or Flame dependencies so the behaviour can be unit tested.
/// Call [step] once per frame.
class TigerBrain {
  TigerBrain({
    this.config = const TigerConfig(),
    List<GamePoint> patrolRoute = const [],
    this.navigator = const DirectNavigator(),
  }) : patrolRoute = List<GamePoint>.unmodifiable(patrolRoute);

  final TigerConfig config;

  /// Waypoints walked in a loop while prowling. Empty means stand still.
  ///
  /// TODO(level-data): patrol routes should come from M1's level definitions;
  /// until then the host game passes them in.
  final List<GamePoint> patrolRoute;

  final TigerNavigator navigator;

  TigerState _state = TigerState.prowling;
  int _patrolIndex = 0;
  double _timeUnseen = 0;
  GamePoint? _lastSeen;
  GamePoint _velocity = (x: 0, y: 0);

  TigerState get state => _state;

  bool get isChasing => _state == TigerState.chasing;

  /// The velocity chosen on the last [step], in pixels per second.
  GamePoint get velocity => _velocity;

  /// Where the Tiger last saw its target while chasing, if anywhere.
  GamePoint? get lastSeenTarget => _lastSeen;

  /// The patrol waypoint the Tiger is currently heading for.
  int get patrolIndex => _patrolIndex;

  /// Whether the Tiger at [self] can see [target] within [range].
  bool canSee(GamePoint self, GamePoint target, double range, WallMap walls) {
    final dx = target.x - self.x;
    final dy = target.y - self.y;
    if (dx * dx + dy * dy > range * range) {
      return false;
    }
    return !config.requireLineOfSight ||
        walls.hasLineOfSight(self.x, self.y, target.x, target.y);
  }

  /// Whether the Tiger at [self] notices [target] within [range]: it must
  /// see it and, when its [navigator] can tell, be able to get to it. A Kid
  /// seen across a Tiger-only tile is ignored, so the Tiger neither chases
  /// nor waits by the wall nearest to it.
  bool _notices(GamePoint self, GamePoint target, double range, WallMap walls) {
    if (!canSee(self, target, range, walls)) return false;
    final nav = navigator;
    return nav is! RouteAwareNavigator ||
        nav.canReach(
          fromX: self.x,
          fromY: self.y,
          toX: target.x,
          toY: target.y,
          walls: walls,
        );
  }

  /// Returns to prowling from the start of the patrol route and forgets the
  /// target (for example on level retry).
  void reset() {
    _state = TigerState.prowling;
    _patrolIndex = 0;
    _timeUnseen = 0;
    _lastSeen = null;
    _velocity = (x: 0, y: 0);
  }

  /// Updates the Tiger's state for [dt] seconds and returns its new position.
  ///
  /// [target] is the position of what the Tiger hunts (the Kid), or null if
  /// there is nothing to hunt. Movement uses the same collision routine as
  /// the Kid, so walls and world bounds apply identically.
  GamePoint step({
    required GamePoint self,
    required GamePoint? target,
    required double dt,
    required ({double width, double height}) bounds,
    required ({double width, double height}) size,
    WallMap? walls,
    ({double width, double height})? collisionSize,
  }) {
    final map = walls ?? WallMap.empty;
    _think(self, target, dt, map);
    _velocity = _chooseVelocity(self, map, dt);
    return moveWithCollision(
      x: self.x,
      y: self.y,
      dx: _velocity.x * dt,
      dy: _velocity.y * dt,
      bounds: bounds,
      size: size,
      walls: map,
      collisionSize: collisionSize,
    );
  }

  void _think(GamePoint self, GamePoint? target, double dt, WallMap walls) {
    switch (_state) {
      case TigerState.prowling:
        if (target != null &&
            _notices(self, target, config.detectionRange, walls)) {
          _state = TigerState.chasing;
          _lastSeen = target;
          _timeUnseen = 0;
        }
      case TigerState.chasing:
        if (target != null && _notices(self, target, config.loseRange, walls)) {
          _lastSeen = target;
          _timeUnseen = 0;
        } else {
          _timeUnseen += dt;
          if (_timeUnseen >= config.loseDelay) {
            _state = TigerState.prowling;
            _lastSeen = null;
            _timeUnseen = 0;
            _patrolIndex = _nearestPatrolIndex(self);
          }
        }
    }
  }

  GamePoint _chooseVelocity(GamePoint self, WallMap walls, double dt) {
    switch (_state) {
      case TigerState.chasing:
        final goal = _lastSeen!;
        final next = navigator.nextWaypoint(
          fromX: self.x,
          fromY: self.y,
          toX: goal.x,
          toY: goal.y,
          walls: walls,
        );
        return _towards(self, next, config.chaseSpeed, dt);
      case TigerState.prowling:
        if (patrolRoute.isEmpty) {
          return (x: 0, y: 0);
        }
        var waypoint = patrolRoute[_patrolIndex];
        if (_distance(self, waypoint) <= config.waypointTolerance) {
          _patrolIndex = (_patrolIndex + 1) % patrolRoute.length;
          waypoint = patrolRoute[_patrolIndex];
        }
        final next = navigator.nextWaypoint(
          fromX: self.x,
          fromY: self.y,
          toX: waypoint.x,
          toY: waypoint.y,
          walls: walls,
        );
        return _towards(self, next, config.prowlSpeed, dt);
    }
  }

  GamePoint _towards(GamePoint from, GamePoint to, double speed, double dt) {
    final dx = to.x - from.x;
    final dy = to.y - from.y;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length <= config.stopDistance || length == 0) {
      return (x: 0, y: 0);
    }
    // Never step past where we are heading. Without this, a long frame
    // overshoots the point and the Tiger bounces around it forever (patrol
    // stalls and chasing jitters at low frame rates).
    final effectiveSpeed = dt > 0 && speed * dt > length ? length / dt : speed;
    return (x: dx / length * effectiveSpeed, y: dy / length * effectiveSpeed);
  }

  int _nearestPatrolIndex(GamePoint self) {
    if (patrolRoute.isEmpty) {
      return 0;
    }
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < patrolRoute.length; i++) {
      final d = _distance(self, patrolRoute[i]);
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
    return best;
  }
}

double _distance(GamePoint a, GamePoint b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}
