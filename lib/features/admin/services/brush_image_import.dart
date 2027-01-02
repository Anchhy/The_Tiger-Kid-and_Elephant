import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

import '../../gameplay/maze_brush.dart';

const _maxSourceBytes = 5 * 1024 * 1024;

Future<BrushImage?> pickBrushImage(MazeBrushTool tool) async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Images',
        extensions: ['png', 'jpg', 'jpeg', 'webp'],
        mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
        uniformTypeIdentifiers: [
          'public.png',
          'public.jpeg',
          'org.webmproject.webp',
        ],
      ),
    ],
  );
  if (file == null) return null;
  if (await file.length() > _maxSourceBytes) {
    throw const FormatException('Choose an image up to 5 MB.');
  }
  return prepareBrushImage(await file.readAsBytes(), tool);
}

/// Fit actors inside a transparent square. Fill terrain edge to edge.
Future<BrushImage> prepareBrushImage(
  Uint8List source,
  MazeBrushTool tool,
) async {
  if (source.length > _maxSourceBytes) {
    throw const FormatException('Choose an image up to 5 MB.');
  }
  final header = ByteData.sublistView(source);
  if (source.length < 12 ||
      !(header.getUint32(0) == 0x89504e47 ||
          header.getUint16(0) == 0xffd8 ||
          (header.getUint32(0) == 0x52494646 &&
              header.getUint32(8) == 0x57454250))) {
    throw const FormatException('Choose a PNG, JPEG or WebP image.');
  }

  // Let Flutter query the intrinsic dimensions. ImageDescriptor.width and
  // height are unavailable for encoded images on Flutter Web.
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(source),
    getTargetSize: (width, height) {
      if (width * height > 16000000) {
        throw const FormatException('Choose an image up to 16 megapixels.');
      }
      const limit = BrushImage.side * 2;
      if (width > limit && width >= height) {
        return const ui.TargetImageSize(width: limit);
      }
      if (height > limit) return const ui.TargetImageSize(height: limit);
      return const ui.TargetImageSize();
    },
  );
  try {
    final frame = await codec.getNextFrame();
    try {
      return await _squarePng(frame.image, tool);
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<BrushImage> _squarePng(ui.Image image, MazeBrushTool tool) async {
  const side = BrushImage.side;
  final size = ui.Size(image.width.toDouble(), image.height.toDouble());
  final terrain = tool == MazeBrushTool.wall || tool == MazeBrushTool.openPath;
  final scale = side / (terrain ? size.shortestSide : size.longestSide);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final destination = ui.Rect.fromCenter(
    center: const ui.Offset(side / 2, side / 2),
    width: size.width * scale,
    height: size.height * scale,
  );
  canvas.drawImageRect(
    image,
    ui.Offset.zero & size,
    destination,
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  try {
    final square = await picture.toImage(side, side);
    try {
      final data = await square.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw const FormatException('Could not convert this image.');
      }
      return BrushImage.fromPng(Uint8List.sublistView(data));
    } finally {
      square.dispose();
    }
  } finally {
    picture.dispose();
  }
}
