import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../level_updates/config/supabase_config.dart';
import '../../level_updates/models/level_package.dart';
import '../../level_updates/services/level_package_validator.dart';

/// Authenticated administrator session returned by Supabase Auth.
class AdminAuthSession {
  const AdminAuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
    required this.role,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;
  final String role;
}

/// Summary row from `public.levels` for the Admin Dashboard catalog.
class AdminLevelSummary {
  const AdminLevelSummary({
    required this.levelId,
    required this.sortOrder,
    required this.titleEn,
    required this.titleKm,
    required this.status,
    required this.latestVersion,
    this.publishedVersion,
    this.updatedAt,
  });

  final String levelId;
  final int sortOrder;
  final String titleEn;
  final String titleKm;
  final LevelPublicationStatus status;
  final int latestVersion;
  final int? publishedVersion;
  final DateTime? updatedAt;

  factory AdminLevelSummary.fromJson(Map<String, dynamic> json) {
    final updatedRaw = json['updated_at'];
    return AdminLevelSummary(
      levelId: json['level_id'] as String,
      sortOrder: json['sort_order'] as int,
      titleEn: (json['title_en'] as String? ?? '').trim(),
      titleKm: (json['title_km'] as String? ?? '').trim(),
      status: LevelPublicationStatus.fromString(
        json['status'] as String? ?? 'draft',
      ),
      latestVersion: json['latest_version'] as int? ?? 0,
      publishedVersion: json['published_version'] as int?,
      updatedAt: updatedRaw is String ? DateTime.tryParse(updatedRaw) : null,
    );
  }
}

/// Snapshot row from `public.level_versions` for version history & rollback.
class AdminLevelVersionSnapshot {
  const AdminLevelVersionSnapshot({
    required this.levelId,
    required this.version,
    required this.state,
    required this.sha256Checksum,
    required this.releaseNotes,
    required this.package,
    this.createdAt,
    this.publishedAt,
  });

  final String levelId;
  final int version;
  final LevelPublicationStatus state;
  final String sha256Checksum;
  final String releaseNotes;
  final LevelPackage package;
  final DateTime? createdAt;
  final DateTime? publishedAt;

  factory AdminLevelVersionSnapshot.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['created_at'];
    final publishedRaw = json['published_at'];
    return AdminLevelVersionSnapshot(
      levelId: json['level_id'] as String,
      version: json['version'] as int,
      state: LevelPublicationStatus.fromString(
        json['lifecycle_state'] as String? ?? 'draft',
      ),
      sha256Checksum: json['sha256_checksum'] as String,
      releaseNotes: (json['release_notes'] as String? ?? '').trim(),
      package: LevelPackage.fromJson(
        Map<String, dynamic>.from(json['package_json'] as Map),
      ),
      createdAt: createdRaw is String ? DateTime.tryParse(createdRaw) : null,
      publishedAt: publishedRaw is String
          ? DateTime.tryParse(publishedRaw)
          : null,
    );
  }
}

class AdminApiException implements Exception {
  const AdminApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Admin backend gateway for Supabase Auth, Drafts, Safe Publishing,
/// Version History, and Storage uploads.
abstract interface class AdminBackendGateway {
  AdminAuthSession? get currentSession;

  Future<AdminAuthSession> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<List<AdminLevelSummary>> fetchAllLevels();

  Future<List<AdminLevelVersionSnapshot>> fetchVersionHistory(String levelId);

  Future<LevelPackage> saveDraft(
    LevelPackage package, {
    String releaseNotes = '',
  });

  Future<LevelPackage> publishLevel(
    LevelPackage package, {
    required LevelPackageValidator validator,
    String releaseNotes = '',
  });

  Future<void> setPublicationStatus(
    String levelId,
    LevelPublicationStatus status, {
    String notes = '',
  });
}

/// Production Supabase implementation using Auth JWTs, Storage, and ACID RPCs.
class SupabaseAdminClient implements AdminBackendGateway {
  SupabaseAdminClient({
    this.config = const SupabaseConfig(),
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client();

  final SupabaseConfig config;
  final http.Client _client;
  AdminAuthSession? _session;

  @override
  AdminAuthSession? get currentSession => _session;

  Map<String, String> _headers({bool jsonBody = false}) {
    final token = _session?.accessToken;
    return {
      'apikey': config.publishableKey,
      if (token != null) 'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      if (jsonBody) 'Content-Type': 'application/json',
    };
  }

  void _requireAuthenticated() {
    if (_session == null) {
      throw const AdminApiException(
        'Please sign in with an administrator account first.',
        statusCode: 401,
      );
    }
  }

  @override
  Future<AdminAuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final authUri = config
        .authUri('token')
        .replace(queryParameters: {'grant_type': 'password'});
    final response = await _client.post(
      authUri,
      headers: {
        'apikey': config.publishableKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'email': email.trim(), 'password': password}),
    );
    if (response.statusCode != 200) {
      throw AdminApiException(
        _extractError(response.body, 'Authentication failed.'),
        statusCode: response.statusCode,
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final accessToken = data['access_token'] as String? ?? '';
    final refreshToken = data['refresh_token'] as String? ?? '';
    final user = data['user'] as Map<String, dynamic>? ?? const {};
    final userId = user['id'] as String? ?? '';
    final userEmail = user['email'] as String? ?? email.trim();
    if (accessToken.isEmpty || userId.isEmpty) {
      throw const AdminApiException('Invalid authentication response.');
    }

    // Verify membership in `public.admin_profiles` (never trust user_metadata!).
    final profileUri = config.restUri('admin_profiles', {
      'user_id': 'eq.$userId',
      'select': 'role,email',
      'limit': '1',
    });
    final profileResp = await _client.get(
      profileUri,
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      },
    );
    if (profileResp.statusCode != 200) {
      throw AdminApiException(
        'Failed to verify administrator profile.',
        statusCode: profileResp.statusCode,
      );
    }
    final profiles = jsonDecode(profileResp.body);
    if (profiles is! List || profiles.isEmpty) {
      throw const AdminApiException(
        'Signed-in user is not registered in admin_profiles. Unauthorized.',
        statusCode: 403,
      );
    }
    final role = (profiles.first as Map)['role'] as String? ?? 'admin';
    return _session = AdminAuthSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: userId,
      email: userEmail,
      role: role,
    );
  }

  @override
  Future<void> signOut() async {
    final token = _session?.accessToken;
    _session = null;
    if (token == null) return;
    try {
      await _client.post(
        config.authUri('logout'),
        headers: {
          'apikey': config.publishableKey,
          'Authorization': 'Bearer $token',
        },
      );
    } catch (_) {
      // Clear local session regardless of network logout outcome.
    }
  }

  @override
  Future<List<AdminLevelSummary>> fetchAllLevels() async {
    final uri = config.restUri('levels', {
      'select':
          'level_id,sort_order,title_en,title_km,status,latest_version,published_version,updated_at',
      'order': 'sort_order.asc',
    });
    final response = await _client.get(uri, headers: _headers());
    if (response.statusCode != 200) {
      throw AdminApiException(
        _extractError(response.body, 'Could not fetch levels catalog.'),
        statusCode: response.statusCode,
      );
    }
    final rows = jsonDecode(response.body) as List;
    return List.unmodifiable([
      for (final row in rows)
        AdminLevelSummary.fromJson(Map<String, dynamic>.from(row as Map)),
    ]);
  }

  @override
  Future<List<AdminLevelVersionSnapshot>> fetchVersionHistory(
    String levelId,
  ) async {
    final uri = config.restUri('level_versions', {
      'level_id': 'eq.$levelId',
      'select':
          'level_id,version,lifecycle_state,sha256_checksum,release_notes,created_at,published_at,package_json',
      'order': 'version.desc',
    });
    final response = await _client.get(uri, headers: _headers());
    if (response.statusCode != 200) {
      throw AdminApiException(
        _extractError(response.body, 'Could not load version history.'),
        statusCode: response.statusCode,
      );
    }
    final rows = jsonDecode(response.body) as List;
    return List.unmodifiable([
      for (final row in rows)
        AdminLevelVersionSnapshot.fromJson(
          Map<String, dynamic>.from(row as Map),
        ),
    ]);
  }

  @override
  Future<LevelPackage> saveDraft(
    LevelPackage package, {
    String releaseNotes = '',
  }) async {
    _requireAuthenticated();
    final existing = await _findLevelSummary(package.levelId);
    final targetVersion = existing == null
        ? 1
        : (existing.publishedVersion != null &&
                  existing.latestVersion <= existing.publishedVersion!
              ? existing.publishedVersion! + 1
              : existing.latestVersion);

    final draft = package.copyWith(
      version: targetVersion < 1 ? 1 : targetVersion,
      status: LevelPublicationStatus.draft,
      releaseNotes: releaseNotes.isNotEmpty
          ? releaseNotes
          : package.releaseNotes,
    );
    final digest = draft.computeSha256();

    final response = await _client.post(
      config.restUri('rpc/save_level_draft'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({
        'p_level_id': draft.levelId,
        'p_sort_order': draft.maze.levelNumber,
        'p_title_en': draft.maze.levelNameEn,
        'p_title_km': draft.maze.levelNameKm,
        'p_version': draft.version,
        'p_package_json': draft.toJson(),
        'p_sha256': digest,
        'p_release_notes': draft.releaseNotes,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AdminApiException(
        _extractError(response.body, 'Failed to save draft.'),
        statusCode: response.statusCode,
      );
    }
    return draft;
  }

  @override
  Future<LevelPackage> publishLevel(
    LevelPackage package, {
    required LevelPackageValidator validator,
    String releaseNotes = '',
  }) async {
    _requireAuthenticated();

    final existing = await _findLevelSummary(package.levelId);
    final nextVersion = existing == null ? 1 : existing.latestVersion + 1;
    final now = DateTime.now().toUtc();

    final candidate = package.copyWith(
      version: nextVersion,
      status: LevelPublicationStatus.published,
      publishedAt: now,
      releaseNotes: releaseNotes.isNotEmpty
          ? releaseNotes
          : package.releaseNotes,
    );

    // Mandatory pre-publish safety gate: never publish invalid or unsolvable levels!
    final report = await validator.validatePackage(
      candidate,
      requirePublishable: true,
    );
    if (!report.isValid) {
      throw AdminApiException(
        'Cannot publish invalid level:\n${report.errors.map((e) => '• ${e.message}').join('\n')}',
        statusCode: 422,
      );
    }

    final digest = candidate.computeSha256();
    final storageObjectPath =
        '${candidate.levelId}/v${candidate.version}/package.json';

    // Upload JSON bundle to Supabase Storage CDN (optional fast path for clients).
    final uploadResp = await _client.post(
      config.storageObjectUri(storageObjectPath),
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer ${_session!.accessToken}',
        'Content-Type': 'application/json',
        'x-upsert': 'true',
      },
      body: utf8.encode(candidate.toPrettyJson()),
    );
    final uploadedPath =
        uploadResp.statusCode >= 200 && uploadResp.statusCode < 300
        ? storageObjectPath
        : null;

    // Commit atomic publish transaction via SQL RPC.
    final rpcResp = await _client.post(
      config.restUri('rpc/publish_level_package'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({
        'p_level_id': candidate.levelId,
        'p_sort_order': candidate.maze.levelNumber,
        'p_title_en': candidate.maze.levelNameEn,
        'p_title_km': candidate.maze.levelNameKm,
        'p_version': candidate.version,
        'p_package_json': candidate.toJson(),
        'p_sha256': digest,
        'p_storage_path': uploadedPath,
        'p_release_notes': candidate.releaseNotes,
      }),
    );
    if (rpcResp.statusCode < 200 || rpcResp.statusCode >= 300) {
      throw AdminApiException(
        _extractError(rpcResp.body, 'Failed to publish level.'),
        statusCode: rpcResp.statusCode,
      );
    }
    return candidate;
  }

  @override
  Future<void> setPublicationStatus(
    String levelId,
    LevelPublicationStatus status, {
    String notes = '',
  }) async {
    _requireAuthenticated();
    final response = await _client.post(
      config.restUri('rpc/set_level_publication_status'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({
        'p_level_id': levelId,
        'p_status': status.name,
        'p_notes': notes,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AdminApiException(
        _extractError(response.body, 'Failed to update publication status.'),
        statusCode: response.statusCode,
      );
    }
  }

  Future<AdminLevelSummary?> _findLevelSummary(String levelId) async {
    final all = await fetchAllLevels();
    for (final item in all) {
      if (item.levelId == levelId) return item;
    }
    return null;
  }

  static String _extractError(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final msg =
            decoded['message'] ??
            decoded['error_description'] ??
            decoded['msg'] ??
            decoded['error'];
        if (msg is String && msg.trim().isNotEmpty) return msg.trim();
      }
    } catch (_) {}
    return fallback;
  }
}
