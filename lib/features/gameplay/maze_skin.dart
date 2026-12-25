import 'dart:ui';

/// Visual skin metadata for Levels 1, 2, and 3.
///
/// Levels 4 and 5 and optional theme previews intentionally return `null`
/// from [forLevel] so their appearance and rules remain unmodified.
enum MazeSkin {
  hall(
    number: 1,
    tierEn: 'Beginner',
    nameEn: 'Elephant Hall',
    nameKm: 'សាលដំរី',
    hintKm: 'ជ្រើសរើសផ្លូវ',
    hintEn: 'Choose your route.',
    light: Color(0xFF653E29),
    dark: Color(0xFF261513),
    frameBorder: Color(0xFFD9A45B),
    tiles: ['sand', 'stone', 'relief_tree', 'relief_lotus'],
  ),
  lake(
    number: 2,
    tierEn: 'Intermediate',
    nameEn: 'Lotus Lake',
    nameKm: 'បឹងឈូក',
    hintKm: 'ឆ្លងស្លឹកឈូក',
    hintEn: 'Cross the lotus pads.',
    light: Color(0xFF095664),
    dark: Color(0xFF062833),
    frameBorder: Color(0xFF8BD3DD),
    tiles: ['plank', 'water', 'lilies', 'pad', 'lotus'],
  ),
  temple(
    number: 3,
    tierEn: 'Advanced',
    nameEn: 'Jungle Temple',
    nameKm: 'ប្រាសាទព្រៃ',
    hintKm: 'ចូលច្រកខៀវបៃតង',
    hintEn: 'Use the teal portal.',
    light: Color(0xFF275336),
    dark: Color(0xFF0A2419),
    frameBorder: Color(0xFFC9A65B),
    tiles: ['limestone', 'moss', 'roots', 'guardian', 'gate_jade'],
  );

  const MazeSkin({
    required this.number,
    required this.tierEn,
    required this.nameEn,
    required this.nameKm,
    required this.hintKm,
    required this.hintEn,
    required this.light,
    required this.dark,
    required this.frameBorder,
    required this.tiles,
  });

  final int number;
  final String tierEn;
  final String nameEn;
  final String nameKm;
  final String hintKm;
  final String hintEn;
  final Color light;
  final Color dark;
  final Color frameBorder;
  final List<String> tiles;

  static const artPrefix = 'assets/images/maze/';
  static const iconPrefix = 'assets/images/icons/';

  String get background => 'assets/images/backgrounds/scene_$number.webp';

  String get headerCode => '0$number / ${nameEn.toUpperCase()}';

  static MazeSkin? forLevel(int number) => switch (number) {
    1 => hall,
    2 => lake,
    3 => temple,
    _ => null,
  };

  static MazeSkin? forLevelId(String id) => switch (id) {
    'level_01' => hall,
    'level_02' => lake,
    'level_03' => temple,
    _ => null,
  };
}
