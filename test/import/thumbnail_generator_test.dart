import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/image/thumbnail_generator.dart';

Uint8List _png(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(255, 128, 0));
  return img.encodePng(image);
}

Uint8List _animatedGif() {
  final image = img.Image(width: 16, height: 8);
  img.fill(image, color: img.ColorRgb8(255, 0, 0));
  final frame = img.Image(width: 16, height: 8);
  img.fill(frame, color: img.ColorRgb8(0, 0, 255));
  image.addFrame(frame);
  return img.encodeGif(image);
}

void main() {
  test('大图缩放到最长边 320 以内并编码为 WebP', () {
    final result = generateThumbnailSync(_png(640, 480));
    expect(result.extension, 'webp');
    expect(result.bytes, isNotEmpty);

    final decoded = img.decodeImage(result.bytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, 320);
    expect(decoded.height, 240);
  });

  test('小图不放大', () {
    final result = generateThumbnailSync(_png(100, 80));
    final decoded = img.decodeImage(result.bytes);
    expect(decoded?.width, 100);
    expect(decoded?.height, 80);
  });

  test('动图只取第一帧（输出为单帧）', () {
    final result = generateThumbnailSync(_animatedGif());
    final decoded = img.decodeImage(result.bytes);
    expect(decoded, isNotNull);
    expect(decoded!.numFrames, 1);
    expect(decoded.width, 16);
    expect(decoded.height, 8);
  });

  test('不可解码的数据抛 FormatException', () {
    expect(
      () => generateThumbnailSync(Uint8List.fromList(const [0, 1, 2, 3])),
      throwsFormatException,
    );
  });

  test('自定义 maxEdge 生效', () {
    final result = generateThumbnailSync(_png(100, 100), maxEdge: 40);
    final decoded = img.decodeImage(result.bytes);
    expect(decoded?.width, 40);
    expect(decoded?.height, 40);
  });
}
