import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/maze_level_loader.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/integration/puzzle_assignment.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/models/puzzle_enums.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/models/vocabulary_item.dart';
import 'package:tiger_kid_elephant/features/level_updates/models/level_package.dart';
import 'package:tiger_kid_elephant/features/level_updates/services/level_package_validator.dart';
import 'package:tiger_kid_elephant/features/level_updates/storage/local_level_cache.dart';

class _DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(await loadString(key)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bundle = _DiskAssetBundle();
  late LevelPackageValidator validator;
  late String exampleLevel3Json;

  setUpAll(() {
    validator = LevelPackageValidator(assetBundle: bundle);
    exampleLevel3Json = File(
      'docs/examples/level_03_package.json',
    ).readAsStringSync();
  });

  group('Phase 2 — LevelPackage schema & LevelPackageValidator', () {
    test(
      'Level 3 package example parses, hashes deterministically, and passes full validation',
      () async {
        final pkg = LevelPackage.fromJsonString(exampleLevel3Json);
        expect(pkg.levelId, thirdLevelId);
        expect(pkg.version, 2);
        expect(pkg.status, LevelPublicationStatus.published);
        expect(pkg.maze.levelNumber, 3);
        expect(pkg.gateAssignments, hasLength(3));

        final digest1 = pkg.computeSha256();
        final roundTrip = LevelPackage.fromJsonString(pkg.toPrettyJson());
        expect(roundTrip.computeSha256(), digest1);
        expect(digest1, hasLength(64));

        final report = await validator.validateJsonString(
          exampleLevel3Json,
          expectedLevelId: thirdLevelId,
          expectedSha256: digest1,
          requirePublishable: true,
        );
        expect(report.isValid, isTrue, reason: report.issues.join('\n'));
      },
    );

    test(
      'rejects tampered SHA-256, draft publish attempts, path traversal, and broken mazes',
      () async {
        final pkg = LevelPackage.fromJsonString(exampleLevel3Json);

        // 1. Tampered SHA-256
        final badHashReport = await validator.validateJsonString(
          exampleLevel3Json,
          expectedSha256: '0' * 64,
        );
        expect(badHashReport.isValid, isFalse);
        expect(badHashReport.errors.first.code, 'CHECKSUM_MISMATCH');

        // 2. Draft blocked from publish
        final draft = pkg.copyWith(status: LevelPublicationStatus.draft);
        final draftReport = await validator.validatePackage(
          draft,
          requirePublishable: true,
        );
        expect(draftReport.isValid, isFalse);
        expect(
          draftReport.errors.map((e) => e.code),
          contains('NOT_MARKED_PUBLISHED'),
        );

        // 3. Unsafe path traversal & non-HTTPS remote asset URL
        final unsafeJson =
            jsonDecode(exampleLevel3Json) as Map<String, dynamic>;
        ((unsafeJson['metadata'] as Map)['visual'] as Map)['backgroundAsset'] =
            '../../etc/passwd';
        ((unsafeJson['metadata'] as Map)['requiredRemoteAssets'] as List).add({
          'relativePath': 'custom/bg.png',
          'downloadUrl': 'http://insecure.example.com/bg.png',
          'sha256': 'abc',
          'byteLength': 120,
        });
        final unsafeReport = await validator.validateJsonString(
          jsonEncode(unsafeJson),
        );
        expect(unsafeReport.isValid, isFalse);
        expect(
          unsafeReport.errors.map((e) => e.code),
          containsAll([
            'UNSAFE_ASSET_PATH',
            'UNSAFE_REMOTE_URL',
            'INVALID_ASSET_HASH',
          ]),
        );

        // 4. Open outer boundary wall rejected by maze geometry validator
        final openEdge = jsonDecode(exampleLevel3Json) as Map<String, dynamic>;
        (((openEdge['maze'] as Map)['rawAsciiGrid'] as List)[0] as List)[2] =
            '.';
        final openEdgeReport = await validator.validateJsonString(
          jsonEncode(openEdge),
        );
        expect(openEdgeReport.isValid, isFalse);
        expect(
          openEdgeReport.errors.map((e) => e.code),
          contains('INVALID_MAZE_GEOMETRY'),
        );

        // 5. Missing Khmer target vocabulary rejected by puzzle dry-run
        final badVocab = pkg.copyWith(
          gateAssignments: [
            const PuzzleAssignment(
              levelId: thirdLevelId,
              gateId: 'G1',
              order: 1,
              puzzleType: PuzzleType.shortWordBuilding,
              difficulty: PuzzleDifficulty.medium,
              category: 'nature',
              targetVocabularyId: 'non_existent_word_xyz',
            ),
            pkg.gateAssignments[1],
            pkg.gateAssignments[2],
          ],
        );
        final badVocabReport = await validator.validatePackage(badVocab);
        expect(badVocabReport.isValid, isFalse);
        expect(
          badVocabReport.errors.map((e) => e.code),
          contains('UNSOLVABLE_PUZZLE_GATE'),
        );
      },
    );
  });

  group('Phase 3 — Atomic LocalLevelCache, Rollback & Layered MazeLevelLoader', () {
    late Directory tempDir;
    late LocalLevelCache cache;
    late MazeLevelLoader loader;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('tke_level_cache_test_');
      cache = LocalLevelCache(store: FileSystemLevelCacheStore(tempDir));
      loader = MazeLevelLoader(bundle: bundle, cache: cache);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'installs OTA update with custom Khmer vocabulary, rolls back on corruption, and clears cleanly',
      () async {
        // 1. Without cache entry, loader serves bundled APK Level 3 ("Jungle Trail").
        final bundled = await loader.loadPlayable(thirdLevelId);
        expect(bundled.package, isNull);
        expect(bundled.level.levelNameEn, 'Jungle Trail');

        // 2. Install v1 of Level 3 ("Jungle Temple v1").
        final v1Pkg = LevelPackage.fromJsonString(
          exampleLevel3Json,
        ).copyWith(version: 1);
        await cache.stageValidateAndInstall(
          levelId: thirdLevelId,
          rawJson: v1Pkg.toPrettyJson(),
          expectedSha256: v1Pkg.computeSha256(),
          validator: validator,
        );

        // 3. Install v2 with a brand-new admin-authored Khmer vocabulary item!
        const customLotus = VocabularyItem(
          id: 'sacred_lotus_ota',
          khmerWord: 'ផ្កាឈូក',
          syllables: ['ផ្កា', 'ឈូក'],
          englishMeaning: 'Sacred Lotus',
          difficulty: PuzzleDifficulty.medium,
          category: 'nature',
          definitionKm: 'ផ្កាដុះក្នុងទឹកដែលជានិមិត្តរូបនៃភាពបរិសុទ្ធ។',
          formationTiles: ['ផ្កា', 'ឈូក'],
          distractorTiles: ['ព្រៃ', 'ភ្នំ'],
          verification: VocabularyVerification(
            spelling: VerificationStatus.verified,
            meaning: VerificationStatus.verified,
            syllables: VerificationStatus.verified,
          ),
        );
        final v2Pkg = v1Pkg.copyWith(
          version: 2,
          customVocabulary: const [customLotus],
          gateAssignments: [
            const PuzzleAssignment(
              levelId: thirdLevelId,
              gateId: 'G1',
              order: 1,
              puzzleType: PuzzleType.shortWordBuilding,
              difficulty: PuzzleDifficulty.medium,
              category: 'nature',
              targetVocabularyId: 'sacred_lotus_ota',
            ),
            v1Pkg.gateAssignments[1],
            v1Pkg.gateAssignments[2],
          ],
        );

        final recordV2 = await cache.stageValidateAndInstall(
          levelId: thirdLevelId,
          rawJson: v2Pkg.toPrettyJson(),
          expectedSha256: v2Pkg.computeSha256(),
          validator: validator,
        );
        expect(recordV2.activeVersion, 2);
        expect(recordV2.previousVersion, 1);

        loader.invalidate(thirdLevelId);
        final otaV2 = await loader.loadPlayable(thirdLevelId);
        expect(otaV2.package?.version, 2);
        expect(otaV2.level.levelNameEn, 'Jungle Temple');
        expect(
          otaV2.requests['G1']?.configuration.targetVocabularyId,
          'sacred_lotus_ota',
        );

        // 4. Failed v3 update (invalid JSON) never overwrites or deletes v2!
        await expectLater(
          cache.stageValidateAndInstall(
            levelId: thirdLevelId,
            rawJson: '{"broken": true',
            validator: validator,
          ),
          throwsFormatException,
        );
        expect(await cache.getInstalledVersion(thirdLevelId), 2);

        // 5. Simulate disk corruption in v2 -> cache automatically rolls back to v1!
        final v2File = File(
          p.join(tempDir.path, 'installed', thirdLevelId, 'v2', 'package.json'),
        );
        await v2File.writeAsString('corrupted-on-disk');
        loader.invalidate(thirdLevelId);
        final rolledBack = await loader.loadPlayable(thirdLevelId);
        expect(rolledBack.package?.version, 1);
        expect(await cache.getInstalledVersion(thirdLevelId), 1);

        // 6. Clearing cache restores bundled APK Level 3 ("Jungle Trail").
        await cache.clearLevelCache(thirdLevelId);
        loader.invalidate(thirdLevelId);
        final restoredBundled = await loader.loadPlayable(thirdLevelId);
        expect(restoredBundled.package, isNull);
        expect(restoredBundled.level.levelNameEn, 'Jungle Trail');
      },
    );

    test(
      'delivers a brand-new Level 4 via OTA without any bundled APK level_04.json',
      () async {
        // Simulate an older installation that shipped only the first three mazes.
        loader = MazeLevelLoader(
          bundle: bundle,
          cache: cache,
          assets: {for (final id in levelIds.take(3)) id: mazeLevelAssets[id]!},
        );
        expect(loader.hasBundledLevel(fourthLevelId), isFalse);
        expect(await loader.hasAvailableLevel(fourthLevelId), isFalse);

        final basePkg = LevelPackage.fromJsonString(exampleLevel3Json);
        final level4Json = basePkg.maze.toJson()
          ..['levelNumber'] = 4
          ..['levelNameEn'] = 'Stone Bridge'
          ..['levelNameKm'] = 'ស្ពានថ្ម';
        final level4Pkg = LevelPackage(
          levelId: fourthLevelId,
          version: 1,
          status: LevelPublicationStatus.published,
          metadata: basePkg.metadata,
          maze: LevelConfig.fromJson(level4Json),
          gateAssignments: [
            for (final a in basePkg.gateAssignments)
              PuzzleAssignment(
                levelId: fourthLevelId,
                gateId: a.gateId,
                order: a.order,
                puzzleType: a.puzzleType,
                difficulty: a.difficulty,
                category: a.category,
                targetVocabularyId: a.targetVocabularyId,
              ),
          ],
        );

        await cache.stageValidateAndInstall(
          levelId: fourthLevelId,
          rawJson: level4Pkg.toPrettyJson(),
          expectedSha256: level4Pkg.computeSha256(),
          validator: validator,
        );

        expect(await loader.hasAvailableLevel(fourthLevelId), isTrue);
        final playable4 = await loader.loadPlayable(fourthLevelId);
        expect(playable4.id, fourthLevelId);
        expect(playable4.level.levelNumber, 4);
        expect(playable4.level.levelNameEn, 'Stone Bridge');
        expect(playable4.package?.version, 1);
      },
    );
  });
}
