/// Paths relative to Flame's `assets/images/` image directory.
abstract final class CharacterSprites {
  static const _directory = 'characters/Sprites';

  static const kidReady = '$_directory/kid/reactions/01_ready.png';
  static const kidReadMap = '$_directory/kid/reactions/02_read_map.png';
  static const kidStartled = '$_directory/kid/reactions/04_startled.png';
  static const kidCelebrate = '$_directory/kid/reactions/06_celebrate.png';
  static const elephant = '$_directory/elephant/walk/04.png';

  static final kidWalk = _sequence('kid/walk');
  static final kidRun = _sequence('kid/run');
  static final tigerWalk = _sequence('tiger/walk');

  static String asset(String sprite) => 'assets/images/$sprite';

  static List<String> _sequence(String directory) => List.unmodifiable([
    for (var frame = 1; frame <= 6; frame++)
      '$_directory/$directory/0$frame.png',
  ]);
}
