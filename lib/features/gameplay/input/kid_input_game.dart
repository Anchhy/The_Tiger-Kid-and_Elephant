import 'package:flame/events.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../collision/wall_map.dart';
import '../components/kid_component.dart';
import '../movement/movement_state.dart';

/// A Flame game base that wires keyboard and drag input to the player's
/// [MovementState] and owns a [Kid] component.
///
/// M5 can extend this class (or copy the two input overrides) when the maze
/// scene is ready; no movement logic needs to be duplicated.
class KidMovementGame extends FlameGame with KeyboardEvents, DragCallbacks {
  KidMovementGame({MovementState? movement, super.camera})
    : movement = movement ?? MovementState() {
    // Added in the constructor, like FlameGame's own camera and world, so the
    // player is present before any host-specific onLoad runs.
    attachKid(Kid(movement: this.movement));
  }

  final MovementState movement;
  Kid? kid;

  Component get gameplayScene => this;

  WallMap _walls = WallMap.empty;

  /// Solid maze geometry the player collides with. Empty by default, so the
  /// player only stops at the game bounds until a level supplies walls.
  WallMap get walls => _walls;

  set walls(WallMap value) {
    _walls = value;
    kid?.walls = value;
  }

  /// Replaces the current player with [player] and adds it to the game.
  void attachKid(Kid player) {
    kid?.removeFromParent();
    kid = player;
    player.walls = _walls;
    gameplayScene.add(player);
  }

  static MovementDirection? _directionFor(LogicalKeyboardKey key) {
    return switch (key) {
      LogicalKeyboardKey.keyW ||
      LogicalKeyboardKey.arrowUp => MovementDirection.up,
      LogicalKeyboardKey.keyS ||
      LogicalKeyboardKey.arrowDown => MovementDirection.down,
      LogicalKeyboardKey.keyA ||
      LogicalKeyboardKey.arrowLeft => MovementDirection.left,
      LogicalKeyboardKey.keyD ||
      LogicalKeyboardKey.arrowRight => MovementDirection.right,
      _ => null,
    };
  }

  static bool _isSprintKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight;
  }

  void _syncKeyboard(Set<LogicalKeyboardKey> keysPressed) {
    movement.clearKeyboard();
    for (final key in keysPressed) {
      final direction = _directionFor(key);
      if (direction != null) {
        movement.press(direction);
      }
    }
    movement.setSprinting(keysPressed.any(_isSprintKey));
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (paused) return KeyEventResult.ignored;
    // Syncing from the full pressed-key set also handles key releases that
    // happen while the game widget does not have focus.
    _syncKeyboard(keysPressed);

    final eventKeyIsRelevant =
        _directionFor(event.logicalKey) != null ||
        _isSprintKey(event.logicalKey);
    final aKeyIsPressed = keysPressed.any(
      (key) => _directionFor(key) != null || _isSprintKey(key),
    );
    return eventKeyIsRelevant || aKeyIsPressed
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (!paused) {
      movement.setDragDelta(event.canvasDelta.x, event.canvasDelta.y);
    }
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    movement.clearDrag();
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    movement.clearDrag();
  }

  @override
  void pauseEngine() {
    movement.clear();
    super.pauseEngine();
  }

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) movement.clear();
    super.lifecycleStateChange(state);
  }
}
