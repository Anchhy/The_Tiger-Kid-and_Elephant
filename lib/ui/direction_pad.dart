import 'package:material_ui/material_ui.dart';

import '../features/gameplay/movement/movement_state.dart';
import 'game_theme.dart';

class DirectionPad extends StatefulWidget {
  const DirectionPad({
    super.key,
    required this.movement,
    required this.enabled,
    this.buttonSize = 56,
  });

  final MovementState movement;
  final bool enabled;
  final double buttonSize;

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
    return Semantics(
      label: switch (direction) {
        MovementDirection.up => 'ដើរឡើងលើ',
        MovementDirection.down => 'ដើរចុះក្រោម',
        MovementDirection.left => 'ដើរទៅឆ្វេង',
        MovementDirection.right => 'ដើរទៅស្ដាំ',
      },
      button: true,
      enabled: widget.enabled,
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
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: !widget.enabled
                ? const Color(0xFF30463A)
                : held
                ? sandstoneGold
                : jungleGreen,
            border: Border.all(
              color: widget.enabled ? sandstoneGold : const Color(0xFF637361),
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: SizedBox.square(
            dimension: widget.buttonSize,
            child: Icon(icon, color: held ? darkJungle : parchment, size: 32),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
