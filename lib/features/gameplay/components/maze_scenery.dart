import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../config/level_config.dart';
import '../level_theme.dart';
import 'maze_art.dart';

/// Bake the decorations once. No hit boxes, per-frame path construction or RNG.
class MazeScenery extends Component {
  MazeScenery(this.grid, this.theme, this.tileSize, {this.art})
    : super(priority: -3);
  final List<List<MazeTileType>> grid;
  final MazeArt? art;
  final LevelTheme theme;
  final double tileSize;
  Image? _board;

  @override
  void onMount() {
    super.onMount();
    art?.pads.clear();
    art?.reflections.clear();
    art?.portals.clear();
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    for (final (row, cells) in grid.indexed) {
      for (final (col, type) in cells.indexed) {
        canvas.save();
        canvas.translate((col + .5) * tileSize, (row + .5) * tileSize);
        canvas.scale(tileSize / 128);
        if (art case final textures?) {
          textures.tile(canvas, type, row, col);
        } else {
          _tile(canvas, type, row * 13 + col * 7);
        }
        canvas.restore();
      }
    }
    final picture = recorder.endRecording();
    _board = picture.toImageSync(
      (grid.first.length * tileSize).ceil(),
      (grid.length * tileSize).ceil(),
    );
    picture.dispose();
  }

  final _paint = Paint();

  @override
  void render(Canvas canvas) {
    if (_board case final image?) canvas.drawImage(image, Offset.zero, _paint);
  }

  void release() {
    _board?.dispose();
    _board = null;
  }

  @override
  void onRemove() {
    release();
    super.onRemove();
  }

  void _tile(Canvas c, MazeTileType type, int seed) {
    final wall = type == MazeTileType.wall;
    final jungle = theme == LevelTheme.jungle;
    final fill = Paint()..color = wall ? theme.wall : theme.floor;
    c.drawRect(const Rect.fromLTRB(-63, -63, 63, 63), fill);
    if (wall) {
      if (jungle) {
        // Layered palm fronds with a sunlit edge.
        c.rotate(seed * .84);
        for (var i = 0; i < 7; i++) {
          c.rotate(2 * math.pi / 7);
          final leaf = Path()
            ..moveTo(0, 5)
            ..quadraticBezierTo(-29, -28, 5, -61)
            ..quadraticBezierTo(28, -18, 0, 5);
          c.drawPath(
            leaf,
            fill
              ..color = i.isEven
                  ? const Color(0xFF297451)
                  : const Color(0xFF38925C),
          );
          c.drawPath(
            Path()
              ..moveTo(0, 4)
              ..quadraticBezierTo(-29, -28, 5, -61)
              ..quadraticBezierTo(-6, -22, 0, 4),
            fill..color = const Color(0x5532DE77),
          );
        }
        c.drawCircle(Offset.zero, 12, fill..color = const Color(0xFF154632));
        if (seed % 5 == 0) {
          c.drawCircle(Offset.zero, 7, fill..color = const Color(0xFFFFBD64));
        }
      } else {
        // Shadowed courses of sandstone with recessed lotus rosettes.
        c.drawRect(
          const Rect.fromLTRB(-60, -60, 60, 48),
          fill..color = const Color(0xFFAF704A),
        );
        c.drawRect(
          const Rect.fromLTRB(-60, -60, 60, -52),
          fill..color = const Color(0xFFDB9961),
        );
        c.drawRect(
          const Rect.fromLTRB(-49, -41, 49, 36),
          fill..color = theme.wall,
        );
        if (seed % 3 == 0) {
          for (var i = 0; i < 8; i++) {
            c.rotate(math.pi / 4);
            c.drawOval(
              const Rect.fromLTRB(-8, -35, 8, -6),
              fill..color = const Color(0xFFD68A52),
            );
          }
          c.drawCircle(Offset.zero, 9, fill..color = theme.floor);
        } else {
          c.drawRect(
            const Rect.fromLTRB(-44, -36, 44, 31),
            fill..color = const Color(0xFF995B40),
          );
        }
      }
      return;
    }
    if (jungle) {
      c.rotate(seed * math.pi / 2);
      for (var i = 0; i < 3; i++) {
        c.drawCircle(
          Offset(-46.0 + i * 13, -44.0 + 9 * (i % 2)),
          4 + i.toDouble(),
          fill..color = const Color(0x44878039),
        );
      }
    } else {
      c.drawRect(
        const Rect.fromLTRB(-55, -55, 55, 55),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x44A46642),
      );
      c.save();
      c.rotate(math.pi / 4);
      c.drawRect(
        const Rect.fromLTRB(-12, -12, 12, 12),
        fill..color = const Color(0x44A46642),
      );
      c.restore();
    }
    if (type == MazeTileType.elephantGoal) {
      c.drawCircle(Offset.zero, 62, fill..color = const Color(0xFFFFFBDA));
      c.drawCircle(
        Offset.zero,
        58,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = const Color(0xFFDD8A18),
      );
    }
  }
}
