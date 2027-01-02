import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/khmer.dart';
import '../../../screens/game_screen.dart';
import '../../../ui/game_theme.dart';
import '../../gameplay/config/level_config.dart';
import '../../gameplay/config/maze_level_loader.dart';
import '../../gameplay/config/playable_maze.dart';
import '../../gameplay/level_game_factory.dart';
import '../../khmer_puzzle/data/khmer_vocabulary_loader.dart';
import '../../khmer_puzzle/integration/puzzle_integration_adapter.dart';
import '../../khmer_puzzle/models/puzzle_enums.dart';
import '../../khmer_puzzle/models/vocabulary_item.dart';
import '../../khmer_puzzle/repositories/khmer_puzzle_repository.dart';
import '../../level_updates/models/level_package.dart';
import '../../level_updates/services/level_package_validator.dart';
import '../services/brush_image_import.dart';
import '../services/supabase_admin_client.dart';
import '../state/admin_editor_state.dart';
import '../widgets/brush_palette.dart';

/// Full-featured Visual Level Editor & Online Publishing Studio.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    this.backend,
    this.validator,
    this.initialPackage,
    this.assetBundle,
  });

  final AdminBackendGateway? backend;
  final LevelPackageValidator? validator;
  final LevelPackage? initialPackage;
  final AssetBundle? assetBundle;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  AssetBundle get _bundle => widget.assetBundle ?? rootBundle;

  late final AdminBackendGateway _backend =
      widget.backend ?? SupabaseAdminClient();
  late final LevelPackageValidator _validator =
      widget.validator ?? LevelPackageValidator(assetBundle: _bundle);
  late final AdminEditorController _editor = AdminEditorController(
    initialPackage:
        widget.initialPackage ??
        AdminEditorController.createBlankLevel(
          levelNumber: 3,
          titleEn: 'Jungle Temple',
          titleKm: 'ប្រាសាទព្រៃ',
        ),
  );

  List<VocabularyItem> _allVocabulary = const [];
  List<AdminLevelSummary> _cloudLevels = const [];
  List<AdminLevelVersionSnapshot> _versionHistory = const [];
  LevelValidationReport? _lastValidation;
  bool _busy = false;
  String? _bannerMessage;
  bool _bannerIsError = false;

  @override
  void initState() {
    super.initState();
    _editor.addListener(_onEditorChanged);
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    _editor.removeListener(_onEditorChanged);
    _editor.dispose();
    super.dispose();
  }

  void _onEditorChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    try {
      final vocab = await KhmerVocabularyLoader(
        assetBundle: _bundle,
      ).loadVocabulary();
      if (mounted) setState(() => _allVocabulary = vocab);
    } catch (_) {}

    // If no explicit initialPackage was supplied, load bundled Level 3 as starter.
    if (widget.initialPackage == null) {
      try {
        final raw3 = await _bundle.loadString(
          'assets/data/mazes/level_03.json',
        );
        final cfg3 = MazeLevelLoader.parse(raw3, levelId: thirdLevelId);
        if (!mounted) return;
        _editor.loadPackage(
          LevelPackage.fromBundledLevel(levelId: thirdLevelId, maze: cfg3),
        );
      } catch (_) {}
    }
    await _refreshCloudCatalog();
    await _runValidation(silent: true);
  }

  Future<void> _refreshCloudCatalog() async {
    try {
      final catalog = await _backend.fetchAllLevels();
      final history = await _backend.fetchVersionHistory(
        _editor.package.levelId,
      );
      if (mounted) {
        setState(() {
          _cloudLevels = catalog;
          _versionHistory = history;
        });
      }
    } catch (_) {
      // Offline or unconfigured: local studio editing still works.
    }
  }

  void _showStatus(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _bannerMessage = message;
      _bannerIsError = error;
    });
  }

  Future<LevelValidationReport> _runValidation({bool silent = false}) async {
    final package = _editor.package;
    final report = await _validator.validatePackage(
      package,
      baseVocabulary: _allVocabulary.isEmpty ? null : _allVocabulary,
    );
    if (mounted && package == _editor.package) {
      setState(() => _lastValidation = report);
      if (!silent) {
        _showStatus(
          report.isValid
              ? 'Level ${_editor.package.levelId} passed all ${report.warnings.isEmpty ? "checks" : "checks (${report.warnings.length} warning)"}!'
              : 'Validation found ${report.errors.length} error(s). Check the Validation tab.',
          error: !report.isValid,
        );
      }
    }
    return report;
  }

  Future<void> _openLivePreview() async {
    final report = await _runValidation();
    if (!report.isValid || !mounted) return;

    final pkg = _editor.package;
    final repo = KhmerPuzzleRepository.fromItems(_allVocabulary)
      ..upsertCustomVocabulary(pkg.customVocabulary);
    final previewAdapter = PuzzleIntegrationAdapter(repository: repo);
    final playable = PlayableMaze(
      pkg.levelId,
      pkg.maze,
      gateAssignments: pkg.gateAssignments,
      package: pkg,
    );

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          levelId: pkg.levelId,
          puzzleAdapter: previewAdapter,
          gameFactory: (_, launcher) =>
              VillageTrailGame.fromMaze(playable, launcher),
        ),
      ),
    );
  }

  Future<void> _saveDraftToCloud() async {
    if (_backend.currentSession == null) {
      final signedIn = await _promptSignIn();
      if (!signedIn) return;
    }
    setState(() => _busy = true);
    try {
      final saved = await _backend.saveDraft(_editor.package);
      _editor.loadPackage(saved);
      await _refreshCloudCatalog();
      _showStatus('Saved ${saved.levelId} v${saved.version} as Draft.');
    } catch (error) {
      _showStatus('Save Draft failed: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publishToCloud() async {
    final report = await _runValidation();
    if (!report.isValid) return;

    if (_backend.currentSession == null) {
      final signedIn = await _promptSignIn();
      if (!signedIn) return;
    }
    if (!mounted) return;

    final notesController = TextEditingController(
      text: _editor.package.releaseNotes,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Publish ${_editor.package.levelId}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Android players will automatically receive this new version of '
              '"${_editor.package.maze.levelNameEn}" without reinstalling the APK.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                labelText: 'Release notes (optional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.cloud_upload_rounded),
            label: const Text('Publish Live'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      final published = await _backend.publishLevel(
        _editor.package,
        validator: _validator,
        releaseNotes: notesController.text.trim(),
      );
      _editor.loadPackage(published);
      await _refreshCloudCatalog();
      _showStatus(
        'Published ${published.levelId} v${published.version} (SHA-256: ${published.computeSha256().substring(0, 10)}…)!',
      );
    } catch (error) {
      _showStatus('$error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeStatus(LevelPublicationStatus status) async {
    if (_backend.currentSession == null) {
      final signedIn = await _promptSignIn();
      if (!signedIn) return;
    }
    setState(() => _busy = true);
    try {
      await _backend.setPublicationStatus(_editor.package.levelId, status);
      await _refreshCloudCatalog();
      _showStatus(
        'Updated ${_editor.package.levelId} status to ${status.name}.',
      );
    } catch (error) {
      _showStatus('Status change failed: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _promptSignIn() async {
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String? modalError;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Admin Authentication (Supabase)'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const ValueKey('admin-email-input'),
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Admin Email',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('admin-password-input'),
                  controller: passwordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (modalError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    modalError!,
                    style: const TextStyle(color: Color(0xFFB3261E)),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('admin-signin-submit'),
              onPressed: () async {
                try {
                  await _backend.signIn(
                    email: emailCtrl.text,
                    password: passwordCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (err) {
                  setModalState(() => modalError = '$err');
                }
              },
              child: const Text('Sign In'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await _refreshCloudCatalog();
      setState(() {});
      return true;
    }
    return false;
  }

  Future<void> _promptCreateNewLevel() async {
    var levelNum = 4;
    var gridSize = 9;
    final enCtrl = TextEditingController(text: 'Stone Bridge');
    final kmCtrl = TextEditingController(text: 'ស្ពានថ្ម');
    final create = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Create New Level'),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: levelNum,
                  decoration: const InputDecoration(labelText: 'Level Number'),
                  items: [
                    for (var n = 1; n <= 12; n++)
                      DropdownMenuItem(
                        value: n,
                        child: Text(
                          'Level $n (level_${n.toString().padLeft(2, '0')})',
                        ),
                      ),
                  ],
                  onChanged: (v) => setModalState(() => levelNum = v ?? 4),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: gridSize,
                  decoration: const InputDecoration(labelText: 'Grid Size'),
                  items: const [
                    DropdownMenuItem(value: 7, child: Text('7 × 7 (Compact)')),
                    DropdownMenuItem(value: 9, child: Text('9 × 9 (Standard)')),
                    DropdownMenuItem(value: 11, child: Text('11 × 11 (Large)')),
                  ],
                  onChanged: (v) => setModalState(() => gridSize = v ?? 9),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: enCtrl,
                  decoration: const InputDecoration(labelText: 'English Name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: kmCtrl,
                  decoration: const InputDecoration(labelText: 'Khmer Name'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (create != true) return;
    _editor.loadPackage(
      AdminEditorController.createBlankLevel(
        levelNumber: levelNum,
        rows: gridSize,
        cols: gridSize,
        titleEn: enCtrl.text.trim().isEmpty
            ? 'Level $levelNum'
            : enCtrl.text.trim(),
        titleKm: kmCtrl.text.trim().isEmpty
            ? levelTitleKm(levelNum)
            : kmCtrl.text.trim(),
      ),
    );
    await _refreshCloudCatalog();
    await _runValidation(silent: true);
  }

  Future<void> _loadBundledOrCloudLevel(String levelId) async {
    setState(() => _busy = true);
    try {
      final history = await _backend.fetchVersionHistory(levelId);
      if (history.isNotEmpty) {
        if (!mounted) return;
        _editor.loadPackage(history.first.package);
        _versionHistory = history;
        await _runValidation(silent: true);
        if (!mounted) return;
        setState(() => _busy = false);
        _showStatus(
          'Loaded $levelId v${history.first.version} (${history.first.state.name}) from Supabase.',
        );
        return;
      }
    } catch (_) {}

    try {
      final assetPath = mazeLevelAssets[levelId];
      if (assetPath != null) {
        final raw = await _bundle.loadString(assetPath);
        final cfg = MazeLevelLoader.parse(raw, levelId: levelId);
        _editor.loadPackage(
          LevelPackage.fromBundledLevel(levelId: levelId, maze: cfg),
        );
        await _runValidation(silent: true);
        _showStatus('Loaded bundled $levelId template.');
      }
    } catch (error) {
      _showStatus('Could not load $levelId: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pkg = _editor.package;
    final session = _backend.currentSession;
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final narrowBar = MediaQuery.sizeOf(context).width < 1520;

    return Scaffold(
      backgroundColor: const Color(0xFF0E2119),
      appBar: AppBar(
        backgroundColor: darkJungle,
        title: narrowBar
            ? null
            : Text(
                'Admin Level Studio • ${pkg.levelId} (v${pkg.version} ${pkg.status.name})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
        toolbarHeight: 56,
        bottom: narrowBar
            ? PreferredSize(
                preferredSize: const Size.fromHeight(30),
                child: Text(
                  'Admin Level Studio • ${pkg.levelId} (v${pkg.version} ${pkg.status.name})',
                  style: const TextStyle(
                    color: parchment,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            : null,
        titleSpacing: 12,
        actions: [
          SizedBox(
            width: narrowBar ? MediaQuery.sizeOf(context).width : null,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Undo',
                    onPressed: _editor.canUndo ? _editor.undo : null,
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  IconButton(
                    tooltip: 'Redo',
                    onPressed: _editor.canRedo ? _editor.redo : null,
                    icon: const Icon(Icons.redo_rounded),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : _promptCreateNewLevel,
                    icon: const Icon(
                      Icons.add_box_outlined,
                      color: sandstoneGold,
                    ),
                    label: const Text(
                      'New Level',
                      style: TextStyle(color: parchment),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : () => _runValidation(),
                    icon: const Icon(
                      Icons.verified_outlined,
                      color: sandstoneGold,
                    ),
                    label: const Text(
                      'Validate',
                      style: TextStyle(color: parchment),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : _openLivePreview,
                    icon: const Icon(
                      Icons.play_circle_outline,
                      color: sandstoneGold,
                    ),
                    label: const Text(
                      'Preview',
                      style: TextStyle(color: parchment),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : _saveDraftToCloud,
                    icon: const Icon(Icons.save_outlined, color: sandstoneGold),
                    label: const Text(
                      'Save Draft',
                      style: TextStyle(color: parchment),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    child: FilledButton.icon(
                      key: const ValueKey('admin-publish-button'),
                      onPressed: _busy ? null : _publishToCloud,
                      icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                      label: const Text('Publish'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: Icon(
                        session == null
                            ? Icons.lock_outline
                            : Icons.verified_user,
                        size: 16,
                      ),
                      label: Text(session == null ? 'Sign In' : session.email),
                      onPressed: () async {
                        if (session == null) {
                          await _promptSignIn();
                        } else {
                          await _backend.signOut();
                          if (mounted) setState(() {});
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_bannerMessage != null)
            Material(
              color: _bannerIsError
                  ? const Color(0xFF7A1C16)
                  : const Color(0xFF1A4F37),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Icon(
                      _bannerIsError
                          ? Icons.error_outline
                          : Icons.check_circle_outline,
                      color: parchment,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _bannerMessage!,
                        style: const TextStyle(color: parchment),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: parchment, size: 16),
                      onPressed: () => setState(() => _bannerMessage = null),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 250, child: _buildLeftToolPalette()),
                      Expanded(child: _buildCenterMazeGrid()),
                      SizedBox(width: 350, child: _buildRightInspector()),
                    ],
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        _buildLeftToolPalette(),
                        const SizedBox(height: 12),
                        SizedBox(height: 420, child: _buildCenterMazeGrid()),
                        const SizedBox(height: 12),
                        SizedBox(height: 540, child: _buildRightInspector()),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _changeBrushImage({bool upload = false, String? path}) async {
    final package = _editor.package;
    final tool = _editor.activeTool;
    if (!upload && path == null) {
      _editor.setBrushImage(tool, null);
      await _runValidation(silent: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final image = upload
          ? await pickBrushImage(tool)
          : await prepareBrushImage(
              Uint8List.sublistView(await _bundle.load(path!)),
              tool,
            );
      if (!mounted || image == null) return;
      if (package != _editor.package) {
        _showStatus(
          'The level changed. Please choose the image again.',
          error: true,
        );
        return;
      }
      _editor.setBrushImage(tool, image);
      _showStatus('${tool.label} image applied. Save Draft to keep it online.');
      await _runValidation(silent: true);
    } on FormatException catch (error) {
      if (mounted) _showStatus(error.message, error: true);
    } catch (_) {
      if (mounted) {
        _showStatus(
          'Could not open this image. Try a different PNG, JPG or WebP.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildLeftToolPalette() {
    final levelChoices = <String>{
      ...mazeLevelAssets.keys,
      ..._cloudLevels.map((l) => l.levelId),
      _editor.package.levelId,
    }.toList()..sort();

    return Card(
      margin: const EdgeInsets.all(8),
      color: parchment,
      child: ListView(
        padding: const EdgeInsets.all(10),
        shrinkWrap: true,
        children: [
          const Text(
            'Levels Catalog',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final id in levelChoices)
                ChoiceChip(
                  label: Text(id),
                  selected: id == _editor.package.levelId,
                  onSelected: (_) => _loadBundledOrCloudLevel(id),
                ),
            ],
          ),
          const Divider(height: 20),
          const Text(
            'Maze Brush Tools',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          BrushPalette(
            editor: _editor,
            onUpload: _busy ? null : () => _changeBrushImage(upload: true),
            onChoose: (path) => _changeBrushImage(path: path),
          ),
          if (_editor.activeTool == MazeBrushTool.puzzleGate ||
              _editor.activeTool == MazeBrushTool.gateLockedTile) ...[
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _editor.selectedGateId,
              decoration: const InputDecoration(
                labelText: 'Active Gate ID',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: [
                for (final id in const ['G1', 'G2', 'G3', 'G4', 'G5'])
                  DropdownMenuItem(value: id, child: Text(id)),
              ],
              onChanged: (v) {
                if (v != null) _editor.selectGateId(v);
              },
            ),
          ],
          const Divider(height: 20),
          OutlinedButton.icon(
            onPressed: _editor.clearMaze,
            icon: const Icon(Icons.layers_clear_outlined),
            label: const Text('Clear Maze Interior'),
          ),
        ],
      ),
    );
  }

  Widget _buildCenterMazeGrid() {
    final maze = _editor.package.maze;
    final images = _editor.package.metadata.visual.brushImages;
    final safeSet = maze.safeWaitingAlcoves.toSet();
    final patrolSet = maze.tigers.isEmpty
        ? const <GridCoord>{}
        : maze.tigers.first.patrolWaypoints.toSet();
    final lockedOwner = <GridCoord, String>{
      for (final g in maze.puzzleGates)
        for (final c in g.tilesToReveal) c: g.gateId,
    };

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: const Color(0xFF153126),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              '${maze.levelNameKm} • ${maze.levelNameEn} (${maze.rows}×${maze.cols})',
              style: const TextStyle(
                color: sandstoneGold,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: maze.cols / maze.rows,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: maze.cols,
                      crossAxisSpacing: 2,
                      mainAxisSpacing: 2,
                    ),
                    itemCount: maze.rows * maze.cols,
                    itemBuilder: (context, index) {
                      final r = index ~/ maze.cols;
                      final c = index % maze.cols;
                      final cell = GridCoord(r, c);
                      final token = maze.rawAsciiGrid[r][c];
                      final isWall = token == '#';
                      final isSafe = safeSet.contains(cell);
                      final isPatrol = patrolSet.contains(cell);
                      final lockGate = lockedOwner[cell];

                      final tool = switch (token) {
                        '#' => MazeBrushTool.wall,
                        'K' => MazeBrushTool.kidSpawn,
                        'T' => MazeBrushTool.tigerSpawn,
                        'E' => MazeBrushTool.elephantGoal,
                        'D' => MazeBrushTool.bonusScroll,
                        _ when token.startsWith('G') =>
                          MazeBrushTool.puzzleGate,
                        _ when lockGate != null => MazeBrushTool.gateLockedTile,
                        _ when isSafe => MazeBrushTool.safeAlcove,
                        _ when isPatrol => MazeBrushTool.tigerWaypoint,
                        _ => MazeBrushTool.openPath,
                      };
                      final badge = token.startsWith('G') ? token : lockGate;
                      return Semantics(
                        button: true,
                        label:
                            '${tool.label} ${badge ?? ""}, row ${r + 1}, column ${c + 1}',
                        child: GestureDetector(
                          key: ValueKey('grid-cell-$r-$c'),
                          onTap: () async {
                            _editor.paintCell(r, c);
                            await _runValidation(silent: true);
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: ColoredBox(
                              color: isWall
                                  ? const Color(0xFF3E3227)
                                  : const Color(0xFFEBD3A7),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  BrushPicture(
                                    isWall
                                        ? MazeBrushTool.wall
                                        : MazeBrushTool.openPath,
                                    images,
                                  ),
                                  if (!tool.terrain) ...[
                                    ColoredBox(
                                      color: isSafe
                                          ? const Color(0x8850AC69)
                                          : lockGate != null
                                          ? const Color(0x990E2119)
                                          : const Color(0x33FFFFFF),
                                    ),
                                    FractionallySizedBox(
                                      widthFactor:
                                          tool == MazeBrushTool.tigerWaypoint
                                          ? .55
                                          : .9,
                                      heightFactor: .9,
                                      child: BrushPicture(tool, images),
                                    ),
                                  ],
                                  if (isPatrol)
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: const Color(0xFFE67239),
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  if (badge != null)
                                    Align(
                                      alignment: Alignment.bottomRight,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: darkJungle,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            badge,
                                            style: const TextStyle(
                                              color: parchment,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightInspector() {
    return Card(
      margin: const EdgeInsets.all(8),
      color: parchment,
      child: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            const TabBar(
              labelPadding: EdgeInsets.symmetric(horizontal: 2),
              labelColor: darkJungle,
              tabs: [
                Tab(text: 'Properties'),
                Tab(text: 'Khmer Gates'),
                Tab(text: 'Versions'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  KeyedSubtree(
                    key: ValueKey(_editor.loadRevision),
                    child: _buildPropertiesTab(),
                  ),
                  _buildKhmerGatesTab(),
                  _buildValidationAndVersionsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPropertiesTab() {
    final pkg = _editor.package;
    final maze = pkg.maze;
    final meta = pkg.metadata;
    final tiger = maze.tigers.isNotEmpty ? maze.tigers.first : null;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextFormField(
          key: ValueKey('title-en-${pkg.levelId}-${pkg.version}'),
          initialValue: maze.levelNameEn,
          decoration: const InputDecoration(
            labelText: 'Level Name (English)',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => _editor.updateLevelSettings(titleEn: v),
        ),
        const SizedBox(height: 10),
        TextFormField(
          key: ValueKey('title-km-${pkg.levelId}-${pkg.version}'),
          initialValue: maze.levelNameKm,
          decoration: const InputDecoration(
            labelText: 'Level Name (Khmer)',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => _editor.updateLevelSettings(titleKm: v),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<PuzzleDifficulty>(
          isExpanded: true,
          initialValue: meta.difficulty,
          decoration: const InputDecoration(
            labelText: 'Difficulty Tier',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final d in PuzzleDifficulty.values)
              DropdownMenuItem(value: d, child: Text(d.name.toUpperCase())),
          ],
          onChanged: (d) {
            if (d != null) _editor.updateLevelSettings(difficulty: d);
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: meta.initialLives,
                decoration: const InputDecoration(
                  labelText: 'Lives',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (var lives = 1; lives <= 5; lives++)
                    DropdownMenuItem(
                      value: lives,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$lives'),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.favorite,
                            size: 16,
                            color: Color(0xFFAB402A),
                          ),
                        ],
                      ),
                    ),
                ],
                onChanged: (v) => _editor.updateLevelSettings(initialLives: v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: meta.visual.skin,
                decoration: const InputDecoration(
                  labelText: 'Visual Skin',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'hall', child: Text('Elephant Hall')),
                  DropdownMenuItem(value: 'lake', child: Text('Lotus Lake')),
                  DropdownMenuItem(
                    value: 'temple',
                    child: Text('Jungle Temple'),
                  ),
                  DropdownMenuItem(value: 'none', child: Text('Classic')),
                ],
                onChanged: (v) => _editor.updateLevelSettings(skin: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: meta.scoreSettings.basePointsPerGate,
                decoration: const InputDecoration(
                  labelText: 'Points / Gate',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 100, child: Text('100 pts')),
                  DropdownMenuItem(value: 150, child: Text('150 pts')),
                  DropdownMenuItem(value: 200, child: Text('200 pts')),
                ],
                onChanged: (v) =>
                    _editor.updateLevelSettings(basePointsPerGate: v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: maze.rows,
                decoration: const InputDecoration(
                  labelText: 'Grid Dimensions',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 7, child: Text('7 × 7')),
                  DropdownMenuItem(value: 9, child: Text('9 × 9')),
                  DropdownMenuItem(value: 11, child: Text('11 × 11')),
                ],
                onChanged: (v) {
                  if (v != null) _editor.resizeGrid(v, v);
                },
              ),
            ),
          ],
        ),
        if (tiger != null) ...[
          const SizedBox(height: 12),
          Text(
            'Tiger Patrol Speed: ${tiger.secondsPerTile.toStringAsFixed(2)} s/tile',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Slider(
            value: tiger.secondsPerTile.clamp(0.5, 2.0),
            min: 0.5,
            max: 2.0,
            divisions: 15,
            onChanged: (v) =>
                _editor.updateLevelSettings(tigerSecondsPerTile: v),
          ),
        ],
      ],
    );
  }

  Widget _buildKhmerGatesTab() {
    final pkg = _editor.package;
    final combinedVocab = <String, VocabularyItem>{
      for (final item in _allVocabulary) item.id: item,
      for (final item in pkg.customVocabulary) item.id: item,
    };
    final categories = <String>{
      'animals',
      'family',
      'food',
      'nature',
      'daily_life',
      ...combinedVocab.values
          .map((v) => v.category)
          .where((c) => c.trim().isNotEmpty),
    }.toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Gate Puzzle Assignments',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            TextButton.icon(
              onPressed: _promptAddCustomVocabulary,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add Khmer Word'),
            ),
          ],
        ),
        for (final assignment in pkg.gateAssignments)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gate ${assignment.gateId} (Order #${assignment.order})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<PuzzleType>(
                    isExpanded: true,
                    initialValue: assignment.puzzleType,
                    decoration: const InputDecoration(
                      labelText: 'Puzzle Mode',
                      isDense: true,
                    ),
                    items: [
                      for (final mode in PuzzleType.values)
                        DropdownMenuItem(value: mode, child: Text(mode.name)),
                    ],
                    onChanged: (mode) {
                      if (mode != null) {
                        _editor.updateGateAssignment(
                          gateId: assignment.gateId,
                          puzzleType: mode,
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: categories.contains(assignment.category)
                        ? assignment.category
                        : categories.first,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      isDense: true,
                    ),
                    items: [
                      for (final cat in categories)
                        DropdownMenuItem(value: cat, child: Text(cat)),
                    ],
                    onChanged: (cat) {
                      if (cat != null) {
                        _editor.updateGateAssignment(
                          gateId: assignment.gateId,
                          category: cat,
                        );
                      }
                    },
                  ),
                  if (assignment.puzzleType != PuzzleType.wordMatching &&
                      combinedVocab.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue:
                          combinedVocab.containsKey(
                            assignment.targetVocabularyId,
                          )
                          ? assignment.targetVocabularyId
                          : combinedVocab.keys.first,
                      decoration: const InputDecoration(
                        labelText: 'Target Khmer Vocabulary',
                        isDense: true,
                      ),
                      items: [
                        for (final v in combinedVocab.values)
                          DropdownMenuItem(
                            value: v.id,
                            child: Text(
                              '${v.khmerWord} (${v.englishMeaning})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (vocabId) {
                        if (vocabId != null) {
                          _editor.updateGateAssignment(
                            gateId: assignment.gateId,
                            targetVocabularyId: vocabId,
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        if (pkg.customVocabulary.isNotEmpty) ...[
          const Divider(),
          const Text(
            'Custom Level Vocabulary',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final item in pkg.customVocabulary)
            ListTile(
              dense: true,
              title: Text('${item.khmerWord} — ${item.englishMeaning}'),
              subtitle: Text('ID: ${item.id} • ${item.category}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _editor.removeCustomVocabularyItem(item.id),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _promptAddCustomVocabulary() async {
    final idCtrl = TextEditingController();
    final kmCtrl = TextEditingController();
    final enCtrl = TextEditingController();
    final defKmCtrl = TextEditingController();
    final sylCtrl = TextEditingController();
    final tilesCtrl = TextEditingController();
    final distCtrl = TextEditingController(text: 'ា, ោ');
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Add / Edit Khmer Vocabulary Item'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: idCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Word ID (e.g. lotus_pond)',
                    ),
                  ),
                  TextField(
                    controller: kmCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Khmer Word (e.g. ផ្កាឈូក)',
                    ),
                  ),
                  TextField(
                    controller: enCtrl,
                    decoration: const InputDecoration(
                      labelText: 'English Meaning (e.g. Lotus Flower)',
                    ),
                  ),
                  TextField(
                    controller: defKmCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Khmer Definition',
                    ),
                  ),
                  TextField(
                    controller: sylCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Syllables comma-separated (e.g. ផ្កា, ឈូក)',
                    ),
                  ),
                  TextField(
                    controller: tilesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Formation Tiles comma-separated',
                    ),
                  ),
                  TextField(
                    controller: distCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Distractor Tiles comma-separated',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      err!,
                      style: const TextStyle(color: Color(0xFFB3261E)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  List<String> splitCsv(String s) => s
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList();
                  final syllables = splitCsv(sylCtrl.text);
                  final item = VocabularyItem.fromJson({
                    'id': idCtrl.text.trim(),
                    'khmer': kmCtrl.text.trim(),
                    'english': enCtrl.text.trim(),
                    'definition_km': defKmCtrl.text.trim(),
                    'category': 'nature',
                    'difficulty': _editor.package.metadata.difficulty.name,
                    'verified_syllables': syllables.isEmpty
                        ? [kmCtrl.text.trim()]
                        : syllables,
                    'formationTiles': splitCsv(tilesCtrl.text).isEmpty
                        ? (syllables.isEmpty ? [kmCtrl.text.trim()] : syllables)
                        : splitCsv(tilesCtrl.text),
                    'distractorTiles': splitCsv(distCtrl.text),
                    'verified': true,
                  });
                  _editor.upsertCustomVocabularyItem(item);
                  Navigator.pop(ctx);
                } catch (e) {
                  setModalState(() => err = '$e');
                }
              },
              child: const Text('Save Word'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildValidationAndVersionsTab() {
    final report = _lastValidation;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'Validation Report',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        if (report == null)
          const Text('Click "Validate" to check this level.')
        else if (report.issues.isEmpty)
          const ListTile(
            dense: true,
            leading: Icon(Icons.check_circle, color: Color(0xFF1B8A5A)),
            title: Text(
              'All maze, spawn, goal, and Khmer puzzle checks passed!',
            ),
          )
        else
          for (final issue in report.issues)
            ListTile(
              dense: true,
              leading: Icon(
                issue.isError ? Icons.error : Icons.warning_amber_rounded,
                color: issue.isError
                    ? const Color(0xFFB3261E)
                    : const Color(0xFFE65100),
              ),
              title: Text(issue.code),
              subtitle: Text(issue.message),
            ),
        const Divider(height: 22),
        const Text(
          'Publication Lifecycle Controls',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _changeStatus(LevelPublicationStatus.unpublished),
              child: const Text('Unpublish'),
            ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _changeStatus(LevelPublicationStatus.archived),
              child: const Text('Archive'),
            ),
          ],
        ),
        const Divider(height: 22),
        const Text(
          'Cloud Version History',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        if (_versionHistory.isEmpty)
          const Text('No cloud versions fetched yet for this level.')
        else
          for (final snap in _versionHistory)
            ListTile(
              dense: true,
              title: Text(
                'v${snap.version} • ${snap.state.name.toUpperCase()}',
              ),
              subtitle: Text(
                '${snap.releaseNotes.isEmpty ? "No notes" : snap.releaseNotes}\nSHA: ${snap.sha256Checksum.substring(0, 12)}…',
              ),
              trailing: TextButton(
                onPressed: () => _editor.loadPackage(snap.package),
                child: const Text('Load'),
              ),
            ),
      ],
    );
  }
}
