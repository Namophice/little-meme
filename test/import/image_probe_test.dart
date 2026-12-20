import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/image/image_probe.dart';

List<int> _be32(int value) =>
    [(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];

/// PNG CRC32（IHDR 分块会被解码器校验，需计算真实校验和）。
int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

/// 构造声明尺寸为 [width]×[height] 的 PNG 文件头（IHDR + IEND，
/// 无像素数据，仅用于探测测试）。
Uint8List _pngHeader(int width, int height) {
  final ihdrData = [..._be32(width), ..._be32(height), 8, 2, 0, 0, 0];
  final builder = BytesBuilder();
  builder.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  builder.add(_be32(ihdrData.length));
  builder.add(ascii.encode('IHDR'));
  builder.add(ihdrData);
  builder.add(_be32(_crc32([...ascii.encode('IHDR'), ...ihdrData])));
  builder.add(_be32(0));
  builder.add(ascii.encode('IEND'));
  builder.add(_be32(_crc32(ascii.encode('IEND'))));
  return builder.toBytes();
}

Uint8List _png(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(255, 128, 0));
  return img.encodePng(image);
}

Uint8List _gif({required int frameCount}) {
  final image = img.Image(width: 16, height: 8);
  img.fill(image, color: img.ColorRgb8(255, 0, 0));
  for (var i = 1; i < frameCount; i++) {
    final frame = img.Image(width: 16, height: 8);
    img.fill(frame, color: img.ColorRgb8(0, 0, 255));
    image.addFrame(frame);
  }
  return img.encodeGif(image);
}

void main() {
  test('探测 PNG 尺寸与帧数', () {
    final result = probeSync(_png(16, 8));
    expect(result?.width, 16);
    expect(result?.height, 8);
    expect(result?.frameCount, 1);
    expect(result?.isAnimated, isFalse);
  });

  test('探测两帧 GIF 标记为动图', () {
    final result = probeSync(_gif(frameCount: 2));
    expect(result?.width, 16);
    expect(result?.height, 8);
    expect(result?.frameCount, 2);
    expect(result?.isAnimated, isTrue);
  });

  test('探测单帧 GIF', () {
    final result = probeSync(_gif(frameCount: 1));
    expect(result?.frameCount, 1);
    expect(result?.isAnimated, isFalse);
  });

  test('探测 JPEG 尺寸', () {
    final image = img.Image(width: 20, height: 10);
    img.fill(image, color: img.ColorRgb8(0, 255, 0));
    final result = probeSync(img.encodeJpg(image, quality: 90));
    expect(result?.width, 20);
    expect(result?.height, 10);
    expect(result?.frameCount, 1);
  });

  test('损坏数据返回 null', () {
    expect(probeSync(Uint8List.fromList(const [0, 1, 2, 3, 4, 5])), isNull);
  });

  test('只有文件头的截断 PNG 返回 null', () {
    expect(probeSync(_pngHeader(16, 8)), isNull);
  });

  test('超大分辨率抛 ImageTooLargeException', () {
    // 10000 × 10000 = 100 MP，超过 32 MP 上限；
    // 且在 image 包自带的 256 MP 上限之内，能走到本项目检查。
    expect(
      () => probeSync(_pngHeader(10000, 10000)),
      throwsA(isA<ImageTooLargeException>()),
    );
  });
}
