import 'package:material_ui/material_ui.dart';

import '../features/gameplay/level_theme.dart';
import '../features/gameplay/maze_skin.dart';
import '../features/khmer_puzzle/widgets/angkor_puzzle_theme.dart';

const jungleGreen = Color(0xFF173A28);
const darkJungle = Color(0xFF10281D);
const parchment = Color(0xFFFBF4E4);
const sandstoneGold = Color(0xFFF1CE7F);
const templeBackground = 'assets/images/backgrounds/angkor_temple_maze_bg.jpg';

ThemeData gameTheme() {
  final theme = AngkorPuzzleTheme.storybookThemeData();
  return theme.copyWith(
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    // Route game feedback through GameAudio, including on Android devices
    // where Material controls would otherwise play a system click.
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(enableFeedback: false),
    ),
    textButtonTheme: const TextButtonThemeData(
      style: ButtonStyle(enableFeedback: false),
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: darkJungle,
      foregroundColor: parchment,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        enableFeedback: false,
        backgroundColor: sandstoneGold,
        foregroundColor: darkJungle,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: theme.outlinedButtonTheme.style?.copyWith(
        enableFeedback: false,
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      ),
    ),
  );
}

ThemeData puzzleTheme(LevelTheme theme, {MazeSkin? skin}) {
  final base = gameTheme();
  const palette = AngkorPuzzleTheme.light();
  final tokens = switch ((skin, theme)) {
    (MazeSkin.hall, _) => palette.copyWith(
      parchmentSurface: const Color(0xFFFFF6E6),
      stoneTile: const Color(0xFFF9E5C3),
      recessedTray: const Color(0xFFEED0A1),
      sandstoneBorder: const Color(0xFF9C693B),
      inkText: MazeSkin.hall.dark,
      mutedInk: MazeSkin.hall.light,
      stoneSelected: const Color(0xFFFFD37A),
    ),
    (MazeSkin.lake, _) => palette.copyWith(
      parchmentSurface: const Color(0xFFF0FBF8),
      stoneTile: const Color(0xFFD9F3EE),
      recessedTray: const Color(0xFFC0E6E1),
      sandstoneBorder: const Color(0xFF4B8B92),
      inkText: MazeSkin.lake.dark,
      mutedInk: MazeSkin.lake.light,
      stoneSelected: const Color(0xFFFFDF85),
    ),
    (MazeSkin.temple, _) => palette.copyWith(
      parchmentSurface: const Color(0xFFF3F8E9),
      stoneTile: const Color(0xFFE3EED3),
      recessedTray: const Color(0xFFD4E5BC),
      sandstoneBorder: const Color(0xFF6B8E55),
      inkText: MazeSkin.temple.dark,
      mutedInk: MazeSkin.temple.light,
      stoneSelected: const Color(0xFFFFDF8D),
    ),
    (null, LevelTheme.classic) => palette,
    (null, LevelTheme.jungle) => palette.copyWith(
      parchmentSurface: const Color(0xFFF3F8E9),
      stoneTile: const Color(0xFFE3EED3),
      recessedTray: const Color(0xFFD7E7C1),
      sandstoneBorder: const Color(0xFF75965E),
      inkText: theme.background,
      mutedInk: theme.wall,
      stoneSelected: const Color(0xFFFFDF8D),
    ),
    (null, LevelTheme.temple) => palette.copyWith(
      parchmentSurface: const Color(0xFFFFF2DF),
      stoneTile: const Color(0xFFFFE1BD),
      recessedTray: const Color(0xFFECC599),
      sandstoneBorder: const Color(0xFFAD7649),
      inkText: theme.background,
      mutedInk: theme.wall,
      stoneSelected: const Color(0xFFFFCC70),
    ),
  };
  return base.copyWith(
    scaffoldBackgroundColor: tokens.parchmentSurface,
    extensions: [tokens],
  );
}

BoxDecoration mazePanel(
  MazeSkin skin, {
  double radius = 14,
  double borderWidth = 1.4,
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: sandstoneGold, width: borderWidth),
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      skin.light.withValues(alpha: .94),
      skin.dark.withValues(alpha: .96),
    ],
  ),
  boxShadow: const [
    BoxShadow(color: Color(0x66000000), offset: Offset(0, 3), blurRadius: 6),
  ],
);

/// Menu and playfield backdrops only. Availability comes from the maze loader.
String sceneForLevel(int number) => switch (number) {
  1 || 2 || 3 || 4 || 5 => 'assets/images/backgrounds/scene_$number.webp',
  _ => templeBackground,
};
