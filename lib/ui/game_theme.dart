import 'package:material_ui/material_ui.dart';

import '../features/gameplay/level_theme.dart';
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

ThemeData puzzleTheme(LevelTheme theme) {
  final base = gameTheme();
  const palette = AngkorPuzzleTheme.light();
  final tokens = switch (theme) {
    LevelTheme.classic => palette,
    LevelTheme.jungle => palette.copyWith(
      parchmentSurface: const Color(0xFFF3F8E9),
      stoneTile: const Color(0xFFE3EED3),
      recessedTray: const Color(0xFFD7E7C1),
      sandstoneBorder: const Color(0xFF75965E),
      inkText: theme.background,
      mutedInk: theme.wall,
      stoneSelected: const Color(0xFFFFDF8D),
    ),
    LevelTheme.temple => palette.copyWith(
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
