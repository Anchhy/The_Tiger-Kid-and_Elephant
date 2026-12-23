import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'level_config.dart';

/// The JSON file that defines each playable level.
///
/// To add a level, put its maze in `assets/data/mazes/` (same format as the
/// existing files) and add one entry here. Nothing else in the game needs to
/// change: the level selector, the Flame scene, the walls, the gates and the
/// Tigers are all built from the loaded [LevelConfig].
const mazeLevelAssets = {
  firstLevelId: 'assets/data/mazes/level_01.json',
  secondLevelId: 'assets/data/mazes/level_02.json',
  thirdLevelId: 'assets/data/mazes/level_03.json',
};

/// Loads, checks and caches maze levels stored as JSON assets.
///
/// Every level goes through the same path: decode, [LevelConfig.fromJson],
/// a level-number check and [LevelConfig.validateMaze]. A broken file is
/// reported as a [FormatException] instead of producing a broken scene.
///
/// Loading is asynchronous; [levelFor] then returns the cached level
/// synchronously, which is what the game factory needs.
class MazeLevelLoader {
  MazeLevelLoader({AssetBundle? bundle, Map<String, String>? assets})
    : _bundle = bundle,
      _assets = assets ?? mazeLevelAssets;

  /// Shared loader used by the app.
  static final MazeLevelLoader instance = MazeLevelLoader();

  final AssetBundle? _bundle;
  final Map<String, String> _assets;
  final _cache = <String, LevelConfig>{};
  final _pending = <String, Future<LevelConfig>>{};

  /// Whether [levelId] has a maze file and can be played.
  bool hasLevel(String levelId) => _assets.containsKey(levelId);

  /// The IDs of every level with a maze file.
  Iterable<String> get playableLevelIds => _assets.keys;

  /// The asset path of [levelId]'s maze, if it has one.
  String? assetFor(String levelId) => _assets[levelId];

  /// The loaded level, or null if [load] has not finished for it yet.
  LevelConfig? cached(String levelId) => _cache[levelId];

  /// The loaded level. Throws if [levelId] has no maze or is not loaded yet.
  LevelConfig levelFor(String levelId) {
    final level = _cache[levelId];
    if (level != null) return level;
    if (!hasLevel(levelId)) {
      throw ArgumentError.value(levelId, 'levelId', 'Level is unavailable');
    }
    throw StateError('Level $levelId is not loaded. Await load() first.');
  }

  /// Loads [levelId] once; later calls return the cached level. A failed load
  /// is not cached, so it can be tried again.
  Future<LevelConfig> load(String levelId) {
    final cached = _cache[levelId];
    if (cached != null) return SynchronousFuture(cached);
    final path = _assets[levelId];
    if (path == null) {
      return Future.error(
        ArgumentError.value(levelId, 'levelId', 'Level is unavailable'),
      );
    }
    // The block body matters: returning the removed future from whenComplete
    // would make this future wait for itself.
    return _pending[levelId] ??= _read(levelId, path).whenComplete(() {
      _pending.remove(levelId);
    });
  }

  /// Stores an already-parsed [level] as if [load] had read it, for example
  /// a level read from disk in a test.
  @visibleForTesting
  void put(String levelId, LevelConfig level) {
    if (!hasLevel(levelId)) {
      throw ArgumentError.value(levelId, 'levelId', 'Level is unavailable');
    }
    level.validateMaze();
    _cache[levelId] = level;
  }

  /// Loads every playable level.
  Future<List<LevelConfig>> loadAll() =>
      Future.wait([for (final id in _assets.keys) load(id)]);

  Future<LevelConfig> _read(String levelId, String path) async {
    final source = await (_bundle ?? rootBundle).loadString(path);
    return _cache[levelId] = parse(source, levelId: levelId);
  }

  /// Turns one maze file into a checked [LevelConfig].
  ///
  /// When [levelId] is given, the file's `levelNumber` must match its place in
  /// [levelIds] so a file cannot be registered under the wrong level.
  static LevelConfig parse(String source, {String? levelId}) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Level ${levelId ?? ''} is not JSON: $error');
    }
    if (json is! Map<String, dynamic>) {
      throw const FormatException('A level file must hold a JSON object');
    }
    final level = LevelConfig.fromJson(json);
    if (levelId != null && levelIds.indexOf(levelId) + 1 != level.levelNumber) {
      throw FormatException(
        'Level number ${level.levelNumber} does not match $levelId',
      );
    }
    level.validateMaze();
    return level;
  }
}
