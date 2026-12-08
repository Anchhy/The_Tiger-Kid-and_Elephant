import 'package:material_ui/material_ui.dart';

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
    appBarTheme: const AppBarThemeData(
      backgroundColor: darkJungle,
      foregroundColor: parchment,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: sandstoneGold,
        foregroundColor: darkJungle,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: theme.outlinedButtonTheme.style?.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      ),
    ),
  );
}
