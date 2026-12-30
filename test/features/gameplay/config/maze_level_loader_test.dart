import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/maze_level_loader.dart';

class _DiskBundle extends CachingAssetBundle {
  final requested = <String>[];

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    requested.add(key);
    return File(key).readAsStringSync();
  }
}

class _TextBundle extends CachingAssetBundle {
  _TextBundle(this.text);

  final String text;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(text));

  @override
  Future<String> loadString(String key, {bool cache = true}) async => text;
}

Map<String, dynamic> _riverCrossingJson() =>
    jsonDecode(File(mazeLevelAssets[secondLevelId]!).readAsStringSync())
        as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every registered maze loads, validates and keeps its level number',
    () async {
      final loader = MazeLevelLoader(bundle: _DiskBundle());
      final levels = await loader.loadAll();
      expect(levels.map((level) => level.levelNumber), [1, 2, 3, 4, 5]);
      expect(loader.levelFor(firstLevelId).levelNameEn, 'Village Trail');
      expect(loader.levelFor(secondLevelId).levelNameEn, 'River Crossing');
      expect(loader.levelFor(thirdLevelId).levelNameEn, 'Jungle Trail');
      expect(loader.levelFor(fourthLevelId).levelNameEn, 'Ancient Temple');
      expect(loader.levelFor(fifthLevelId).levelNameEn, 'Elephant Sanctuary');
    },
  );

  test('a level is read once and then served from the cache', () async {
    final bundle = _DiskBundle();
    final loader = MazeLevelLoader(bundle: bundle);
    expect(loader.cached(firstLevelId), isNull);
    final results = await Future.wait([
      loader.load(firstLevelId),
      loader.load(firstLevelId),
    ]);
    expect(identical(results.first, results.last), isTrue);
    expect(identical(await loader.load(firstLevelId), results.first), isTrue);
    expect(bundle.requested, [mazeLevelAssets[firstLevelId]]);
  });

  test('unknown and unloaded levels are reported clearly', () async {
    final loader = MazeLevelLoader(bundle: _DiskBundle());
    expect(loader.hasLevel('level_99'), isFalse);
    expect(() => loader.levelFor('level_99'), throwsArgumentError);
    expect(() => loader.levelFor(firstLevelId), throwsStateError);
    await expectLater(loader.load('level_99'), throwsArgumentError);
  });

  test('JSON round trip keeps every field, including the chase pace', () {
    final json = _riverCrossingJson();
    final level = LevelConfig.fromJson(json);
    expect(level.tigers.single.chaseSecondsPerTile, 0.8);
    expect(jsonDecode(jsonEncode(level.toJson())), json);
  });

  test('broken files are rejected before a scene is built', () async {
    Future<void> rejects(String text) => expectLater(
      MazeLevelLoader(bundle: _TextBundle(text)).load(secondLevelId),
      throwsFormatException,
    );

    await rejects('{not json');
    await rejects('[]');
    await rejects(jsonEncode(_riverCrossingJson()..remove('kidSpawn')));
    // Registered under the wrong level.
    await rejects(jsonEncode(_riverCrossingJson()..['levelNumber'] = 1));
    // The Kid's spawn moved onto a wall.
    await rejects(
      jsonEncode(_riverCrossingJson()..['kidSpawn'] = {'row': 0, 'col': 0}),
    );
  });

  test('a failed load can be retried', () async {
    final loader = MazeLevelLoader(bundle: _TextBundle('{'));
    await expectLater(loader.load(firstLevelId), throwsFormatException);
    expect(loader.cached(firstLevelId), isNull);
  });

  group('patrol validation', () {
    LevelConfig withTiger(Map<String, dynamic> changes) {
      final json = _riverCrossingJson();
      final tiger = (json['tigers'] as List).single as Map<String, dynamic>;
      tiger.addAll(changes);
      return LevelConfig.fromJson(json);
    }

    test('accepts both shipped patrols', () {
      for (final path in mazeLevelAssets.values) {
        MazeLevelLoader.parse(File(path).readAsStringSync()).validateMaze();
      }
    });

    test('rejects a diagonal leg', () {
      final level = withTiger({
        'patrolWaypoints': [
          {'row': 3, 'col': 7},
          {'row': 5, 'col': 1},
        ],
      });
      expect(level.validateMaze, throwsFormatException);
    });

    test('rejects a leg through a wall', () {
      final level = withTiger({
        'patrolWaypoints': [
          {'row': 3, 'col': 1},
          {'row': 5, 'col': 1},
          {'row': 5, 'col': 7},
          {'row': 3, 'col': 7},
          {'row': 3, 'col': 3},
          {'row': 5, 'col': 3},
        ],
      });
      expect(level.validateMaze, throwsFormatException);
    });

    test('rejects a leg through a safe alcove', () {
      final level = withTiger({
        'patrolWaypoints': [
          {'row': 3, 'col': 7},
          {'row': 5, 'col': 7},
          {'row': 6, 'col': 7},
          {'row': 5, 'col': 7},
        ],
      });
      expect(level.validateMaze, throwsFormatException);
    });

    test('rejects a non-positive chase pace', () {
      expect(
        withTiger({'chaseSecondsPerTile': 0}).validateMaze,
        throwsFormatException,
      );
    });
  });
}
