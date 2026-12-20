import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/hashing/image_format_sniffer.dart';

Uint8List _bytes(List<int> data) => Uint8List.fromList(data);

List<int> _be32(int value) =>
    [(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];

/// 构造 PNG 文件头（可选在 IHDR 后追加分块），仅用于嗅探测试。
Uint8List _pngHeader({bool withAcTl = false}) {
  final builder = BytesBuilder();
  builder.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  builder.add(_be32(13));
  builder.add(ascii.encode('IHDR'));
  builder.add([..._be32(16), ..._be32(8), 8, 2, 0, 0, 0]);
  builder.add(const [0, 0, 0, 0]); // 伪 CRC
  if (withAcTl) {
    builder.add(_be32(0));
    builder.add(ascii.encode('acTL'));
    builder.add(const [0, 0, 0, 0]);
  }
  return builder.toBytes();
}

/// 构造 WebP（RIFF）文件头，分块类型由 [chunkType] 指定。
Uint8List _webpHeader(String chunkType) {
  final builder = BytesBuilder();
  builder.add(ascii.encode('RIFF'));
  builder.add(const [0, 0, 0, 0]); // 伪尺寸
  builder.add(ascii.encode('WEBP'));
  builder.add(ascii.encode(chunkType));
  builder.add(_be32(10));
  builder.add(List.filled(10, 0)); // 分块数据
  return builder.toBytes();
}

void main() {
  test('识别 PNG 签名', () {
    final signature = sniffImageHeader(_pngHeader());
    expect(signature?.format, ImageFormat.png);
    expect(signature?.mayBeAnimated, isFalse);
  });

  test('PNG 含 acTL 分块标记为可能动图', () {
    final signature = sniffImageHeader(_pngHeader(withAcTl: true));
    expect(signature?.format, ImageFormat.png);
    expect(signature?.mayBeAnimated, isTrue);
  });

  test('识别 JPEG 签名', () {
    final signature = sniffImageHeader(_bytes([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]));
    expect(signature?.format, ImageFormat.jpg);
    expect(signature?.mayBeAnimated, isFalse);
  });

  test('识别 GIF87a 与 GIF89a', () {
    final gif87 = sniffImageHeader(
      _bytes(ascii.encode('GIF87a').followedBy(const [0, 0]).toList()),
    );
    expect(gif87?.format, ImageFormat.gif);
    expect(gif87?.mayBeAnimated, isTrue);

    final gif89 = sniffImageHeader(
      _bytes(ascii.encode('GIF89a').followedBy(const [0, 0]).toList()),
    );
    expect(gif89?.format, ImageFormat.gif);
    expect(gif89?.mayBeAnimated, isTrue);
  });

  test('识别静态 WebP（VP8 分块）', () {
    final signature = sniffImageHeader(_webpHeader('VP8 '));
    expect(signature?.format, ImageFormat.webp);
    expect(signature?.mayBeAnimated, isFalse);
  });

  test('WebP 含 ANIM 分块标记为可能动图', () {
    final signature = sniffImageHeader(_webpHeader('ANIM'));
    expect(signature?.format, ImageFormat.webp);
    expect(signature?.mayBeAnimated, isTrue);
  });

  test('无法识别的数据返回 null', () {
    expect(sniffImageHeader(_bytes(ascii.encode('not an image at all'))), isNull);
  });

  test('过短的头部返回 null', () {
    expect(sniffImageHeader(_bytes([0x89, 0x50])), isNull);
  });

  test('格式到扩展名的映射', () {
    expect(fileExtensionFor(ImageFormat.png), 'png');
    expect(fileExtensionFor(ImageFormat.jpg), 'jpg');
    expect(fileExtensionFor(ImageFormat.webp), 'webp');
    expect(fileExtensionFor(ImageFormat.gif), 'gif');
  });
}
