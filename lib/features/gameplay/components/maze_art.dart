import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/cache.dart';
import 'package:flame/components.dart';

import '../config/level_config.dart';
import '../maze_skin.dart';
import 'kid_component.dart';
import 'tiger_component.dart';

/// Shared 128-unit tile and character artwork for Levels 1–3.
/// Static terrain tiles are baked once into an image by `MazeScenery`.
class MazeArt {
  MazeArt(this.skin, this.level);

  final MazeSkin skin;
  final LevelConfig level;

  static final images = Images(prefix: MazeSkin.artPrefix);

  static Future<void> load(MazeSkin skin) async {
    await images.loadAll([
      for (final name in [
        ...skin.tiles,
        'scroll',
        'kid_map',
        'kid_motion',
        'kid_happy',
        'tiger_idle',
        'tiger_step',
        'elephant_idle',
        'elephant_happy',
      ])
        '$name.png',
    ]);
  }

  Sprite sprite(String name) => Sprite(images.fromCache('$name.png'));

  KidPoses kidPoses() {
    final sheet = images.fromCache('kid_motion.png');
    // Each gait spans two rows of four frames on the motion sheet.
    List<Sprite> cycle(double top) => [
      for (var i = 0; i < 8; i++)
        Sprite(
          sheet,
          srcPosition: Vector2(
            7 + (i % 4) * sheet.width / 4,
            top + (i ~/ 4) * sheet.height / 4,
          ),
          srcSize: Vector2.all(300),
        ),
    ];
    return (
      idle: sprite('kid_map'),
      walk: cycle(0),
      run: cycle(624),
      happy: sprite('kid_happy'),
    );
  }

  final _paint = Paint()..filterQuality = FilterQuality.medium;
  final _gridLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  final pads = <Offset>[];
  final reflections = <Offset>[];
  final portals = <Offset>[];

  bool _hasOpenNeighbour(int row, int col) {
    for (final n in GridCoord(row, col).neighbours) {
      if (n.row >= 0 &&
          n.row < level.rows &&
          n.col >= 0 &&
          n.col < level.cols &&
          level.rawAsciiGrid[n.row][n.col] != '#') {
        return true;
      }
    }
    return false;
  }

  void tile(Canvas canvas, MazeTileType type, int row, int col) {
    final wall = type == MazeTileType.wall;
    final edgeRow = row == 0 || row == level.rows - 1;
    final edgeCol = col == 0 || col == level.cols - 1;
    final seed = row * 13 + col * 7;
    final cell = GridCoord(row, col);

    final isLakePad =
        skin == MazeSkin.lake &&
        !wall &&
        type == MazeTileType.safeAlcove &&
        _hasOpenNeighbour(row, col);

    final isTemplePortal =
        skin == MazeSkin.temple &&
        !wall &&
        type == MazeTileType.safeAlcove &&
        _hasOpenNeighbour(row, col);

    final texture = switch (skin) {
      MazeSkin.hall when !wall => 'sand',
      MazeSkin.hall when edgeRow && (edgeCol || col == level.cols ~/ 2) =>
        'relief_lotus',
      MazeSkin.hall =>
        seed % 4 == 0 || (edgeRow && col == 3) ? 'relief_tree' : 'stone',
      MazeSkin.lake when isLakePad => 'water',
      MazeSkin.lake when !wall => 'plank',
      MazeSkin.lake => seed % 3 == 0 ? 'lilies' : 'water',
      MazeSkin.temple when !wall => 'limestone',
      MazeSkin.temple when edgeRow && edgeCol => 'guardian',
      MazeSkin.temple => seed % 4 == 1 ? 'roots' : 'moss',
    };

    final image = images.fromCache('$texture.png');
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      const Rect.fromLTWH(-64, -64, 128, 128),
      _paint,
    );

    // Subtle tile seam lines improve grid legibility on mobile screens.
    _gridLine.color = switch (skin) {
      MazeSkin.hall => wall ? const Color(0x441B0E09) : const Color(0x2E4A2C18),
      MazeSkin.lake =>
        wall || isLakePad ? const Color(0x1803232C) : const Color(0x383B2312),
      MazeSkin.temple =>
        wall ? const Color(0x38081A10) : const Color(0x2C1F3323),
    };
    canvas.drawRect(const Rect.fromLTWH(-63, -63, 126, 126), _gridLine);

    if (isLakePad) {
      pads.add(_center(cell));
    } else if (texture == 'water' && seed.isEven) {
      reflections.add(_center(cell));
    }
    if (isTemplePortal) {
      portals.add(_center(cell));
    }
  }
}

Offset _center(GridCoord cell) =>
    Offset((cell.col + .5) * 128, (cell.row + .5) * 128);

/// Ground-plane visual feedback rendered beneath character sprites:
/// water reflections, interactive lotus pads, glowing temple portal shrines,
/// Tiger patrol paw prints, completed scroll badges, and character rings.
class MazeEffects extends Component {
  MazeEffects({
    required this.art,
    required this.kid,
    required this.tigers,
    required this.allGatesSolved,
  }) : super(priority: -1);

  final MazeArt art;
  final Kid kid;
  final List<Tiger> tigers;
  final bool Function() allGatesSolved;

  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;

  final _collected = <Offset, double>{};
  double _time = 0;

  double get time => _time;

  void collect(GridCoord cell) => _collected[_center(cell)] = _time;

  void reset() => _collected.clear();

  @override
  void update(double dt) => _time += dt;

  void _ring(Canvas c, Offset p, Color color, {double pulse = 0}) {
    final rect = Rect.fromCenter(
      center: p,
      width: 108 + pulse * 4,
      height: 46 + pulse * 2,
    );
    c.drawOval(
      rect.shift(const Offset(0, 7)).inflate(4),
      _fill..color = const Color(0x58000000),
    );
    c.drawOval(rect, _fill..color = color);
    c.drawOval(rect, _line..color = const Color(0xFFFFF4D6));
  }

  void _stamp(Canvas c, Offset p, String name, double size) {
    final image = MazeArt.images.fromCache('$name.png');
    c.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(center: p, width: size, height: size),
      _fill..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final player = kid.position.toOffset();
    final goal = _center(art.level.elephantGoal);
    final pulse = math.sin(_time * 3);

    // Level 2: subtle water glints & interactive pink-flowered lotus pads.
    if (art.skin == MazeSkin.lake) {
      for (final (i, p) in art.reflections.indexed) {
        final wave = math.sin(i * 7 + _time * 1.6);
        final glint = p + Offset(20 * wave, 11 * math.cos(i + _time));
        c.drawLine(
          glint,
          glint + Offset(18 + 8 * wave, -5),
          _line
            ..strokeWidth = 3.5
            ..color = const Color(0x4C96FFFF),
        );
      }
      _line.strokeWidth = 5;
      for (final p in art.pads) {
        final stepped = (p - player).distanceSquared < 4225;
        final phase = (_time * .72 + p.dx * .01) % 1;
        c.drawOval(
          Rect.fromCenter(
            center: p,
            width: 112 + phase * 50,
            height: 94 + phase * 42,
          ),
          _line
            ..color = const Color(
              0xFFB2FFFF,
            ).withValues(alpha: (1 - phase) * (stepped ? .95 : .52)),
        );
        final sinkOffset = Offset(0, stepped ? 8 : pulse * 2);
        _stamp(c, p + sinkOffset, 'lotus', stepped ? 110 : 122);
      }
    }

    // Level 3: glowing teal portal sanctuaries on reachable safe alcoves.
    if (art.skin == MazeSkin.temple) {
      for (final p in art.portals) {
        c.drawCircle(p, 56 + 5 * pulse, _fill..color = const Color(0x7800E8CE));
        _stamp(c, p, 'gate_jade', 120);
        c.drawOval(
          Rect.fromCenter(
            center: p + const Offset(0, 22),
            width: 36 + pulse * 5,
            height: 52,
          ),
          _line..color = const Color(0xCC84FFFF),
        );
      }
    }

    // Tiger patrol paw prints & red warning ring beneath each Tiger.
    for (final tiger in tigers) {
      final route = tiger.brain.patrolRoute;
      if (route.length >= 2) {
        for (var i = 0; i < route.length; i++) {
          final a = route[i];
          final b = route[(i + 1) % route.length];
          final path = Offset(b.x - a.x, b.y - a.y);
          final steps = (path.distance / 128).round();
          if (steps <= 0) continue;
          for (var j = 0; j < steps; j++) {
            final p = Offset(a.x, a.y) + path * (j / steps);
            if ((p - tiger.position.toOffset()).distanceSquared < 4900) {
              continue;
            }
            c.save();
            c.translate(p.dx, p.dy);
            c.rotate(path.direction + math.pi / 2);
            _fill.color = art.skin == MazeSkin.lake
                ? const Color(0xAD8E241A)
                : const Color(0xB396291E);
            c.drawOval(const Rect.fromLTWH(-15, -3, 30, 22), _fill);
            for (var toe = -1; toe <= 1; toe++) {
              c.drawCircle(Offset(toe * 16, -18 + toe.abs() * 6.5), 6.0, _fill);
            }
            c.restore();
          }
        }
      }
      _ring(
        c,
        tiger.position.toOffset() + const Offset(0, 38),
        const Color(0xFFC92A22),
        pulse: tiger.brain.isChasing ? pulse.abs() * 1.4 : 0,
      );
    }

    // Elephant green sanctuary destination ring.
    _ring(
      c,
      goal + const Offset(0, 40),
      const Color(0xFF008863),
      pulse: allGatesSolved() ? pulse : 0,
    );

    // Completed puzzle scroll markers with golden burst + green checkmark.
    for (final entry in _collected.entries) {
      final p = entry.key;
      final age = (_time - entry.value) * 1.8;
      if (age < 1) {
        c.drawCircle(
          p,
          34 + age * 64,
          _line..color = const Color(0xFFFFE062).withValues(alpha: 1 - age),
        );
      }
      c.drawCircle(p, 31, _fill..color = const Color(0xFFFFD878));
      c.drawCircle(p, 26, _fill..color = const Color(0xFF177355));
      _line.color = const Color(0xFFFFFFFF);
      c.drawLine(p - const Offset(11, 0), p + const Offset(-3, 8), _line);
      c.drawLine(p + const Offset(-3, 8), p + const Offset(13, -10), _line);
    }

    // Kid blue selection ring with soft shadow.
    _ring(c, player + Offset(0, 42 + pulse * 1.5), const Color(0xFF087FEA));
  }
}

/// Foreground badges and ambient particles rendered above characters so
/// the Tiger red `!` warning and Elephant green flag are never occluded.
class MazeForegroundEffects extends Component {
  MazeForegroundEffects({
    required this.art,
    required this.effects,
    required this.tigers,
    required this.allGatesSolved,
  }) : super(priority: 3);

  final MazeArt art;
  final MazeEffects effects;
  final List<Tiger> tigers;
  final bool Function() allGatesSolved;

  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.5
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final t = effects.time;
    final pulse = math.sin(t * 3.5);

    // Tiger red warning indicator badge (!).
    for (final tiger in tigers) {
      final lift = tiger.brain.isChasing ? 4 * pulse.abs() : 0.0;
      final alert = tiger.position.toOffset() + Offset(42, -52 - lift);
      c.drawCircle(
        alert + const Offset(0, 3),
        27,
        _fill..color = const Color(0x55000000),
      );
      c.drawCircle(alert, 26, _fill..color = const Color(0xFFFFF3DC));
      c.drawCircle(alert, 21.5, _fill..color = const Color(0xFFC41E18));
      c.drawLine(
        alert - const Offset(0, 11),
        alert + const Offset(0, 2),
        _line..color = const Color(0xFFFFFFFF),
      );
      c.drawCircle(
        alert + const Offset(0, 10.5),
        3.2,
        _fill..color = const Color(0xFFFFFFFF),
      );
    }

    // Elephant green destination flag badge.
    final goal = _center(art.level.elephantGoal);
    final flagLift = allGatesSolved() ? 3 * pulse : 0.0;
    final flag = goal + Offset(46, -54 - flagLift);
    c.drawCircle(
      flag + const Offset(0, 3),
      26,
      _fill..color = const Color(0x55000000),
    );
    c.drawCircle(flag, 25, _fill..color = const Color(0xFFFFFFFF));
    c.drawCircle(flag, 20.5, _fill..color = const Color(0xFF008863));
    c.drawLine(
      flag + const Offset(-6, 11),
      flag + const Offset(-6, -10),
      _line..color = const Color(0xFFFFFFFF),
    );
    final banner = Path()
      ..moveTo(flag.dx - 5, flag.dy - 10)
      ..lineTo(flag.dx + 11, flag.dy - 5)
      ..lineTo(flag.dx - 5, flag.dy + 1)
      ..close();
    c.drawPath(banner, _fill..color = const Color(0xFFFFFFFF));

    // Level 3: subtle drifting fireflies and magical temple particles.
    if (art.skin == MazeSkin.temple) {
      for (var i = 0; i < 16; i++) {
        final p = Offset(
          (i * 373 % art.level.cols + .5) * 128 + math.sin(i + t * .9) * 34,
          ((i * 167 + i * i) % art.level.rows + .5) * 128 +
              math.cos(i * 5 + t * .85) * 32,
        );
        final glow = 0.55 + 0.45 * math.sin(i * 2.1 + t * 2.4);
        c.drawCircle(
          p,
          8 * glow,
          _fill
            ..color =
                (i % 3 == 0 ? const Color(0xFF64FFDA) : const Color(0xFFFFE57F))
                    .withValues(alpha: .24 * glow),
        );
        c.drawCircle(
          p,
          2.6 + 1.4 * glow,
          _fill
            ..color =
                (i % 3 == 0 ? const Color(0xFFB2FFFC) : const Color(0xFFFFF59D))
                    .withValues(alpha: .88 * glow),
        );
      }
    }
  }
}

/// Golden parchment scroll checkpoint marker matching the reference design.
/// Preserves the 72×93 interaction bounds used by `VillageTrailGame`.
class ScrollMarker extends PositionComponent {
  ScrollMarker(Vector2 center)
    : super(
        position: center,
        anchor: Anchor.center,
        size: Vector2(72, 93),
        priority: -1,
      );

  final Sprite _sprite = Sprite(MazeArt.images.fromCache('scroll.png'));
  final _paint = Paint();
  double _time = 0;

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final p = Offset(width / 2, height / 2);
    final bob = 2.8 * math.sin(_time * 3);
    canvas.drawCircle(
      p + const Offset(0, 5),
      56,
      _paint..color = const Color(0x4D000000),
    );
    canvas.drawCircle(p, 56, _paint..color = const Color(0xFFFFC751));
    canvas.drawCircle(p, 51, _paint..color = const Color(0xFF4C240D));
    _sprite.render(
      canvas,
      position: Vector2(p.dx, p.dy + bob),
      size: Vector2.all(98),
      anchor: Anchor.center,
    );
  }
}
