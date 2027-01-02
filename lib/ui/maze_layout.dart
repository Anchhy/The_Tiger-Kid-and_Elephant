import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../features/gameplay/level_game_factory.dart';
import '../features/gameplay/maze_skin.dart';
import '../l10n/khmer.dart';
import '../services/game_audio.dart';
import 'direction_pad.dart';
import 'feedback_pop.dart';
import 'game_theme.dart';
import 'sound_toggle.dart';

/// Responsive portrait-first and landscape gameplay shell for Levels 1–3.
class MazeLayout extends StatefulWidget {
  const MazeLayout({
    super.key,
    required this.game,
    required this.board,
    required this.onBack,
    required this.onPause,
    required this.enabled,
    required this.message,
    required this.correct,
  });

  final VillageTrailGame game;
  final Widget board;
  final VoidCallback? onBack;
  final VoidCallback? onPause;
  final bool enabled;
  final String? message;
  final bool? correct;

  @override
  State<MazeLayout> createState() => _MazeLayoutState();
}

class _MazeLayoutState extends State<MazeLayout> {
  bool _leftHanded = false;

  MazeSkin get _skin => widget.game.skin!;

  @override
  Widget build(BuildContext context) {
    final blurDisabled = MediaQuery.disableAnimationsOf(context);
    final background = Image.asset(
      _skin.background,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: blurDisabled
              ? background
              : ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: 3.5,
                    sigmaY: 3.5,
                    tileMode: TileMode.clamp,
                  ),
                  child: background,
                ),
        ),
        ColoredBox(color: _skin.dark.withValues(alpha: .58)),
        SafeArea(
          minimum: const EdgeInsets.all(6),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: LayoutBuilder(builder: _buildResponsiveLayout),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResponsiveLayout(BuildContext context, BoxConstraints box) {
    final wide = box.maxWidth > box.maxHeight && box.maxWidth >= 400;
    final panelWidth = wide
        ? (box.maxWidth * .52).clamp(268.0, 500.0)
        : math.min(620.0, box.maxWidth);
    final compact = box.maxHeight < (wide ? 320 : 680);
    final headerHeight = compact ? 48.0 : 60.0;
    final statsHeight = compact ? 34.0 : 48.0;
    final gap = compact ? 3.0 : 8.0;
    final objectiveHeight = compact ? 38.0 : 54.0;
    // On short landscape displays put counters above the board so the pad
    // never has to shrink below the 48 dp Android touch target.
    final splitHud = wide && box.maxHeight < 240;
    final remaining =
        box.maxHeight - headerHeight - gap - (splitHud ? 0 : statsHeight + gap);
    final preferredControlsHeight = wide
        ? remaining
        : remaining - panelWidth - objectiveHeight - 2 * gap;
    final buttonSize = math
        .min((panelWidth - 120) / 3, (preferredControlsHeight - 8) / 3)
        .clamp(48.0, 72.0);

    final header = SizedBox(
      height: headerHeight,
      child: Row(
        children: [
          _headerAction(Icons.grid_view_rounded, 'ថយក្រោយ', widget.onBack),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _bilingualCaption(
                _skin.headerCode,
                _skin.nameKm,
                firstSize: 12.5,
                secondSize: 24,
                firstGold: true,
              ),
            ),
          ),
          _headerAction(Icons.pause_rounded, 'ផ្អាក', widget.onPause),
        ],
      ),
    );

    final stats = Container(
      height: statsHeight,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: mazePanel(_skin, radius: 24),
      child: _HudStatsBar(game: widget.game),
    );

    final count = widget.game.gateCount;
    final objective = Container(
      height: objectiveHeight,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xDC10100F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: sandstoneGold.withValues(alpha: .32)),
      ),
      child: _bilingualCaption(
        'ប្រមូលពាក្យទាំង${khmerNumber(count)} រួចទៅរកដំរី។',
        'Solve $count word puzzles, then reach the elephant.',
        firstSize: 16.5,
        secondSize: 13.5,
        firstGold: true,
      ),
    );

    final controlsHeight = buttonSize * 3 + 8;
    final controls = SizedBox(
      height: controlsHeight,
      child: Row(
        textDirection: _leftHanded ? TextDirection.rtl : TextDirection.ltr,
        children: [
          Expanded(child: _buildUtilityTray(context)),
          const SizedBox(width: 6),
          DirectionPad(
            key: GlobalObjectKey(widget.game),
            skin: _skin,
            movement: widget.game.movement,
            enabled: widget.enabled,
            buttonSize: buttonSize,
            onWait: widget.game.stopMovement,
            onStep: widget.game.stepDirection,
          ),
        ],
      ),
    );

    final topHud = [
      header,
      SizedBox(height: gap),
      if (!splitHud) ...[stats, SizedBox(height: gap)],
    ];
    final playArea = [
      if (splitHud) ...[stats, SizedBox(height: gap)],
      objective,
      SizedBox(height: gap),
      Expanded(child: widget.board),
    ];

    if (wide) {
      return Row(
        textDirection: _leftHanded ? TextDirection.rtl : TextDirection.ltr,
        children: [
          Expanded(child: Column(children: playArea)),
          SizedBox(width: gap * 2),
          SizedBox(
            width: panelWidth,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ...topHud,
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(width: panelWidth, child: controls),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final maxControlsSlot = math.min(
      controlsHeight,
      math.max(152.0, remaining - objectiveHeight - 2 * gap - 140),
    );
    return SizedBox(
      width: panelWidth,
      child: Column(
        children: [
          ...topHud,
          ...playArea,
          SizedBox(height: gap),
          SizedBox(
            height: maxControlsSlot,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: panelWidth, child: controls),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerAction(IconData icon, String tooltip, VoidCallback? onPressed) {
    return DecoratedBox(
      decoration: mazePanel(_skin, radius: 14),
      child: IconButton(
        tooltip: tooltip,
        style: IconButton.styleFrom(
          minimumSize: const Size.square(48),
          foregroundColor: parchment,
          disabledForegroundColor: parchment.withValues(alpha: .45),
        ),
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }

  Widget _buildUtilityTray(BuildContext context) {
    final message = widget.message;
    final swapButton = _headerAction(
      Icons.swap_horiz_rounded,
      'ប្ដូរដៃ',
      widget.enabled
          ? () {
              widget.game.stopMovement();
              AudioScope.play(context, GameCue.tap);
              setState(() => _leftHanded = !_leftHanded);
            }
          : null,
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: message == null
                  ? _bilingualCaption(
                      _skin.hintKm,
                      _skin.hintEn,
                      key: ValueKey(_skin),
                      firstSize: 14.5,
                      secondSize: 12,
                      firstGold: true,
                    )
                  : FittedBox(
                      key: ValueKey(message),
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: 156,
                        child: Text(
                          message,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            fontWeight: FontWeight.bold,
                            color: widget.correct == true
                                ? const Color(0xFFCAFFA4)
                                : parchment,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: const Color(0xBD10100F),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sandstoneGold.withValues(alpha: .24)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    swapButton,
                    const SizedBox(height: 3),
                    _bilingualCaption(
                      'ប្ដូរដៃ',
                      'Swap side',
                      firstSize: 11.5,
                      secondSize: 10.5,
                    ),
                  ],
                ),
              ),
              if (AudioScope.of(context) != null)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DecoratedBox(
                        decoration: mazePanel(_skin, radius: 14),
                        child: const SoundToggle(compact: true),
                      ),
                      const SizedBox(height: 3),
                      _bilingualCaption(
                        'សំឡេង',
                        'Sound',
                        firstSize: 11.5,
                        secondSize: 10.5,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _bilingualCaption(
  String first,
  String second, {
  Key? key,
  double firstSize = 14,
  double secondSize = 12,
  bool firstGold = false,
}) {
  Widget line(String text, double size, Color color) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: size,
      color: color,
      height: 1.45,
      fontWeight: FontWeight.w700,
      shadows: const [
        Shadow(color: Colors.black, offset: Offset(0, 1), blurRadius: 3),
      ],
    ),
  );
  return FittedBox(
    key: key,
    fit: BoxFit.scaleDown,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        line(first, firstSize, firstGold ? const Color(0xFFFFE7AD) : parchment),
        line(second, secondSize, parchment),
      ],
    ),
  );
}

class _HudStatsBar extends StatelessWidget {
  const _HudStatsBar({required this.game});

  final VillageTrailGame game;

  @override
  Widget build(BuildContext context) {
    Widget mazeAsset(String name) => Image.asset(
      '${MazeSkin.artPrefix}$name.png',
      width: 28,
      height: 28,
      excludeFromSemantics: true,
    );

    Widget iconAsset(String name) => Image.asset(
      '${MazeSkin.iconPrefix}$name.png',
      width: 26,
      height: 26,
      excludeFromSemantics: true,
    );

    Widget counter({
      required Widget leading,
      required String text,
      required String semanticLabel,
      bool celebrate = true,
    }) {
      return Semantics(
        liveRegion: true,
        label: semanticLabel,
        excludeSemantics: true,
        child: FeedbackPop(
          key: ValueKey(text),
          celebrate: celebrate,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leading,
              const SizedBox(width: 5),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: parchment,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final lives = game.remainingLives;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<int>(
            valueListenable: game.clearedGates,
            builder: (_, cleared, _) => counter(
              leading: mazeAsset('scroll'),
              text:
                  'ច្រក ${khmerNumber(cleared)} / ${khmerNumber(game.gateCount)}',
              semanticLabel:
                  'បានបើក ${khmerNumber(cleared)} ក្នុងចំណោមច្រកទាំង ${khmerNumber(game.gateCount)}',
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(
              Icons.arrow_forward_rounded,
              color: sandstoneGold,
              size: 17,
            ),
          ),
          mazeAsset('elephant_idle'),
          const SizedBox(width: 14),
          ValueListenableBuilder<int>(
            valueListenable: game.puzzleScore,
            builder: (_, score, _) => counter(
              leading: iconAsset('star'),
              text: 'ពិន្ទុ ${khmerNumber(score)}',
              semanticLabel: 'ពិន្ទុល្បែងផ្គុំ ${khmerNumber(score)}',
            ),
          ),
          const SizedBox(width: 14),
          counter(
            leading: lives == 0
                ? const Icon(
                    Icons.heart_broken,
                    color: Color(0xFFFF755A),
                    size: 25,
                  )
                : iconAsset('heart'),
            text: 'ជីវិត ${khmerNumber(lives)}',
            semanticLabel: 'ជីវិត ${khmerNumber(lives)}',
            celebrate: lives > 0,
          ),
        ],
      ),
    );
  }
}
