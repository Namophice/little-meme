import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/platform/super_clipboard_writer.dart';
import 'package:super_clipboard/super_clipboard.dart';

List<int> _be32(int value) =>
    [(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];

/// 生成一张真实可解码的 PNG 字节。
Uint8List _validPng() {
  final image = img.Image(width: 4, height: 4);
  img.fill(image, color: img.ColorRgb8(10, 20, 30));
  return img.encodePng(image);
}

/// 在 PNG 的 IHDR 分块后插入一个 `acTL` 分块，模拟 APNG（仍以 PNG 格式识别）。
Uint8List _apngLike(Uint8List png) {
  // PNG 结构：8 字节签名 + IHDR（长度 13 + 'IHDR' + 数据 13 + CRC 4）。
  const ihdrLength = 8 + 4 + 4 + 13 + 4;
  final acTl = BytesBuilder()
    ..add(_be32(4)) // 4 字节数据（num_frames=1, num_plays=0）
    ..add(ascii.encode('acTL'))
    ..add(const [0, 0, 0, 1, 0, 0, 0, 0])
    ..add(const [0, 0, 0, 0]);
  final builder = BytesBuilder()
    ..add(png.sublist(0, ihdrLength))
    ..add(acTl.toBytes())
    ..add(png.sublist(ihdrLength));
  return builder.toBytes();
}

void main() {
  test('有效 PNG 的主副本与输入逐字节一致', () async {
    final bytes = _validPng();
    final renditions = await buildImageRenditions(bytes);

    expect(renditions, isNotEmpty);
    expect(renditions.first.format, Formats.png);
    expect(renditions.first.bytes, bytes);
  });

  test('APNG（含 acTL）的主副本与输入逐字节一致', () async {
    final bytes = _apngLike(_validPng());
    final renditions = await buildImageRenditions(bytes);

    expect(renditions, isNotEmpty);
    expect(renditions.first.format, Formats.png);
    expect(renditions.first.bytes, bytes);
  });

  test('无法识别的内容抛 FormatException', () async {
    final bytes = Uint8List.fromList(utf8.encode('this is not an image'));

    await expectLater(
      buildImageRenditions(bytes),
      throwsA(isA<FormatException>()),
    );
  });
}
