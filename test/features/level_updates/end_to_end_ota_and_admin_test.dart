import 'dart:convert';
import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/admin/screens/admin_dashboard_screen.dart';
import 'package:tiger_kid_elephant/features/admin/services/supabase_admin_client.dart';
import 'package:tiger_kid_elephant/features/admin/state/admin_editor_state.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/playable_maze.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/models/puzzle_enums.dart';
import 'package:tiger_kid_elephant/features/level_updates/config/supabase_config.dart';
import 'package:tiger_kid_elephant/features/level_updates/models/level_package.dart';
import 'package:tiger_kid_elephant/features/level_updates/services/level_package_validator.dart';
import 'package:tiger_kid_elephant/features/level_updates/services/level_update_service.dart';
import 'package:tiger_kid_elephant/features/level_updates/services/remote_level_client.dart';
import 'package:tiger_kid_elephant/features/level_updates/storage/local_level_cache.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/screens/level_selection_screen.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';
import 'package:tiger_kid_elephant/ui/game_theme.dart';

import '../gameplay/maze_test_assets.dart';

class _DiskBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(await loadString(key)));
}

/// Shared in-memory cloud backend simulating Supabase Auth, RLS, Storage & RPCs
/// so Admin publish -> Mobile OTA download -> Flame gameplay can be verified end-to-end.
class _FakeCloudBackend implements AdminBackendGateway, RemoteLevelClient {
  AdminAuthSession? _session;
  bool offline = false;
  bool corruptDownloads = false;

  final Map<String, List<AdminLevelVersionSnapshot>> versionsByLevel = {};
  final Map<String, LevelPublicationStatus> statusByLevel = {};

  void seedBaseline(LevelPackage pkg) {
    final published = pkg.copyWith(
      version: 1,
      status: LevelPublicationStatus.published,
      publishedAt: DateTime.utc(2026, 12, 28),
    );
    statusByLevel[pkg.levelId] = LevelPublicationStatus.published;
    versionsByLevel[pkg.levelId] = [
      AdminLevelVersionSnapshot(
        levelId: pkg.levelId,
        version: 1,
        state: LevelPublicationStatus.published,
        sha256Checksum: published.computeSha256(),
        releaseNotes: 'Baseline v1',
        package: published,
        publishedAt: DateTime.utc(2026, 12, 28),
      ),
    ];
  }

  @override
  AdminAuthSession? get currentSession => _session;

  @override
  Future<AdminAuthSession> signIn({
    required String email,
    required String password,
  }) async {
    if (email.trim() != 'admin@tke.edu.kh' || password != 'secret123') {
      throw const AdminApiException('Invalid credentials', statusCode: 401);
    }
    return _session = const AdminAuthSession(
      accessToken: 'jwt-admin-token',
      refreshToken: 'refresh-token',
      userId: 'admin-uuid-1',
      email: 'admin@tke.edu.kh',
      role: 'admin',
    );
  }

  @override
  Future<void> signOut() async => _session = null;

  @override
  Future<List<AdminLevelSummary>> fetchAllLevels() async {
    if (offline) throw const SocketException('Network unreachable');
    final summaries = <AdminLevelSummary>[];
    for (final entry in versionsByLevel.entries) {
      final list = entry.value;
      if (list.isEmpty) continue;
      final latest = list.first;
      final pub = list
          .where((v) => v.state == LevelPublicationStatus.published)
          .firstOrNull;
      summaries.add(
        AdminLevelSummary(
          levelId: entry.key,
          sortOrder: latest.package.maze.levelNumber,
          titleEn: latest.package.maze.levelNameEn,
          titleKm: latest.package.maze.levelNameKm,
          status: statusByLevel[entry.key] ?? LevelPublicationStatus.draft,
          latestVersion: latest.version,
          publishedVersion: pub?.version,
        ),
      );
    }
    summaries.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return summaries;
  }

  @override
  Future<List<AdminLevelVersionSnapshot>> fetchVersionHistory(
    String levelId,
  ) async {
    if (offline) throw const SocketException('Network unreachable');
    return List.unmodifiable(versionsByLevel[levelId] ?? const []);
  }

  @override
  Future<LevelPackage> saveDraft(
    LevelPackage package, {
    String releaseNotes = '',
  }) async {
    if (_session == null) {
      throw const AdminApiException('Unauthorized', statusCode: 401);
    }
    final existing = versionsByLevel[package.levelId] ?? [];
    final nextVersion = existing.isEmpty
        ? 1
        : (existing.first.state == LevelPublicationStatus.draft
              ? existing.first.version
              : existing.first.version + 1);
    final draft = package.copyWith(
      version: nextVersion,
      status: LevelPublicationStatus.draft,
      releaseNotes: releaseNotes,
    );
    final snap = AdminLevelVersionSnapshot(
      levelId: draft.levelId,
      version: draft.version,
      state: LevelPublicationStatus.draft,
      sha256Checksum: draft.computeSha256(),
      releaseNotes: releaseNotes,
      package: draft,
      createdAt: DateTime.now().toUtc(),
    );
    versionsByLevel[draft.levelId] = [
      snap,
      ...existing.where((v) => v.version != nextVersion),
    ];
    statusByLevel.putIfAbsent(
      draft.levelId,
      () => LevelPublicationStatus.draft,
    );
    return draft;
  }

  @override
  Future<LevelPackage> publishLevel(
    LevelPackage package, {
    required LevelPackageValidator validator,
    String releaseNotes = '',
  }) async {
    if (_session == null) {
      throw const AdminApiException('Unauthorized', statusCode: 401);
    }
    final existing = versionsByLevel[package.levelId] ?? [];
    final nextVersion = existing.isEmpty ? 1 : existing.first.version + 1;
    final candidate = package.copyWith(
      version: nextVersion,
      status: LevelPublicationStatus.published,
      publishedAt: DateTime.now().toUtc(),
      releaseNotes: releaseNotes,
    );
    final report = await validator.validatePackage(
      candidate,
      requirePublishable: true,
    );
    if (!report.isValid) {
      throw AdminApiException(
        'Validation failed: ${report.errors.join("; ")}',
        statusCode: 422,
      );
    }
    final archivedPrior = [
      for (final old in existing)
        old.state == LevelPublicationStatus.published
            ? AdminLevelVersionSnapshot(
                levelId: old.levelId,
                version: old.version,
                state: LevelPublicationStatus.archived,
                sha256Checksum: old.sha256Checksum,
                releaseNotes: old.releaseNotes,
                package: old.package,
                createdAt: old.createdAt,
                publishedAt: old.publishedAt,
              )
            : old,
    ];
    final snap = AdminLevelVersionSnapshot(
      levelId: candidate.levelId,
      version: candidate.version,
      state: LevelPublicationStatus.published,
      sha256Checksum: candidate.computeSha256(),
      releaseNotes: releaseNotes,
      package: candidate,
      publishedAt: candidate.publishedAt,
    );
    versionsByLevel[candidate.levelId] = [snap, ...archivedPrior];
    statusByLevel[candidate.levelId] = LevelPublicationStatus.published;
    return candidate;
  }

  @override
  Future<void> setPublicationStatus(
    String levelId,
    LevelPublicationStatus status, {
    String notes = '',
  }) async {
    if (_session == null) {
      throw const AdminApiException('Unauthorized', statusCode: 401);
    }
    statusByLevel[levelId] = status;
  }

  @override
  Future<List<RemoteLevelManifestEntry>> fetchPublishedManifest() async {
    if (offline) throw const SocketException('Offline');
    final entries = <RemoteLevelManifestEntry>[];
    for (final entry in versionsByLevel.entries) {
      if (statusByLevel[entry.key] != LevelPublicationStatus.published) {
        continue;
      }
      final pub = entry.value
          .where((v) => v.state == LevelPublicationStatus.published)
          .firstOrNull;
      if (pub == null) continue;
      entries.add(
        RemoteLevelManifestEntry(
          levelId: pub.levelId,
          sortOrder: pub.package.maze.levelNumber,
          titleEn: pub.package.maze.levelNameEn,
          titleKm: pub.package.maze.levelNameKm,
          version: pub.version,
          sha256Checksum: pub.sha256Checksum,
          releaseNotes: pub.releaseNotes,
          publishedAt: pub.publishedAt,
          difficulty: pub.package.metadata.difficulty.name,
          gateCount: pub.package.gateAssignments.length,
        ),
      );
    }
    entries.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return entries;
  }

  @override
  Future<String> downloadLevelPackageJson(
    RemoteLevelManifestEntry entry, {
    DownloadBytesProgress? onProgress,
  }) async {
    if (offline) throw const SocketException('Connection dropped mid-download');
    if (corruptDownloads) return '{"corrupted_json": ';
    final snap = versionsByLevel[entry.levelId]!.firstWhere(
      (v) => v.version == entry.version,
    );
    final text = snap.package.toPrettyJson();
    final bytes = utf8.encode(text);
    onProgress?.call(bytes.length ~/ 2, bytes.length);
    onProgress?.call(bytes.length, bytes.length);
    return text;
  }

  @override
  Future<Uint8List> downloadAssetBytes(
    String httpsUrl, {
    required int maxBytes,
    DownloadBytesProgress? onProgress,
  }) async {
    if (offline) throw const SocketException('Offline');
    return Uint8List.fromList(const [1, 2, 3, 4]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final diskBundle = _DiskBundle();
  late LevelPackageValidator validator;

  setUpAll(() {
    preloadTestLevels();
    validator = LevelPackageValidator(assetBundle: diskBundle);
  });

  group('Admin Authentication, Permissions & Supabase HTTP Client', () {
    test(
      'enforces admin_profiles check and blocks non-admin or unauthenticated publish',
      () async {
        var allowAdminProfile = false;
        final mockHttp = MockClient((request) async {
          if (request.url.path.endsWith('/auth/v1/token')) {
            return http.Response(
              jsonEncode({
                'access_token': 'jwt-123',
                'refresh_token': 'ref-123',
                'user': {'id': 'user-1', 'email': 'user@tke.edu.kh'},
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/rest/v1/admin_profiles')) {
            return http.Response(
              jsonEncode(
                allowAdminProfile
                    ? [
                        {'role': 'admin', 'email': 'user@tke.edu.kh'},
                      ]
                    : const <Object>[],
              ),
              200,
            );
          }
          return http.Response('[]', 200);
        });

        final adminClient = SupabaseAdminClient(
          config: const SupabaseConfig(
            url: 'https://example.supabase.co',
            publishableKey: 'sb_publishable_test',
          ),
          httpClient: mockHttp,
        );

        final sample = AdminEditorController.createBlankLevel(levelNumber: 3);

        // 1. Unauthenticated publish/draft blocked immediately (401)
        await expectLater(
          adminClient.saveDraft(sample),
          throwsA(
            isA<AdminApiException>().having((e) => e.statusCode, 'code', 401),
          ),
        );
        await expectLater(
          adminClient.publishLevel(sample, validator: validator),
          throwsA(
            isA<AdminApiException>().having((e) => e.statusCode, 'code', 401),
          ),
        );

        // 2. Authenticated player NOT in `admin_profiles` rejected with 403
        await expectLater(
          adminClient.signIn(email: 'user@tke.edu.kh', password: 'pw'),
          throwsA(
            isA<AdminApiException>().having((e) => e.statusCode, 'code', 403),
          ),
        );
        expect(adminClient.currentSession, isNull);

        // 3. Verified admin in `admin_profiles` succeeds
        allowAdminProfile = true;
        final session = await adminClient.signIn(
          email: 'user@tke.edu.kh',
          password: 'pw',
        );
        expect(session.role, 'admin');
        expect(adminClient.currentSession, isNotNull);
      },
    );
  });

  group('Visual Maze Editor, Undo/Redo, Drafts & Safe Publishing', () {
    test(
      'creates, edits maze tiles, undoes/redoes, saves draft, blocks invalid publish, and publishes valid v2',
      () async {
        final cloud = _FakeCloudBackend();
        final starter = LevelPackage.fromJsonString(
          File('docs/examples/level_03_package.json').readAsStringSync(),
        );
        cloud.seedBaseline(starter);
        await cloud.signIn(email: 'admin@tke.edu.kh', password: 'secret123');

        final editor = AdminEditorController(initialPackage: starter);
        expect(editor.canUndo, isFalse);

        // Paint wall at (1, 6), then undo & redo
        editor
          ..selectTool(MazeBrushTool.wall)
          ..paintCell(1, 6);
        expect(editor.package.maze.rawAsciiGrid[1][6], '#');
        expect(editor.canUndo, isTrue);

        editor.undo();
        expect(editor.package.maze.rawAsciiGrid[1][6], '.');
        expect(editor.canRedo, isTrue);

        editor.redo();
        expect(editor.package.maze.rawAsciiGrid[1][6], '#');

        // Update level properties (3 lives, new Khmer title, custom scoring)
        editor.updateLevelSettings(
          titleEn: 'Emerald Sanctuary',
          titleKm: 'ដែនជម្រកមរកត',
          initialLives: 3,
          basePointsPerGate: 200,
        );
        expect(editor.package.metadata.initialLives, 3);
        expect(editor.package.maze.levelNameKm, 'ដែនជម្រកមរកត');

        // Save Draft -> allocates v2 draft without exposing to mobile manifest
        final savedDraft = await cloud.saveDraft(
          editor.package,
          releaseNotes: 'WIP draft',
        );
        expect(savedDraft.version, 2);
        expect(savedDraft.status, LevelPublicationStatus.draft);
        expect((await cloud.fetchPublishedManifest()).single.version, 1);

        // Attempt to publish an INVALID level (wall off Kid spawn completely) -> blocked!
        editor.selectTool(MazeBrushTool.wall);
        editor.paintCell(1, 2); // Blocks Kid at (1,1) from reaching G1!
        await expectLater(
          cloud.publishLevel(editor.package, validator: validator),
          throwsA(
            isA<AdminApiException>().having((e) => e.statusCode, 'code', 422),
          ),
        );
        // Manifest still points safely to v1!
        expect((await cloud.fetchPublishedManifest()).single.version, 1);

        // Undo the blocking wall and publish valid v2 -> manifest updates to v2!
        editor.undo();
        final publishedV2 = await cloud.publishLevel(
          editor.package,
          validator: validator,
          releaseNotes: 'Added 3 lives & Emerald Sanctuary title',
        );
        expect(publishedV2.version, 3);
        expect(publishedV2.status, LevelPublicationStatus.published);
        final manifest = await cloud.fetchPublishedManifest();
        expect(manifest.single.version, 3);
        expect(manifest.single.titleKm, 'ដែនជម្រកមរកត');

        // Unpublish hides level from mobile manifest; re-publish restores it.
        await cloud.setPublicationStatus(
          thirdLevelId,
          LevelPublicationStatus.unpublished,
        );
        expect(await cloud.fetchPublishedManifest(), isEmpty);
        await cloud.setPublicationStatus(
          thirdLevelId,
          LevelPublicationStatus.published,
        );
        expect(await cloud.fetchPublishedManifest(), hasLength(1));
      },
    );
  });

  group('End-to-End Flow: Admin Publishes Level 3 -> Android OTA -> Flame Gameplay', () {
    testWidgets(
      'Admin edits & publishes Level 3 in Dashboard -> Android detects, downloads, preserves progress, and plays updated Level 3 offline',
      (tester) async {
        await loadMazeSprites(tester);
        final cloud = _FakeCloudBackend();
        final base3 = LevelPackage.fromJsonString(
          File('docs/examples/level_03_package.json').readAsStringSync(),
        );
        cloud.seedBaseline(base3);
        await cloud.signIn(email: 'admin@tke.edu.kh', password: 'secret123');

        // 1. Mount AdminDashboardScreen, edit Level 3 title & lives to 3, and publish!
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: gameTheme(),
            home: AdminDashboardScreen(
              backend: cloud,
              validator: validator,
              initialPackage: base3,
              assetBundle: diskBundle,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(ValueKey('title-km-${base3.levelId}-${base3.version}')),
          'ប្រាសាទព្រៃថ្មី',
        );
        await tester.pump();

        final publishButton = find.byKey(
          const ValueKey('admin-publish-button'),
        );
        await tester.ensureVisible(publishButton);
        await tester.pumpAndSettle();
        await tester.tap(publishButton);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Publish Live'));
        await tester.pumpAndSettle();

        final remoteManifest = await cloud.fetchPublishedManifest();
        expect(remoteManifest.single.version, 2);
        expect(remoteManifest.single.titleKm, 'ប្រាសាទព្រៃថ្មី');

        // 2. Player device already completed Levels 1 & 2 (score 330 & 480 saved locally).
        String? savedProgressJson;
        final playerProgress = LevelProgress(
          read: () async => (record: savedProgressJson, legacy: null),
          write: (value) async => savedProgressJson = value,
        );
        await playerProgress.recordVictory(firstLevelId, score: 330);
        await playerProgress.recordVictory(secondLevelId, score: 480);

        final persistentStore = InMemoryLevelCacheStore();
        final deviceCache = LocalLevelCache(store: persistentStore);
        final deviceLoader = MazeLevelLoader(
          bundle: diskBundle,
          cache: deviceCache,
        );
        final updateService = LevelUpdateService(
          remoteClient: cloud,
          localCache: deviceCache,
          validator: validator,
          loader: deviceLoader,
        );

        // 3. Test corrupted download recovery FIRST: corrupted JSON fails safely and keeps bundled Level 3!
        cloud.corruptDownloads = true;
        final detected = await updateService.checkForLevelUpdates();
        expect(detected, hasLength(1));
        expect(detected.single.levelId, thirdLevelId);
        expect(detected.single.remoteVersion, 2);
        await expectLater(
          updateService.updateLevel(thirdLevelId),
          throwsFormatException,
        );
        expect(await deviceCache.getInstalledVersion(thirdLevelId), isNull);
        expect(
          (await deviceLoader.loadPlayable(thirdLevelId)).level.levelNameKm,
          'ផ្លូវព្រៃ',
        );

        // 4. Restore valid network -> open LevelSelectionScreen -> tap "ទាញយកឥឡូវ" (Update Now)!
        cloud.corruptDownloads = false;
        await updateService.checkForLevelUpdates();

        await tester.binding.setSurfaceSize(const Size(844, 390));
        await tester.pumpWidget(
          MaterialApp(
            theme: gameTheme(),
            locale: khmerLocale,
            supportedLocales: const [khmerLocale],
            localizationsDelegates: khmerLocalizationDelegates,
            home: LevelSelectionScreen(
              progress: playerProgress,
              loader: deviceLoader,
              updateService: updateService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Update banner & "ថ្មី" badge appear on LevelSelectionScreen!
        expect(
          find.byKey(const ValueKey('ota-update-all-button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('ota-update-all-button')));
        await tester.pumpAndSettle();

        // Updated Level 3 v2 is now installed and displayed on card 3!
        expect(await deviceCache.getInstalledVersion(thirdLevelId), 2);
        expect(find.text('v2'), findsOneWidget);
        expect(find.text('ប្រាសាទព្រៃថ្មី'), findsOneWidget);

        // Player's previous progress & scores (330, 480) are 100% preserved!
        final afterUpdateProgress = await playerProgress.loadProgress();
        expect(afterUpdateProgress.bestScores[firstLevelId], 330);
        expect(afterUpdateProgress.bestScores[secondLevelId], 480);
        expect(afterUpdateProgress.isUnlocked(thirdLevelId), isTrue);

        // 5. Turn Airplane Mode ON (offline = true) and cold-reload cache + loader from persistent store!
        cloud.offline = true;
        final coldCache = LocalLevelCache(store: persistentStore);
        final coldLoader = MazeLevelLoader(
          bundle: diskBundle,
          cache: coldCache,
        );
        final coldUpdater = LevelUpdateService(
          remoteClient: cloud,
          localCache: coldCache,
          validator: validator,
          loader: coldLoader,
        );
        await coldUpdater.checkForLevelUpdates();
        expect(coldUpdater.isOffline, isTrue);

        // Tap Level 3 offline and verify the updated v2 level launches in Flame!
        await tester.pumpWidget(
          MaterialApp(
            theme: gameTheme(),
            locale: khmerLocale,
            supportedLocales: const [khmerLocale],
            localizationsDelegates: khmerLocalizationDelegates,
            home: LevelSelectionScreen(
              progress: playerProgress,
              loader: coldLoader,
              updateService: coldUpdater,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('កម្រិតទី៣'));
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();

        expect(find.byType(GameScreen), findsOneWidget);
        final flameGame =
            tester
                    .widget<GameWidget<FlameGame>>(
                      find.byType(GameWidget<FlameGame>),
                    )
                    .game!
                as VillageTrailGame;
        expect(flameGame.levelId, thirdLevelId);
        expect(flameGame.level.levelNameKm, 'ប្រាសាទព្រៃថ្មី');
      },
    );

    testWidgets(
      'configurable initialLives > 1 respawns Kid on first capture and ends only on final life',
      (tester) async {
        await loadMazeSprites(tester);
        final pkg3Lives =
            LevelPackage.fromJsonString(
              File('docs/examples/level_03_package.json').readAsStringSync(),
            ).copyWith(
              metadata: const LevelMetadata(
                difficulty: PuzzleDifficulty.medium,
                initialLives: 2,
              ),
            );
        final playable = PlayableMaze(
          thirdLevelId,
          pkg3Lives.maze,
          gateAssignments: pkg3Lives.gateAssignments,
          package: pkg3Lives,
        );
        final game = VillageTrailGame.fromMaze(playable, (_) async => null);

        await tester.pumpWidget(MaterialApp(home: GameWidget(game: game)));
        await tester.pump(const Duration(milliseconds: 100));

        expect(game.remainingLives, 2);
        // First capture consumes 1 extra life and respawns Kid instead of losing!
        game.reportOutcome(LevelOutcome.tigerCaughtKid);
        expect(game.isPlaying, isTrue);
        expect(game.remainingLives, 1);

        // Second capture consumes the final life -> Game Over!
        game.reportOutcome(LevelOutcome.tigerCaughtKid);
        expect(game.isPlaying, isFalse);
        expect(game.remainingLives, 0);
      },
    );
  });
}
