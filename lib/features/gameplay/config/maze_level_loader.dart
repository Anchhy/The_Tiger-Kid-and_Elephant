import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../khmer_puzzle/data/khmer_vocabulary_loader.dart';
import '../../khmer_puzzle/integration/puzzle_integration_adapter.dart';
import '../../khmer_puzzle/repositories/khmer_puzzle_repository.dart';
import '../../khmer_puzzle/services/puzzle_difficulty_service.dart';
import '../../level_updates/models/level_package.dart';
import '../../level_updates/storage/local_level_cache.dart';
import 'level_config.dart';
import 'playable_maze.dart';

/// Shipped mazes for all five campaign levels.
const mazeLevelAssets = {
  firstLevelId: 'assets/data/mazes/level_01.json',
  secondLevelId: 'assets/data/mazes/level_02.json',
  thirdLevelId: 'assets/data/mazes/level_03.json',
  fourthLevelId: 'assets/data/mazes/level_04.json',
  fifthLevelId: 'assets/data/mazes/level_05.json',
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
  MazeLevelLoader({
    AssetBundle? bundle,
    Map<String, String>? assets,
    PuzzleDifficultyService puzzles = const PuzzleDifficultyService(),
    LocalLevelCache? cache,
  }) : _bundle = bundle,
       _puzzles = puzzles,
       _localCache = cache,
       _assets = assets ?? mazeLevelAssets;

  /// Shared loader used by the app.
  static final MazeLevelLoader instance = MazeLevelLoader();

  final AssetBundle? _bundle;
  final Map<String, String> _assets;
  LocalLevelCache? _localCache;
  final _prepared = <String, PlayableMaze>{};
  final _cache = <String, LevelConfig>{};
  final _activePackages = <String, LevelPackage>{};
  final _pending = <String, Future<LevelConfig>>{};

  final PuzzleDifficultyService _puzzles;
  late final KhmerPuzzleRepository vocabularyRepository = KhmerPuzzleRepository(
    loader: KhmerVocabularyLoader(assetBundle: _bundle),
  );
  late final adapter = PuzzleIntegrationAdapter(
    repository: vocabularyRepository,
    difficultyService: _puzzles,
  );

  /// Attaches or replaces the offline [LocalLevelCache] tier and invalidates stale entries.
  void attachLocalCache(LocalLevelCache? cache) {
    _localCache = cache;
    invalidate();
  }

  /// Invalidates cached mazes so newly installed OTA versions take effect immediately.
  void invalidate([String? levelId]) {
    if (levelId == null) {
      _prepared.clear();
      _cache.clear();
      _activePackages.clear();
      vocabularyRepository.clearCustomVocabulary();
    } else {
      _prepared.remove(levelId);
      _cache.remove(levelId);
      _activePackages.remove(levelId);
    }
  }

  /// Returns the active OTA [LevelPackage] loaded for [levelId], or `null` if bundled.
  LevelPackage? activePackageFor(String levelId) => _activePackages[levelId];

  /// Verify the same requests and offline vocabulary the Khmer screen will
  /// use. Do not retain generated rounds or share a game between attempts.
  Future<PlayableMaze> loadPlayable(String id) async {
    final cached = _prepared[id];
    if (cached != null) return cached;

    // 1. Prefer a verified OTA LevelPackage from LocalLevelCache when available.
    if (_localCache != null) {
      final pkg = await _localCache!.readActivePackage(id);
      if (pkg != null) {
        try {
          vocabularyRepository.upsertCustomVocabulary(pkg.customVocabulary);
          final maze = PlayableMaze(
            id,
            pkg.maze,
            puzzles: _puzzles,
            gateAssignments: pkg.gateAssignments,
            package: pkg,
          );
          await _verifyPlayableGates(id, maze);
          _cache[id] = pkg.maze;
          _activePackages[id] = pkg;
          return _prepared[id] = maze;
        } catch (error) {
          debugPrint(
            'Cached OTA package for $id failed puzzle check; falling back to bundled asset: $error',
          );
          _activePackages.remove(id);
          if (!hasBundledLevel(id)) rethrow;
        }
      }
    }

    // 2. Fall back to bundled APK level asset.
    final maze = PlayableMaze(id, await load(id), puzzles: _puzzles);
    await _verifyPlayableGates(id, maze);
    return _prepared[id] = maze;
  }

  Future<void> _verifyPlayableGates(String id, PlayableMaze maze) async {
    for (final entry in maze.requests.entries) {
      final result = await adapter.loadPuzzle(
        entry.value,
        useKhmerDefinitions: true,
      );
      final target = entry.value.configuration.targetVocabularyId;
      if (!result.isSuccess ||
          (target != null && result.puzzle?.targetVocabulary.id != target)) {
        throw FormatException(
          'Invalid puzzle for $id/${entry.key}: ${result.error?.code}',
        );
      }
    }
  }

  /// Whether [levelId] is bundled directly inside the APK assets.
  bool hasBundledLevel(String levelId) =>
      levelIds.contains(levelId) && _assets.containsKey(levelId);

  /// Whether [levelId] has a bundled file or an already-loaded OTA package.
  bool hasLevel(String levelId) =>
      hasBundledLevel(levelId) || _activePackages.containsKey(levelId);

  /// Async check including unmounted OTA packages stored in [LocalLevelCache].
  Future<bool> hasAvailableLevel(String levelId) async {
    if (hasLevel(levelId)) return true;
    if (_localCache == null) return false;
    return (await _localCache!.getInstalledVersion(levelId)) != null;
  }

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
    final path = hasLevel(levelId) ? _assets[levelId] : null;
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
    _prepared.remove(levelId);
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
    if (levelId != null) {
      final idMatch = RegExp(r'^level_([0-9]{2,3})$').firstMatch(levelId);
      final expectedNumber = idMatch != null
          ? int.parse(idMatch.group(1)!)
          : (levelIds.contains(levelId) ? levelIds.indexOf(levelId) + 1 : -1);
      if (expectedNumber < 1 || expectedNumber != level.levelNumber) {
        throw FormatException(
          'Level number ${level.levelNumber} does not match $levelId',
        );
      }
    }
    level.validateMaze();
    return level;
  }
}
