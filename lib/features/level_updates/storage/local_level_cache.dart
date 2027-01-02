import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/level_package.dart';
import '../services/level_package_validator.dart';

/// Metadata for one validated level version installed in [LocalLevelCache].
class InstalledLevelRecord {
  const InstalledLevelRecord({
    required this.levelId,
    required this.activeVersion,
    required this.sha256,
    required this.installedAt,
    this.previousVersion,
    this.previousSha256,
  });

  final String levelId;
  final int activeVersion;
  final String sha256;
  final DateTime installedAt;
  final int? previousVersion;
  final String? previousSha256;

  factory InstalledLevelRecord.fromJson(Map<String, dynamic> json) {
    return InstalledLevelRecord(
      levelId: json['levelId'] as String,
      activeVersion: json['activeVersion'] as int,
      sha256: json['sha256'] as String,
      installedAt: DateTime.parse(json['installedAt'] as String).toUtc(),
      previousVersion: json['previousVersion'] as int?,
      previousSha256: json['previousSha256'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'levelId': levelId,
    'activeVersion': activeVersion,
    'sha256': sha256,
    'installedAt': installedAt.toUtc().toIso8601String(),
    if (previousVersion != null) 'previousVersion': previousVersion,
    if (previousSha256 != null) 'previousSha256': previousSha256,
  };
}

/// Abstract storage driver so Android/Linux use atomic file renames while
/// Web and fast unit tests can use an in-memory backend.
abstract interface class LevelCacheStore {
  Future<String?> readText(String relativePath);
  Future<Uint8List?> readBytes(String relativePath);
  Future<void> writeTextAtomic(String relativePath, String contents);
  Future<void> writeBytesAtomic(String relativePath, List<int> bytes);
  Future<void> deleteTree(String relativePrefix);
}

/// Atomic filesystem store backed by a dedicated root directory.
class FileSystemLevelCacheStore implements LevelCacheStore {
  FileSystemLevelCacheStore(this.rootDirectory);

  final Directory rootDirectory;
  int _tempCounter = 0;

  File _resolve(String relativePath) {
    final normalized = p.normalize(relativePath);
    if (p.isAbsolute(normalized) || normalized.startsWith('..')) {
      throw ArgumentError.value(relativePath, 'relativePath', 'Unsafe path');
    }
    return File(p.join(rootDirectory.path, normalized));
  }

  @override
  Future<String?> readText(String relativePath) async {
    final file = _resolve(relativePath);
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<Uint8List?> readBytes(String relativePath) async {
    final file = _resolve(relativePath);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  @override
  Future<void> writeTextAtomic(String relativePath, String contents) async {
    await writeBytesAtomic(relativePath, utf8.encode(contents));
  }

  @override
  Future<void> writeBytesAtomic(String relativePath, List<int> bytes) async {
    final target = _resolve(relativePath);
    await target.parent.create(recursive: true);
    final temp = File('${target.path}.tmp.${++_tempCounter}');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(target.path);
  }

  @override
  Future<void> deleteTree(String relativePrefix) async {
    final normalized = p.normalize(relativePrefix);
    if (p.isAbsolute(normalized) || normalized.startsWith('..')) {
      throw ArgumentError.value(
        relativePrefix,
        'relativePrefix',
        'Unsafe path',
      );
    }
    final targetPath = p.join(rootDirectory.path, normalized);
    final dir = Directory(targetPath);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
      return;
    }
    final file = File(targetPath);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

/// Pure in-memory store for tests and browser preview sessions.
class InMemoryLevelCacheStore implements LevelCacheStore {
  final Map<String, Uint8List> _files = {};

  @override
  Future<String?> readText(String relativePath) async {
    final bytes = _files[p.normalize(relativePath)];
    return bytes == null ? null : utf8.decode(bytes);
  }

  @override
  Future<Uint8List?> readBytes(String relativePath) async =>
      _files[p.normalize(relativePath)];

  @override
  Future<void> writeTextAtomic(String relativePath, String contents) async {
    _files[p.normalize(relativePath)] = Uint8List.fromList(
      utf8.encode(contents),
    );
  }

  @override
  Future<void> writeBytesAtomic(String relativePath, List<int> bytes) async {
    _files[p.normalize(relativePath)] = Uint8List.fromList(bytes);
  }

  @override
  Future<void> deleteTree(String relativePrefix) async {
    final prefix = p.normalize(relativePrefix);
    _files.removeWhere((key, _) => key == prefix || key.startsWith('$prefix/'));
  }
}

/// Manages staged downloads, integrity validation, atomic activation, and
/// corruption rollback for downloaded [LevelPackage]s.
class LocalLevelCache {
  LocalLevelCache({required LevelCacheStore store}) : _store = store;

  /// Opens the persistent device cache under `<ApplicationSupport>/level_updates`.
  static Future<LocalLevelCache> openDeviceCache() async {
    if (kIsWeb) {
      return LocalLevelCache(store: InMemoryLevelCacheStore());
    }
    final supportDir = await getApplicationSupportDirectory();
    return LocalLevelCache(
      store: FileSystemLevelCacheStore(
        Directory(p.join(supportDir.path, 'level_updates')),
      ),
    );
  }

  static const String _manifestPath = 'active_manifest.json';

  final LevelCacheStore _store;
  int _stagingNonce = 0;

  static String _installedPackagePath(String levelId, int version) =>
      'installed/$levelId/v$version/package.json';

  static String _installedAssetPath(
    String levelId,
    int version,
    String relativeAsset,
  ) => 'installed/$levelId/v$version/assets/$relativeAsset';

  /// Reads the active manifest map keyed by `levelId`.
  Future<Map<String, InstalledLevelRecord>> listInstalled() async {
    final source = await _store.readText(_manifestPath);
    if (source == null || source.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map<String, dynamic>) return const {};
      final levels = decoded['levels'];
      if (levels is! Map) return const {};
      final result = <String, InstalledLevelRecord>{};
      for (final entry in levels.entries) {
        if (entry.key is String && entry.value is Map) {
          final record = InstalledLevelRecord.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          result[record.levelId] = record;
        }
      }
      return Map.unmodifiable(result);
    } catch (error) {
      debugPrint('Corrupted active_manifest.json ignored: $error');
      return const {};
    }
  }

  Future<InstalledLevelRecord?> getInstalledRecord(String levelId) async =>
      (await listInstalled())[levelId];

  Future<int?> getInstalledVersion(String levelId) async =>
      (await getInstalledRecord(levelId))?.activeVersion;

  /// Reads and verifies the active cached [LevelPackage] for [levelId].
  ///
  /// If the active version file is missing or tampered with, automatically
  /// attempts rollback to `previousVersion`, and returns `null` if no valid
  /// cached version exists (allowing safe fallback to the bundled APK level).
  Future<LevelPackage?> readActivePackage(String levelId) async {
    final installed = await listInstalled();
    final record = installed[levelId];
    if (record == null) return null;

    final primary = await _readVerifiedVersion(
      levelId,
      record.activeVersion,
      record.sha256,
    );
    if (primary != null) return primary;

    debugPrint(
      'Cached $levelId v${record.activeVersion} failed integrity check; attempting rollback.',
    );
    if (record.previousVersion != null && record.previousSha256 != null) {
      final fallback = await _readVerifiedVersion(
        levelId,
        record.previousVersion!,
        record.previousSha256!,
      );
      if (fallback != null) {
        final healed = Map<String, InstalledLevelRecord>.of(installed);
        healed[levelId] = InstalledLevelRecord(
          levelId: levelId,
          activeVersion: record.previousVersion!,
          sha256: record.previousSha256!,
          installedAt: DateTime.now().toUtc(),
        );
        await _writeManifest(healed);
        return fallback;
      }
    }

    // Remove the broken manifest entry so bundled APK fallback takes over cleanly.
    final cleaned = Map<String, InstalledLevelRecord>.of(installed)
      ..remove(levelId);
    await _writeManifest(cleaned);
    return null;
  }

  Future<LevelPackage?> _readVerifiedVersion(
    String levelId,
    int version,
    String expectedSha256,
  ) async {
    try {
      final raw = await _store.readText(
        _installedPackagePath(levelId, version),
      );
      if (raw == null) return null;
      final pkg = LevelPackage.fromJsonString(raw);
      if (pkg.levelId != levelId ||
          pkg.version != version ||
          pkg.computeSha256() != expectedSha256.toLowerCase()) {
        return null;
      }
      pkg.maze.validateMaze();
      return pkg;
    } catch (_) {
      return null;
    }
  }

  /// Quarantines [rawJson] (and any [downloadedAssets]) in `.staging/`,
  /// runs full [validator] verification, writes the immutable `v<version>`
  /// slot, and atomically swaps `active_manifest.json` only on 100% success.
  ///
  /// Any previously valid version remains untouched if validation or I/O fails.
  Future<InstalledLevelRecord> stageValidateAndInstall({
    required String levelId,
    required String rawJson,
    required LevelPackageValidator validator,
    String? expectedSha256,
    Map<String, List<int>> downloadedAssets = const {},
  }) async {
    final stagingDir = '.staging/${levelId}_${++_stagingNonce}';
    try {
      await _store.writeTextAtomic('$stagingDir/package.json', rawJson);
      final stagedText = await _store.readText('$stagingDir/package.json');
      if (stagedText == null) {
        throw const FileSystemException('Failed to read staged level package.');
      }

      final report = await validator.validateJsonString(
        stagedText,
        expectedLevelId: levelId,
        expectedSha256: expectedSha256,
      );
      if (!report.isValid) {
        throw FormatException(
          'Downloaded level $levelId failed validation: ${report.errors.join("; ")}',
        );
      }

      final package = report.package!;
      for (final asset in package.metadata.requiredRemoteAssets) {
        final bytes = downloadedAssets[asset.relativePath];
        if (bytes == null) {
          throw FormatException(
            'Missing required remote asset "${asset.relativePath}" for $levelId.',
          );
        }
        await _store.writeBytesAtomic(
          _installedAssetPath(levelId, package.version, asset.relativePath),
          bytes,
        );
      }

      final canonicalJson = package.toPrettyJson();
      final canonicalHash = package.computeSha256();
      await _store.writeTextAtomic(
        _installedPackagePath(levelId, package.version),
        canonicalJson,
      );

      final currentManifest = Map<String, InstalledLevelRecord>.of(
        await listInstalled(),
      );
      final previous = currentManifest[levelId];
      final updatedRecord = InstalledLevelRecord(
        levelId: levelId,
        activeVersion: package.version,
        sha256: canonicalHash,
        installedAt: DateTime.now().toUtc(),
        previousVersion:
            previous != null && previous.activeVersion != package.version
            ? previous.activeVersion
            : previous?.previousVersion,
        previousSha256:
            previous != null && previous.activeVersion != package.version
            ? previous.sha256
            : previous?.previousSha256,
      );
      currentManifest[levelId] = updatedRecord;
      await _writeManifest(currentManifest);
      return updatedRecord;
    } finally {
      await _store.deleteTree(stagingDir);
    }
  }

  /// Reads a cached custom asset for the active version of [levelId], if any.
  Future<Uint8List?> readInstalledAsset(
    String levelId,
    String relativeAssetPath,
  ) async {
    final record = await getInstalledRecord(levelId);
    if (record == null) return null;
    return _store.readBytes(
      _installedAssetPath(levelId, record.activeVersion, relativeAssetPath),
    );
  }

  /// Clears cached versions for [levelId], reverting to the bundled APK level.
  Future<void> clearLevelCache(String levelId) async {
    final current = Map<String, InstalledLevelRecord>.of(await listInstalled())
      ..remove(levelId);
    await _writeManifest(current);
    await _store.deleteTree('installed/$levelId');
  }

  Future<void> _writeManifest(Map<String, InstalledLevelRecord> records) async {
    final encoded = const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': 1,
      'levels': {
        for (final entry in records.entries) entry.key: entry.value.toJson(),
      },
    });
    await _store.writeTextAtomic(_manifestPath, encoded);
  }
}
