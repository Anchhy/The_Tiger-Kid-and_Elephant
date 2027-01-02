import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import '../../gameplay/ai/tiger_difficulty.dart';
import '../../khmer_puzzle/data/khmer_vocabulary_loader.dart';
import '../../khmer_puzzle/integration/puzzle_integration_adapter.dart';
import '../../khmer_puzzle/models/vocabulary_item.dart';
import '../../khmer_puzzle/repositories/khmer_puzzle_repository.dart';
import '../../khmer_puzzle/services/puzzle_difficulty_service.dart';
import '../models/level_package.dart';

enum ValidationSeverity { error, warning }

/// One diagnostic item found while checking a [LevelPackage].
class LevelValidationIssue {
  const LevelValidationIssue({
    required this.code,
    required this.field,
    required this.message,
    this.severity = ValidationSeverity.error,
  });

  final String code;
  final String field;
  final String message;
  final ValidationSeverity severity;

  bool get isError => severity == ValidationSeverity.error;

  @override
  String toString() =>
      '[${severity.name.toUpperCase()}] $code ($field): $message';
}

/// Aggregated validation outcome used by both the Admin Dashboard and Android client.
class LevelValidationReport {
  const LevelValidationReport({this.package, this.issues = const []});

  final LevelPackage? package;
  final List<LevelValidationIssue> issues;

  List<LevelValidationIssue> get errors =>
      issues.where((issue) => issue.isError).toList(growable: false);

  List<LevelValidationIssue> get warnings =>
      issues.where((issue) => !issue.isError).toList(growable: false);

  bool get isValid => package != null && errors.isEmpty;
}

/// Validates [LevelPackage] JSON envelopes, SHA-256 digests, asset safety,
/// maze geometry/pathing, Tiger fairness, and offline Khmer puzzle solvability.
class LevelPackageValidator {
  LevelPackageValidator({
    AssetBundle? assetBundle,
    List<VocabularyItem>? baseVocabulary,
    this.maxPackageBytes = 512 * 1024,
  }) : _assetBundle = assetBundle,
       _baseVocabulary = baseVocabulary;

  static final RegExp levelIdPattern = RegExp(r'^level_([0-9]{2,3})$');
  static final RegExp sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

  final AssetBundle? _assetBundle;
  final List<VocabularyItem>? _baseVocabulary;
  final int maxPackageBytes;

  /// Parses and validates raw JSON text before installing or publishing.
  Future<LevelValidationReport> validateJsonString(
    String rawJson, {
    String? expectedLevelId,
    String? expectedSha256,
    bool requirePublishable = false,
  }) async {
    final bytes = utf8.encode(rawJson);
    if (bytes.isEmpty) {
      return const LevelValidationReport(
        issues: [
          LevelValidationIssue(
            code: 'EMPTY_PAYLOAD',
            field: 'root',
            message: 'Level package JSON cannot be empty.',
          ),
        ],
      );
    }
    if (bytes.length > maxPackageBytes) {
      return LevelValidationReport(
        issues: [
          LevelValidationIssue(
            code: 'PAYLOAD_TOO_LARGE',
            field: 'root',
            message:
                'Level package exceeds maximum allowed size ($maxPackageBytes bytes).',
          ),
        ],
      );
    }

    final LevelPackage package;
    try {
      package = LevelPackage.fromJsonString(rawJson);
    } on FormatException catch (error) {
      return LevelValidationReport(
        issues: [
          LevelValidationIssue(
            code: 'MALFORMED_JSON',
            field: 'root',
            message: error.message,
          ),
        ],
      );
    }

    // Accept either canonical SHA-256 or exact file-bytes SHA-256.
    if (expectedSha256 != null) {
      final normalized = expectedSha256.trim().toLowerCase();
      final rawDigest = sha256.convert(bytes).toString();
      final canonicalDigest = package.computeSha256();
      if (!sha256Pattern.hasMatch(normalized) ||
          (normalized != canonicalDigest && normalized != rawDigest)) {
        return LevelValidationReport(
          package: package,
          issues: [
            LevelValidationIssue(
              code: 'CHECKSUM_MISMATCH',
              field: 'sha256',
              message:
                  'SHA-256 integrity check failed (expected $normalized, canonical $canonicalDigest).',
            ),
          ],
        );
      }
    }

    return validatePackage(
      package,
      expectedLevelId: expectedLevelId,
      requirePublishable: requirePublishable,
    );
  }

  /// Validates an already-decoded [LevelPackage].
  Future<LevelValidationReport> validatePackage(
    LevelPackage package, {
    String? expectedLevelId,
    String? expectedSha256,
    bool requirePublishable = false,
    List<VocabularyItem>? baseVocabulary,
  }) async {
    final issues = <LevelValidationIssue>[];

    if (package.schemaVersion != currentLevelPackageSchemaVersion) {
      issues.add(
        LevelValidationIssue(
          code: 'UNSUPPORTED_SCHEMA',
          field: 'schemaVersion',
          message:
              'Unsupported schemaVersion ${package.schemaVersion} (expected $currentLevelPackageSchemaVersion).',
        ),
      );
    }

    if (expectedLevelId != null && package.levelId != expectedLevelId) {
      issues.add(
        LevelValidationIssue(
          code: 'LEVEL_ID_MISMATCH',
          field: 'levelId',
          message:
              'Package levelId "${package.levelId}" does not match expected "$expectedLevelId".',
        ),
      );
    }

    final idMatch = levelIdPattern.firstMatch(package.levelId);
    if (idMatch == null) {
      issues.add(
        LevelValidationIssue(
          code: 'INVALID_LEVEL_ID',
          field: 'levelId',
          message:
              'levelId "${package.levelId}" must match pattern level_01..level_999.',
        ),
      );
    } else {
      final parsedNumber = int.parse(idMatch.group(1)!);
      if (parsedNumber < 1 || parsedNumber != package.maze.levelNumber) {
        issues.add(
          LevelValidationIssue(
            code: 'LEVEL_NUMBER_MISMATCH',
            field: 'maze.levelNumber',
            message:
                'maze.levelNumber (${package.maze.levelNumber}) must match ${package.levelId} ($parsedNumber).',
          ),
        );
      }
    }

    if (package.version < 1) {
      issues.add(
        const LevelValidationIssue(
          code: 'INVALID_VERSION',
          field: 'version',
          message: 'version must be >= 1.',
        ),
      );
    }

    if (expectedSha256 != null) {
      final normalized = expectedSha256.trim().toLowerCase();
      final actual = package.computeSha256();
      if (!sha256Pattern.hasMatch(normalized) || normalized != actual) {
        issues.add(
          LevelValidationIssue(
            code: 'CHECKSUM_MISMATCH',
            field: 'sha256',
            message:
                'SHA-256 checksum mismatch (expected $normalized, computed $actual).',
          ),
        );
      }
    }

    if (requirePublishable &&
        package.status != LevelPublicationStatus.published) {
      issues.add(
        LevelValidationIssue(
          code: 'NOT_MARKED_PUBLISHED',
          field: 'status',
          message:
              'Level status is "${package.status.name}"; must be "published" to publish.',
        ),
      );
    }

    final images = package.metadata.visual.brushImages;
    if (images.isNotEmpty &&
        utf8.encode(package.toPrettyJson()).length > maxPackageBytes) {
      issues.add(
        const LevelValidationIssue(
          code: 'PACKAGE_TOO_LARGE',
          field: 'metadata.visual.brushImages',
          message:
              'This level is too large. Reset a brush image before publishing.',
        ),
      );
    }
    for (final entry in images.entries) {
      try {
        (await entry.value.decode()).dispose();
      } catch (_) {
        issues.add(
          LevelValidationIssue(
            code: 'INVALID_BRUSH_IMAGE',
            field: 'metadata.visual.brushImages.${entry.key.name}',
            message: 'Replace the unreadable ${entry.key.label} image.',
          ),
        );
      }
    }

    // Check asset paths and remote asset URLs against traversal / unsafe schemes.
    _checkRelativeAssetPath(
      package.metadata.visual.backgroundAsset,
      'metadata.visual.backgroundAsset',
      issues,
    );
    for (final entry in package.metadata.visual.tileAssets.entries) {
      _checkRelativeAssetPath(
        entry.value,
        'metadata.visual.tileAssets.${entry.key}',
        issues,
      );
    }
    for (final gate in package.maze.puzzleGates) {
      if (gate.visualCueAsset.trim().isNotEmpty) {
        _checkRelativeAssetPath(
          gate.visualCueAsset,
          'maze.puzzleGates.${gate.gateId}.visualCueAsset',
          issues,
        );
      }
    }
    for (final vocab in package.customVocabulary) {
      if (vocab.imagePath.trim().isNotEmpty) {
        _checkRelativeAssetPath(
          vocab.imagePath,
          'customVocabulary.${vocab.id}.image',
          issues,
        );
      }
    }
    for (final remote in package.metadata.requiredRemoteAssets) {
      _checkRelativeAssetPath(
        remote.relativePath,
        'metadata.requiredRemoteAssets.${remote.relativePath}',
        issues,
      );
      final uri = Uri.tryParse(remote.downloadUrl);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        issues.add(
          LevelValidationIssue(
            code: 'UNSAFE_REMOTE_URL',
            field: 'metadata.requiredRemoteAssets.${remote.relativePath}',
            message: 'Remote asset URL "${remote.downloadUrl}" must use HTTPS.',
          ),
        );
      }
      if (!sha256Pattern.hasMatch(remote.sha256)) {
        issues.add(
          LevelValidationIssue(
            code: 'INVALID_ASSET_HASH',
            field: 'metadata.requiredRemoteAssets.${remote.relativePath}',
            message: 'Remote asset sha256 must be a 64-character hex digest.',
          ),
        );
      }
    }

    // Check maze dimensions, geometry, boundaries, spawns, patrols, and BFS reachability.
    final maze = package.maze;
    if (maze.levelNameEn.trim().isEmpty || maze.levelNameKm.trim().isEmpty) {
      issues.add(
        const LevelValidationIssue(
          code: 'MISSING_LEVEL_NAME',
          field: 'maze.levelName',
          message: 'Both English and Khmer level names are required.',
        ),
      );
    }
    if (maze.rows < 5 || maze.rows > 15 || maze.cols < 5 || maze.cols > 15) {
      issues.add(
        LevelValidationIssue(
          code: 'UNSUPPORTED_DIMENSIONS',
          field: 'maze.dimensions',
          message:
              'Maze dimensions (${maze.rows}x${maze.cols}) must be between 5x5 and 15x15.',
        ),
      );
    }
    try {
      maze.validateMaze();
    } on FormatException catch (error) {
      issues.add(
        LevelValidationIssue(
          code: 'INVALID_MAZE_GEOMETRY',
          field: 'maze',
          message: error.message,
        ),
      );
    }

    for (final tiger in maze.tigers) {
      if (tiger.puzzleTimeSpeedMultiplier != 0.0) {
        issues.add(
          LevelValidationIssue(
            code: 'INVALID_PUZZLE_SPEED_MULTIPLIER',
            field: 'maze.tigers.${tiger.tigerId}',
            message:
                'puzzleTimeSpeedMultiplier must be 0.0 so Tigers freeze during Khmer puzzles.',
          ),
        );
      }
      final chaseSeconds = tiger.chaseSecondsPerTile;
      if (chaseSeconds != null &&
          chaseSeconds <
              (128.0 / (170.0 * TigerDifficulty.fairChaseRatio)) * 0.5) {
        issues.add(
          LevelValidationIssue(
            code: 'EXTREME_TIGER_SPEED',
            field: 'maze.tigers.${tiger.tigerId}.chaseSecondsPerTile',
            message:
                'Tiger chase pace ($chaseSeconds s/tile) is unusually fast and will be clamped by fairness rules.',
            severity: ValidationSeverity.warning,
          ),
        );
      }
    }

    for (final alcove in maze.safeWaitingAlcoves) {
      final hasEntrance = alcove.neighbours.any(
        (n) =>
            n.row > 0 &&
            n.row < maze.rows - 1 &&
            n.col > 0 &&
            n.col < maze.cols - 1 &&
            maze.rawAsciiGrid[n.row][n.col] != '#',
      );
      if (!hasEntrance) {
        issues.add(
          LevelValidationIssue(
            code: 'UNREACHABLE_SAFE_ALCOVE',
            field: 'maze.safeWaitingAlcoves',
            message: 'Safe waiting alcove at $alcove is enclosed by walls.',
            severity: ValidationSeverity.warning,
          ),
        );
      }
    }

    // Verify 1-to-1 gate assignments and dry-run Khmer puzzle generation.
    final mazeGateIds = [for (final gate in maze.puzzleGates) gate.gateId];
    if (package.gateAssignments.length != mazeGateIds.length) {
      issues.add(
        LevelValidationIssue(
          code: 'GATE_ASSIGNMENT_COUNT_MISMATCH',
          field: 'gateAssignments',
          message:
              'Expected ${mazeGateIds.length} gate assignments for gates $mazeGateIds, found ${package.gateAssignments.length}.',
        ),
      );
    }

    final seenGateIds = <String>{};
    final seenOrders = <int>{};
    for (final assignment in package.gateAssignments) {
      if (assignment.levelId != package.levelId) {
        issues.add(
          LevelValidationIssue(
            code: 'ASSIGNMENT_LEVEL_MISMATCH',
            field: 'gateAssignments.${assignment.gateId}',
            message:
                'Gate assignment levelId "${assignment.levelId}" must match "${package.levelId}".',
          ),
        );
      }
      if (!mazeGateIds.contains(assignment.gateId)) {
        issues.add(
          LevelValidationIssue(
            code: 'UNKNOWN_ASSIGNMENT_GATE',
            field: 'gateAssignments.${assignment.gateId}',
            message:
                'Gate "${assignment.gateId}" does not exist in maze.puzzleGates.',
          ),
        );
      }
      if (!seenGateIds.add(assignment.gateId)) {
        issues.add(
          LevelValidationIssue(
            code: 'DUPLICATE_GATE_ASSIGNMENT',
            field: 'gateAssignments.${assignment.gateId}',
            message: 'Duplicate gate assignment for "${assignment.gateId}".',
          ),
        );
      }
      if (!seenOrders.add(assignment.order)) {
        issues.add(
          LevelValidationIssue(
            code: 'DUPLICATE_GATE_ORDER',
            field: 'gateAssignments.${assignment.gateId}.order',
            message: 'Duplicate gate route order ${assignment.order}.',
          ),
        );
      }
    }

    final seenCustomIds = <String>{};
    for (final item in package.customVocabulary) {
      if (!seenCustomIds.add(item.id)) {
        issues.add(
          LevelValidationIssue(
            code: 'DUPLICATE_CUSTOM_VOCABULARY',
            field: 'customVocabulary.${item.id}',
            message: 'Duplicate custom vocabulary id "${item.id}".',
          ),
        );
      }
    }

    if (issues.where((i) => i.isError).isEmpty) {
      try {
        final baseItems =
            baseVocabulary ??
            _baseVocabulary ??
            await KhmerVocabularyLoader(
              assetBundle: _assetBundle,
            ).loadVocabulary();
        final repo = KhmerPuzzleRepository.fromItems(baseItems)
          ..upsertCustomVocabulary(package.customVocabulary);
        final adapter = PuzzleIntegrationAdapter(
          repository: repo,
          difficultyService: const PuzzleDifficultyService(),
        );
        for (final assignment in package.gateAssignments) {
          final request = assignment.toRequest();
          final outcome = await adapter.loadPuzzle(
            request,
            useKhmerDefinitions: true,
          );
          final target = request.configuration.targetVocabularyId;
          if (!outcome.isSuccess ||
              (target != null &&
                  outcome.puzzle?.targetVocabulary.id != target)) {
            issues.add(
              LevelValidationIssue(
                code: 'UNSOLVABLE_PUZZLE_GATE',
                field: 'gateAssignments.${assignment.gateId}',
                message:
                    'Could not generate valid Khmer puzzle for ${assignment.gateId}: ${outcome.error?.message ?? "target mismatch"}.',
              ),
            );
          }
        }
      } catch (error) {
        issues.add(
          LevelValidationIssue(
            code: 'VOCABULARY_VALIDATION_FAILED',
            field: 'customVocabulary',
            message: 'Khmer vocabulary check failed: $error',
          ),
        );
      }
    }

    return LevelValidationReport(
      package: package,
      issues: List.unmodifiable(issues),
    );
  }

  static void _checkRelativeAssetPath(
    String path,
    String field,
    List<LevelValidationIssue> issues,
  ) {
    final trimmed = path.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('/') ||
        trimmed.contains('\\') ||
        trimmed.split('/').contains('..') ||
        trimmed.contains(':')) {
      issues.add(
        LevelValidationIssue(
          code: 'UNSAFE_ASSET_PATH',
          field: field,
          message:
              'Asset path "$path" must be a safe relative path without ".." or URI schemes.',
        ),
      );
    }
  }
}
