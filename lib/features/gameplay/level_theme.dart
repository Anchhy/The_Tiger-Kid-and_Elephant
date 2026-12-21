import 'dart:ui';

/// Visual data only. Maze geometry, checkpoint IDs and patrols come from LevelConfig.
enum LevelTheme {
  classic(
    '',
    Color(0xFF14271F),
    Color(0xFF34493A),
    Color(0xFFDBBC78),
    Color(0xFF5D6F4F),
  ),
  jungle(
    'ព្រៃឈើ',
    Color(0xFF082D26),
    Color(0xFF145340),
    Color(0xFFDFDCA0),
    Color(0xFF548657),
  ),
  temple(
    'ប្រាសាទបុរាណ',
    Color(0xFF311E25),
    Color(0xFF804832),
    Color(0xFFFFD89B),
    Color(0xFFA4684E),
  );

  const LevelTheme(
    this.label,
    this.background,
    this.wall,
    this.floor,
    this.locked,
  );

  final String label;
  final Color background;
  final Color wall;
  final Color floor;
  final Color locked;

  static LevelTheme forLevel(String id) => switch (id) {
    'level_03' => jungle,
    'level_04' => temple,
    _ => classic,
  };
}
