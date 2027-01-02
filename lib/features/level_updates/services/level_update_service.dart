import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../gameplay/config/maze_level_loader.dart';
import '../models/level_package.dart';
import '../storage/local_level_cache.dart';
import 'level_package_validator.dart';
import 'remote_level_client.dart';

/// Summary of an available remote update for one game level.
class LevelUpdateInfo {
  const LevelUpdateInfo({
    required this.levelId,
    required this.sortOrder,
    required this.titleEn,
    required this.titleKm,
    required this.localVersion,
    required this.remoteVersion,
    required this.sha256Checksum,
    this.storagePath,
    this.releaseNotes = '',
  });

  final String levelId;
  final int sortOrder;
  final String titleEn;
  final String titleKm;

  /// `0` when the level is brand new (neither bundled nor cached locally).
  final int localVersion;
  final int remoteVersion;
  final String sha256Checksum;
  final String? storagePath;
  final String releaseNotes;

  bool get isNewLevel => localVersion == 0;
}

enum LevelUpdateStage {
  idle,
  checking,
  downloading,
  validating,
  installing,
  completed,
  failed,
}

/// Live progress snapshot emitted by [LevelUpdateService] for UI banners/dialogs.
class LevelUpdateProgress {
  const LevelUpdateProgress({
    this.stage = LevelUpdateStage.idle,
    this.levelId,
    this.fraction,
    this.message = '',
  });

  final LevelUpdateStage stage;
  final String? levelId;
  final double? fraction;
  final String message;

  bool get isBusy =>
      stage == LevelUpdateStage.checking ||
      stage == LevelUpdateStage.downloading ||
      stage == LevelUpdateStage.validating ||
      stage == LevelUpdateStage.installing;
}

class _StagedDownload {
  const _StagedDownload({
    required this.entry,
    required this.rawJson,
    required this.assets,
    this.validatedReport,
  });

  final RemoteLevelManifestEntry entry;
  final String rawJson;
  final Map<String, Uint8List> assets;
  final LevelValidationReport? validatedReport;

  _StagedDownload withValidation(LevelValidationReport report) =>
      _StagedDownload(
        entry: entry,
        rawJson: rawJson,
        assets: assets,
        validatedReport: report,
      );
}

/// Coordinates remote manifest checks, delta downloads, SHA-256 & puzzle
/// validation, atomic local installation, and safe offline fallback.
class LevelUpdateService extends ChangeNotifier {
  LevelUpdateService({
    required this.remoteClient,
    required this.localCache,
    required this.validator,
    MazeLevelLoader? loader,
  }) : _loader = loader ?? MazeLevelLoader.instance {
    _loader.attachLocalCache(localCache);
  }

  final RemoteLevelClient remoteClient;
  final LocalLevelCache localCache;
  final LevelPackageValidator validator;
  final MazeLevelLoader _loader;

  final Map<String, RemoteLevelManifestEntry> _remoteManifest = {};
  final Map<String, LevelUpdateInfo> _availableUpdates = {};
  final Map<String, _StagedDownload> _staged = {};

  LevelUpdateProgress _progress = const LevelUpdateProgress();
  bool _isOffline = false;
  String? _lastError;

  LevelUpdateProgress get progress => _progress;
  bool get isOffline => _isOffline;
  String? get lastError => _lastError;

  List<LevelUpdateInfo> get availableUpdates =>
      List.unmodifiable(_availableUpdates.values);

  bool get hasUpdates => _availableUpdates.isNotEmpty;

  /// Ordered union of shipped level IDs, installed cached levels, and known remote levels.
  Future<List<String>> discoverCampaignLevelIds(List<String> defaultIds) async {
    final installed = await localCache.listInstalled();
    final ordered = <String>[...defaultIds];
    final extras = <String>{...installed.keys, ..._remoteManifest.keys}
      ..removeAll(ordered);
    final sortedExtras = extras.toList()..sort();
    ordered.addAll(sortedExtras);
    return List.unmodifiable(ordered);
  }

  /// Checks Supabase for published levels whose version exceeds local cache / APK baseline.
  ///
  /// Safe offline: network errors never throw to callers or block offline play.
  Future<List<LevelUpdateInfo>> checkForLevelUpdates() async {
    _setProgress(
      const LevelUpdateProgress(
        stage: LevelUpdateStage.checking,
        message: 'កំពុងពិនិត្យកម្រិតថ្មី…',
      ),
    );
    try {
      final manifest = await remoteClient.fetchPublishedManifest();
      final installed = await localCache.listInstalled();
      _remoteManifest
        ..clear()
        ..addEntries(manifest.map((e) => MapEntry(e.levelId, e)));
      _availableUpdates.clear();

      for (final entry in manifest) {
        final cachedRecord = installed[entry.levelId];
        final localVersion =
            cachedRecord?.activeVersion ??
            (_loader.hasBundledLevel(entry.levelId) ? 1 : 0);
        final needsUpdate =
            entry.version > localVersion ||
            (cachedRecord != null &&
                cachedRecord.activeVersion == entry.version &&
                cachedRecord.sha256 != entry.sha256Checksum);
        if (needsUpdate) {
          _availableUpdates[entry.levelId] = LevelUpdateInfo(
            levelId: entry.levelId,
            sortOrder: entry.sortOrder,
            titleEn: entry.titleEn,
            titleKm: entry.titleKm,
            localVersion: localVersion,
            remoteVersion: entry.version,
            sha256Checksum: entry.sha256Checksum,
            storagePath: entry.storagePath,
            releaseNotes: entry.releaseNotes,
          );
        }
      }

      _isOffline = false;
      _lastError = null;
      _setProgress(
        LevelUpdateProgress(
          stage: LevelUpdateStage.idle,
          message: _availableUpdates.isEmpty
              ? 'កម្រិតទាំងអស់ទាន់សម័យហើយ។'
              : 'មានកម្រិតថ្មីចំនួន ${_availableUpdates.length}!',
        ),
      );
      return availableUpdates;
    } catch (error) {
      _isOffline = true;
      _lastError = error.toString();
      debugPrint('Level update check skipped (offline or unreachable): $error');
      _setProgress(
        const LevelUpdateProgress(
          stage: LevelUpdateStage.idle,
          message: 'កំពុងលេងដោយគ្មានអ៊ីនធឺណិត។',
        ),
      );
      return availableUpdates;
    }
  }

  /// Returns update metadata for [levelId] if a newer remote version exists.
  Future<LevelUpdateInfo?> getAvailableUpdate(String levelId) async {
    if (_remoteManifest.isEmpty && !_isOffline) {
      await checkForLevelUpdates();
    }
    return _availableUpdates[levelId];
  }

  /// Downloads [levelId]'s JSON package and any changed/missing remote assets
  /// into memory staging without modifying the active local cache.
  Future<void> downloadLevel(String levelId) async {
    final entry = _remoteManifest[levelId];
    if (entry == null) {
      throw StateError('No remote manifest entry found for "$levelId".');
    }

    _setProgress(
      LevelUpdateProgress(
        stage: LevelUpdateStage.downloading,
        levelId: levelId,
        fraction: 0.05,
        message: 'កំពុងទាញយក ${entry.titleKm} (v${entry.version})…',
      ),
    );

    try {
      final rawJson = await remoteClient.downloadLevelPackageJson(
        entry,
        onProgress: (received, total) {
          final ratio = total != null && total > 0
              ? (received / total).clamp(0.0, 1.0)
              : 0.5;
          _setProgress(
            LevelUpdateProgress(
              stage: LevelUpdateStage.downloading,
              levelId: levelId,
              fraction: 0.1 + 0.5 * ratio,
              message: 'កំពុងទាញយក ${entry.titleKm}…',
            ),
          );
        },
      );

      final parsed = LevelPackage.fromJsonString(rawJson);
      final downloadedAssets = <String, Uint8List>{};
      final requiredAssets = parsed.metadata.requiredRemoteAssets;

      for (final (index, asset) in requiredAssets.indexed) {
        // Reuse already-cached identical asset bytes to avoid redundant downloads!
        final existing = await localCache.readInstalledAsset(
          levelId,
          asset.relativePath,
        );
        if (existing != null &&
            sha256.convert(existing).toString() == asset.sha256.toLowerCase()) {
          downloadedAssets[asset.relativePath] = existing;
          continue;
        }
        final bytes = await remoteClient.downloadAssetBytes(
          asset.downloadUrl,
          maxBytes: 2 * 1024 * 1024,
        );
        final actualHash = sha256.convert(bytes).toString();
        if (actualHash != asset.sha256.toLowerCase()) {
          throw FormatException(
            'SHA-256 mismatch on remote asset "${asset.relativePath}".',
          );
        }
        downloadedAssets[asset.relativePath] = bytes;
        _setProgress(
          LevelUpdateProgress(
            stage: LevelUpdateStage.downloading,
            levelId: levelId,
            fraction: 0.6 + 0.3 * ((index + 1) / requiredAssets.length),
            message: 'កំពុងទាញយករូបភាព ${index + 1}/${requiredAssets.length}…',
          ),
        );
      }

      _staged[levelId] = _StagedDownload(
        entry: entry,
        rawJson: rawJson,
        assets: downloadedAssets,
      );
      _lastError = null;
    } catch (error) {
      _staged.remove(levelId);
      _recordFailure(levelId, error);
      rethrow;
    }
  }

  /// Validates a staged download for [levelId] before installation.
  Future<LevelValidationReport> validateDownloadedLevel(String levelId) async {
    final staged = _staged[levelId];
    if (staged == null) {
      throw StateError('Level "$levelId" has not been downloaded to staging.');
    }

    _setProgress(
      LevelUpdateProgress(
        stage: LevelUpdateStage.validating,
        levelId: levelId,
        fraction: 0.92,
        message: 'កំពុងផ្ទៀងផ្ទាត់ទិន្នន័យកម្រិត…',
      ),
    );

    final report = await validator.validateJsonString(
      staged.rawJson,
      expectedLevelId: levelId,
      expectedSha256: staged.entry.sha256Checksum,
    );
    if (!report.isValid) {
      _staged.remove(levelId);
      final error = FormatException(
        'Validation failed for $levelId: ${report.errors.join("; ")}',
      );
      _recordFailure(levelId, error);
      throw error;
    }
    _staged[levelId] = staged.withValidation(report);
    return report;
  }

  /// Atomically installs a validated download into [LocalLevelCache] and
  /// refreshes [MazeLevelLoader].
  Future<InstalledLevelRecord> installDownloadedLevel(String levelId) async {
    final staged = _staged[levelId];
    if (staged == null) {
      throw StateError('No staged download found for "$levelId".');
    }
    if (staged.validatedReport == null || !staged.validatedReport!.isValid) {
      await validateDownloadedLevel(levelId);
    }

    _setProgress(
      LevelUpdateProgress(
        stage: LevelUpdateStage.installing,
        levelId: levelId,
        fraction: 0.97,
        message: 'កំពុងដំឡើងកម្រិតថ្មី…',
      ),
    );

    try {
      final record = await localCache.stageValidateAndInstall(
        levelId: levelId,
        rawJson: staged.rawJson,
        expectedSha256: staged.entry.sha256Checksum,
        downloadedAssets: staged.assets,
        validator: validator,
      );
      _staged.remove(levelId);
      _availableUpdates.remove(levelId);
      _loader.invalidate(levelId);
      _lastError = null;
      _setProgress(
        LevelUpdateProgress(
          stage: LevelUpdateStage.completed,
          levelId: levelId,
          fraction: 1.0,
          message:
              'បានធ្វើបច្ចុប្បន្នភាព ${staged.entry.titleKm} ទៅ v${record.activeVersion}!',
        ),
      );
      return record;
    } catch (error) {
      _staged.remove(levelId);
      _recordFailure(levelId, error);
      rethrow;
    }
  }

  /// Runs the full safe pipeline (`download` → `validate` → `install`) for [levelId].
  Future<InstalledLevelRecord> updateLevel(String levelId) async {
    await downloadLevel(levelId);
    await validateDownloadedLevel(levelId);
    return installDownloadedLevel(levelId);
  }

  /// Updates all levels with newer remote versions; continues past single-level errors.
  Future<int> updateAllAvailableLevels() async {
    final targets = availableUpdates.map((u) => u.levelId).toList();
    var updatedCount = 0;
    for (final id in targets) {
      try {
        await updateLevel(id);
        updatedCount++;
      } catch (error) {
        debugPrint(
          'Skipping failed update for $id (previous version kept): $error',
        );
      }
    }
    return updatedCount;
  }

  /// Removes cached OTA versions for [levelId], restoring the bundled APK level.
  Future<void> clearLevelCache(String levelId) async {
    _staged.remove(levelId);
    await localCache.clearLevelCache(levelId);
    _loader.invalidate(levelId);
    notifyListeners();
  }

  void _recordFailure(String levelId, Object error) {
    _lastError = error.toString();
    _setProgress(
      LevelUpdateProgress(
        stage: LevelUpdateStage.failed,
        levelId: levelId,
        message: 'បរាជ័យក្នុងការទាញយកកម្រិត — រក្សាកម្រិតចាស់ដដែល។',
      ),
    );
  }

  void _setProgress(LevelUpdateProgress next) {
    _progress = next;
    notifyListeners();
  }
}
