/// Detects a character entering a rectangular goal area, exactly once.
///
/// Pure Dart (no Flutter/Flame) so it can be unit tested on its own. A
/// character has entered when its centre point is inside the area, the same
/// rule `LevelPreviewGame` uses for its checkpoint (`containsPoint`).
///
/// The detector only reports the event. What happens next (pausing the game,
/// showing the result, scoring, audio, rewards) belongs to whoever handles
/// [onReached]; in the game that is `LevelOutcomeEvents.reportOutcome`.
class GoalDetector {
  GoalDetector({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.onReached,
  }) : assert(width > 0, 'width must be positive'),
       assert(height > 0, 'height must be positive');

  /// Builds a goal area of [width] x [height] centred on ([x], [y]).
  factory GoalDetector.centered({
    required double x,
    required double y,
    required double width,
    required double height,
    void Function()? onReached,
  }) => GoalDetector(
    left: x - width / 2,
    top: y - height / 2,
    width: width,
    height: height,
    onReached: onReached,
  );

  double left;
  double top;
  final double width;
  final double height;

  /// Called the first time a character enters the goal, and never again until
  /// [reset].
  void Function()? onReached;

  bool _reached = false;

  double get right => left + width;
  double get bottom => top + height;

  /// Whether the goal has already been reached.
  bool get reached => _reached;

  /// Whether ([x], [y]) is inside the goal area (edges included).
  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;

  /// Checks the character at ([x], [y]). Returns true only on the update when
  /// the goal is first reached; later calls return false.
  bool check(double x, double y) {
    if (_reached || !contains(x, y)) {
      return false;
    }
    _reached = true;
    onReached?.call();
    return true;
  }

  /// Moves the goal area so it is centred on ([x], [y]).
  void centerOn(double x, double y) {
    left = x - width / 2;
    top = y - height / 2;
  }

  /// Allows the goal to fire again, for example when a level is retried.
  void reset() => _reached = false;
}
