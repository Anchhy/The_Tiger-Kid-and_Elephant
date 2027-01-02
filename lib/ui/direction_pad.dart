import 'package:material_ui/material_ui.dart';

import '../features/gameplay/maze_skin.dart';
import '../features/gameplay/movement/movement_state.dart';
import '../services/game_audio.dart';
import 'game_theme.dart';

class DirectionPad extends StatefulWidget {
  const DirectionPad({
    super.key,
    required this.movement,
    required this.enabled,
    this.buttonSize = 56,
    this.skin,
    this.onWait,
    this.onStep,
  });

  final MazeSkin? skin;
  final MovementState movement;
  final bool enabled;
  final double buttonSize;
  final VoidCallback? onWait;
  final ValueChanged<MovementDirection>? onStep;

  @override
  State<DirectionPad> createState() => _DirectionPadState();
}

class _DirectionPadState extends State<DirectionPad> {
  final _pointers = <int, MovementDirection>{};
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) _clear();
      },
    );
  }

  @override
  void didUpdateWidget(DirectionPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || oldWidget.movement != widget.movement) {
      _pointers.clear();
      oldWidget.movement.setTouchDirections(const []);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _pointers.clear();
    widget.movement.setTouchDirections(const []);
    super.dispose();
  }

  void _clear() {
    if (_pointers.isEmpty) return;
    setState(_pointers.clear);
    widget.movement.setTouchDirections(const []);
  }

  void _press(int pointer, MovementDirection direction) {
    widget.movement.clearDrag();
    setState(() => _pointers[pointer] = direction);
    widget.movement.setTouchDirections(_pointers.values);
  }

  void _release(int pointer) {
    if (!_pointers.containsKey(pointer)) return;
    setState(() => _pointers.remove(pointer));
    widget.movement.setTouchDirections(_pointers.values);
  }

  Widget _button(MovementDirection direction, IconData icon) {
    final held = _pointers.containsValue(direction);
    final skin = widget.skin;
    return Semantics(
      label: switch (direction) {
        MovementDirection.up => 'ដើរឡើងលើ',
        MovementDirection.down => 'ដើរចុះក្រោម',
        MovementDirection.left => 'ដើរទៅឆ្វេង',
        MovementDirection.right => 'ដើរទៅស្ដាំ',
      },
      button: true,
      enabled: widget.enabled,
      onTap: widget.enabled && widget.onStep != null
          ? () => widget.onStep!(direction)
          : null,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: widget.enabled
            ? (event) => _press(event.pointer, direction)
            : null,
        onPointerMove: (event) {
          final button = Offset.zero & Size.square(widget.buttonSize);
          if (!button.contains(event.localPosition)) _release(event.pointer);
        },
        onPointerUp: (event) => _release(event.pointer),
        onPointerCancel: (event) {
          if (_pointers.containsKey(event.pointer)) _clear();
        },
        child: AnimatedScale(
          duration: const Duration(milliseconds: 80),
          scale: held && skin != null ? .92 : 1,
          child: DecoratedBox(
            decoration: skin != null && !held && widget.enabled
                ? mazePanel(skin, radius: 16)
                : BoxDecoration(
                    color: !widget.enabled
                        ? const Color(0xFF30463A)
                        : held
                        ? sandstoneGold
                        : jungleGreen,
                    border: Border.all(
                      color: widget.enabled
                          ? sandstoneGold
                          : const Color(0xFF637361),
                      width: 1.4,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
            child: SizedBox.square(
              dimension: widget.buttonSize,
              child: Icon(
                icon,
                color: held ? darkJungle : parchment,
                size: skin == null
                    ? 32
                    : (widget.buttonSize * .62).clamp(28, 42),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _waitButton(BuildContext context, MazeSkin skin) {
    return SizedBox.square(
      dimension: widget.buttonSize,
      child: DecoratedBox(
        decoration: mazePanel(skin, radius: widget.buttonSize),
        child: TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.square(widget.buttonSize),
            foregroundColor: parchment,
            disabledForegroundColor: parchment.withValues(alpha: .45),
            shape: const CircleBorder(),
          ),
          onPressed: widget.enabled
              ? () {
                  AudioScope.play(context, GameCue.tap);
                  _clear();
                  if (widget.onWait != null) {
                    widget.onWait!();
                  } else {
                    widget.movement.clear();
                  }
                }
              : null,
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.more_horiz_rounded,
                    size: 14,
                    color: sandstoneGold,
                  ),
                  Text(
                    'ចាំ\nWait',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.skin case final skin?) {
      const gap = SizedBox(width: 4, height: 4);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(MovementDirection.up, Icons.keyboard_arrow_up),
          gap,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _button(MovementDirection.left, Icons.keyboard_arrow_left),
              gap,
              _waitButton(context, skin),
              gap,
              _button(MovementDirection.right, Icons.keyboard_arrow_right),
            ],
          ),
          gap,
          _button(MovementDirection.down, Icons.keyboard_arrow_down),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(MovementDirection.up, Icons.keyboard_arrow_up),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _button(MovementDirection.left, Icons.keyboard_arrow_left),
            const SizedBox(width: 8),
            _button(MovementDirection.down, Icons.keyboard_arrow_down),
            const SizedBox(width: 8),
            _button(MovementDirection.right, Icons.keyboard_arrow_right),
          ],
        ),
      ],
    );
  }
}
