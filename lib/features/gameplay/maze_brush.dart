import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Stable role names are also the keys used by downloaded level packages.
enum MazeBrushTool {
  wall('Wall'),
  openPath('Path'),
  kidSpawn('Kid'),
  tigerSpawn('Tiger'),
  tigerWaypoint('Patrol'),
  elephantGoal('Elephant'),
  safeAlcove('Safe spot'),
  puzzleGate('Gate'),
  gateLockedTile('Locked path'),
  bonusScroll('Bonus');

  const MazeBrushTool(this.label);
  final String label;
}

/// Only small, square PNGs travel with a level, never a device file path.
class BrushImage {
  BrushImage._(this.bytes);

  static const side = 88;
  static const maxBytes = 34 * 1024;
  final Uint8List bytes;
  late final String encoded = base64Encode(bytes);

  factory BrushImage.fromPng(Uint8List bytes) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    final data = ByteData.sublistView(bytes);
    if (bytes.length < 33 ||
        bytes.length > maxBytes ||
        !signature.asMap().entries.every((e) => bytes[e.key] == e.value) ||
        data.getUint32(12) != 0x49484452 ||
        data.getUint32(16) != side ||
        data.getUint32(20) != side) {
      throw const FormatException('Invalid brush PNG size or header.');
    }
    return BrushImage._(bytes.asUnmodifiableView());
  }

  static Map<MazeBrushTool, BrushImage> parse(Object? json) {
    if (json == null) return const {};
    if (json is! Map || json.length > MazeBrushTool.values.length) {
      throw const FormatException('Invalid brush image collection.');
    }
    final result = <MazeBrushTool, BrushImage>{};
    for (final entry in json.entries) {
      final tool = MazeBrushTool.values.asNameMap()[entry.key];
      final value = entry.value;
      if (tool == null ||
          value is! String ||
          value.length > (maxBytes + 2) ~/ 3 * 4) {
        throw const FormatException('Invalid brush image entry.');
      }
      result[tool] = BrushImage.fromPng(base64Decode(value));
    }
    return Map.unmodifiable(result);
  }

  Future<ui.Image> decode() async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
}
