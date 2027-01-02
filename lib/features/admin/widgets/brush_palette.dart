import 'package:material_ui/material_ui.dart';

import '../../../ui/game_theme.dart';
import '../state/admin_editor_state.dart';

extension BrushArtwork on MazeBrushTool {
  List<String> get choices => switch (this) {
    MazeBrushTool.wall => [
      'maze/stone',
      'maze/roots',
      'maze/moss',
      'maze/water',
    ],
    MazeBrushTool.openPath => [
      'maze/sand',
      'maze/plank',
      'maze/limestone',
      'maze/pad',
    ],
    MazeBrushTool.kidSpawn => [
      'maze/kid_map',
      'maze/kid_happy',
      'characters/kid_idle_map',
    ],
    MazeBrushTool.tigerSpawn => [
      'maze/tiger_idle',
      'maze/tiger_step',
      'characters/tiger_walk_1',
    ],
    MazeBrushTool.tigerWaypoint => [
      'icons/game_icons/compass',
      'icons/icon_tiger_threat',
    ],
    MazeBrushTool.elephantGoal => [
      'maze/elephant_idle',
      'maze/elephant_happy',
      'characters/elephant_walk_1',
    ],
    MazeBrushTool.safeAlcove => ['maze/lotus', 'maze/lilies', 'icons/heart'],
    MazeBrushTool.puzzleGate => [
      'maze/gate_jade',
      'levels/level_stele_checkpoint',
      'icons/icon_checkpoint_stele',
    ],
    MazeBrushTool.gateLockedTile => [
      'levels/level_gate_locked',
      'icons/game_icons/padlock',
    ],
    MazeBrushTool.bonusScroll => [
      'maze/scroll',
      'icons/star',
      'icons/icon_angkor_coin',
    ],
  };

  bool get terrain =>
      this == MazeBrushTool.wall || this == MazeBrushTool.openPath;

  static String path(String name) => name.startsWith('icons/game_icons/')
      ? 'assets/$name.png'
      : 'assets/images/$name.png';
}

class BrushPicture extends StatelessWidget {
  const BrushPicture(this.tool, this.images, {super.key});

  final MazeBrushTool tool;
  final Map<MazeBrushTool, BrushImage> images;

  @override
  Widget build(BuildContext context) {
    final custom = images[tool];
    return Image(
      image: custom == null
          ? AssetImage(BrushArtwork.path(tool.choices.first))
          : MemoryImage(custom.bytes),
      fit: tool.terrain ? BoxFit.cover : BoxFit.contain,
      excludeFromSemantics: true,
      gaplessPlayback: true,
    );
  }
}

class BrushPalette extends StatelessWidget {
  const BrushPalette({
    super.key,
    required this.editor,
    required this.onUpload,
    required this.onChoose,
  });
  final AdminEditorController editor;
  final VoidCallback? onUpload;
  final ValueChanged<String?> onChoose;

  @override
  Widget build(BuildContext context) {
    final tool = editor.activeTool;
    final images = editor.package.metadata.visual.brushImages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const ValueKey('upload-brush'),
          onPressed: onUpload,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text('Upload ${tool.label.toLowerCase()} image'),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) {
            final columns = (box.maxWidth / 98).floor().clamp(1, 5);
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in MazeBrushTool.values)
                  SizedBox(
                    width: (box.maxWidth - (columns - 1) * 6) / columns,
                    child: Semantics(
                      button: true,
                      selected: item == tool,
                      child: Material(
                        color: item == tool
                            ? jungleGreen
                            : const Color(0xFFF4E8CF),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: item == tool
                                ? jungleGreen
                                : const Color(0xFFD8C6A6),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: ValueKey('brush-${item.name}'),
                          onTap: () => editor.selectTool(item),
                          child: Stack(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Center(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: SizedBox.square(
                                          dimension: 40,
                                          child: BrushPicture(item, images),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.label,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: item == tool
                                            ? parchment
                                            : darkJungle,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (item == tool)
                                const Positioned(
                                  right: 4,
                                  top: 4,
                                  child: Icon(
                                    Icons.check_circle,
                                    color: sandstoneGold,
                                    size: 16,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          '${tool.label} image',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [
            for (final name in tool.choices)
              Tooltip(
                message: name == tool.choices.first
                    ? 'Restore default'
                    : name.split('/').last.replaceAll('_', ' '),
                child: IconButton.outlined(
                  key: ValueKey('art-$name'),
                  onPressed: onUpload == null
                      ? null
                      : () => onChoose(
                          name == tool.choices.first
                              ? null
                              : BrushArtwork.path(name),
                        ),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.all(4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: Image.asset(
                    BrushArtwork.path(name),
                    width: 37,
                    height: 37,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'PNG, JPG or WebP · Up to 5 MB',
          style: TextStyle(fontSize: 11),
        ),
        Text(
          'Applies to all ${tool.label.toLowerCase()} tiles in this level.',
          style: const TextStyle(fontSize: 12),
        ),
        if (images.containsKey(tool))
          TextButton.icon(
            key: const ValueKey('reset-brush'),
            onPressed: onUpload == null ? null : () => onChoose(null),
            icon: const Icon(Icons.restore),
            label: const Text('Restore default'),
          ),
      ],
    );
  }
}
