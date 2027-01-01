import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/image/share_normalizer.dart';
import 'package:little_meme/core/image/share_policy.dart';

/// Issue #40 回归：移动端分享 GIF 到聊天软件后实际发送的是静图。
///
/// 根因：`image` 包 4.13.1 的 `GifDecoder._decodeImage` 在帧子矩形超出逻辑屏幕
/// （`x + w > 逻辑宽 || y + h > 逻辑高`）时返回 null，`_decode` 随即 `break`，
/// 只保留已解出的帧。真实站点（如斗图啦）的 GIF 常见这种「帧子矩形超出逻辑
/// 屏幕」的写法，于是 `img.decodeGif(source)` 对一个真正的多帧 GIF 也只返回
/// 1 帧，`_normalizeGif` 旧代码据此判定「标为动图但实际单帧」，走静态分支把它
/// 编码成单帧 PNG —— 分享出去就是静图。
///
/// 这里手工构造该形态的 GIF 作为回归样本：逻辑屏幕尺寸与每帧子矩形可独立指定。
Uint8List _manualGif({
  required int screenWidth,
  required int screenHeight,
  required List<({int x, int y, int w, int h, int delayCs})> frames,
}) {
  final out = BytesBuilder();
  out.add('GIF89a'.codeUnits);
  // 逻辑屏幕描述符：宽、高、打包字段（有全局色表、2 色）、背景色、宽高比。
  out.add(_u16(screenWidth));
  out.add(_u16(screenHeight));
  out.add([0x80, 0x00, 0x00]);
  // 全局色表：黑 / 白。
  out.add([0, 0, 0, 255, 255, 255]);
  // NETSCAPE2.0 循环扩展。
  out.add([0x21, 0xFF, 0x0B, ...'NETSCAPE2.0'.codeUnits, 0x03, 0x01, 0x00, 0x00, 0x00]);
  for (final frame in frames) {
    // 图形控制扩展：指定延时，无透明。
    out.add([0x21, 0xF9, 0x04, 0x00]);
    out.add(_u16(frame.delayCs));
    out.add([0x00, 0x00]);
    // 图像描述符。
    out.add([0x2C]);
    out.add(_u16(frame.x));
    out.add(_u16(frame.y));
    out.add(_u16(frame.w));
    out.add(_u16(frame.h));
    out.add([0x00]);
    // 最小 LZW 数据块（2 色、clear/eof 码），足够被 startDecode 识别为帧。
    out.add([0x02, 0x02, 0x44, 0x01, 0x00]);
  }
  out.add([0x3B]);
  return out.toBytes();
}

Uint8List _u16(int value) => Uint8List.fromList([value & 0xFF, (value >> 8) & 0xFF]);

/// 帧子矩形超出逻辑屏幕的三帧 GIF：`startDecode` 报 3 帧，`decodeGif` 只解出 1 帧。
Uint8List _overflowingGif({int screenWidth = 10, int screenHeight = 10}) {
  return _manualGif(
    screenWidth: screenWidth,
    screenHeight: screenHeight,
    frames: [
      (x: 0, y: 0, w: screenWidth, h: screenHeight, delayCs: 10),
      (x: screenWidth - 2, y: 0, w: 8, h: 8, delayCs: 10),
      (x: 0, y: 0, w: screenWidth, h: screenHeight, delayCs: 10),
    ],
  );
}

void main() {
  group('#40 根因复现：decodeGif 对超屏 GIF 少帧，startDecode 正确', () {
    test('帧子矩形超出逻辑屏幕时，startDecode 报多帧而 decodeGif 只有 1 帧', () {
      final source = _overflowingGif();
      expect(
        img.GifDecoder().startDecode(source)!.numFrames,
        3,
        reason: '图像描述符解析出的真实帧数',
      );
      expect(
        img.decodeGif(source)!.numFrames,
        1,
        reason: 'image 包在此形态下提前 break，只解出首帧',
      );
    });

    test('同一文件经 image_probe 判定为动图（库内 isAnimated 为 true）', () {
      final source = _overflowingGif();
      final info = img.GifDecoder().startDecode(source)!;
      expect(info.numFrames > 1, isTrue);
    });
  });

  group('#40 回归：多帧 GIF 绝不能被规格化成静态 PNG / JPG', () {
    test('超屏多帧 GIF 已达标 → 零拷贝 unchanged（分享原图，仍是动图）', () {
      final source = _overflowingGif();
      final shape = MemeShape(
        format: 'gif',
        isAnimated: true,
        width: 10,
        height: 10,
        byteSize: source.length,
      );

      final result = normalizeForShareSync(source, shape: shape);

      expect(result.isConverted, isFalse, reason: '不得转成静态图');
      expect(result.isFailed, isFalse);
      expect(result.bytes, isNull);
    });

    test('超屏多帧 GIF 超规格 → 失败回退原图，而不是产出静态 PNG', () {
      // 逻辑屏幕 2000x2000 超过 1000 px 目标边 → 需要规格化，但帧解不全。
      final source = _overflowingGif(screenWidth: 2000, screenHeight: 2000);
      final shape = MemeShape(
        format: 'gif',
        isAnimated: true,
        width: 2000,
        height: 2000,
        byteSize: source.length,
      );

      final result = normalizeForShareSync(source, shape: shape);

      expect(result.isConverted, isFalse, reason: '绝不能产出静态图');
      expect(result.isFailed, isTrue, reason: '回退原图（原图仍是动图）并提示');
      expect(result.bytes, isNull);
      expect(result.reason, isNotNull);
    });

    test('库内误标为非动图的超屏 GIF，超静态门槛时也不转静态图', () {
      // 旧代码路径：format=gif / isAnimated=false → 走静态压缩 → 产出 PNG/JPG。
      final source = _overflowingGif(screenWidth: 2000, screenHeight: 2000);
      final shape = MemeShape(
        format: 'gif',
        isAnimated: false,
        width: 2000,
        height: 2000,
        byteSize: source.length,
      );

      final result = normalizeForShareSync(source, shape: shape);

      expect(result.isConverted, isFalse, reason: '内容为 GIF 多帧，不得走静态分支');
      expect(result.isFailed, isTrue);
      expect(result.bytes, isNull);
    });

    test('库内误标为非动图的小尺寸超屏 GIF → 零拷贝原图', () {
      final source = _overflowingGif();
      final shape = MemeShape(
        format: 'gif',
        isAnimated: false,
        width: 10,
        height: 10,
        byteSize: source.length,
      );

      final result = normalizeForShareSync(source, shape: shape);

      expect(result.isConverted, isFalse);
      expect(result.isFailed, isFalse);
    });

    test('普通多帧 GIF 规格化产物仍是多帧 GIF（帧数 > 1、扩展名 gif）', () {
      final first = img.Image(width: 1600, height: 1200);
      var state = 0x9E3779B9;
      int next() {
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
        return (state >> 16) & 0xFF;
      }

      void paint(img.Image image) {
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            image.setPixelRgb(x, y, next(), next(), next());
          }
        }
      }

      paint(first);
      for (var i = 1; i < 5; i++) {
        final frame = img.Image(width: 1600, height: 1200);
        paint(frame);
        first.addFrame(frame);
      }
      final source = img.encodeGif(first);
      expect(source.length, greaterThan(SharePolicy.animatedMaxBytes));

      final result = normalizeForShareSync(
        source,
        shape: MemeShape(
          format: 'gif',
          isAnimated: true,
          width: 1600,
          height: 1200,
          byteSize: source.length,
        ),
      );

      expect(result.isConverted, isTrue);
      expect(result.extension, 'gif', reason: '产物必须是 GIF，不能是 PNG');
      final decoded = img.decodeGif(result.bytes!);
      expect(decoded, isNotNull);
      expect(decoded!.numFrames, greaterThan(1), reason: '产物仍是动图');
    });
  });

  group('#40 回归：真正的单帧 GIF 行为不变', () {
    test('标为动图但实际单帧 → 仍转单帧 PNG（既有语义）', () {
      final single = img.Image(width: 1200, height: 900);
      img.fill(single, color: img.ColorRgb8(10, 20, 30));
      final source = img.encodeGif(single);

      final result = normalizeForShareSync(
        source,
        shape: MemeShape(
          format: 'gif',
          isAnimated: true,
          width: 1200,
          height: 900,
          byteSize: source.length,
        ),
      );

      expect(result.isConverted, isTrue);
      expect(result.extension, 'png');
      expect(img.decodeImage(result.bytes!)!.numFrames, 1);
    });

    test('标为静态且未超门槛的单帧 GIF → 零拷贝（不被无谓转码）', () {
      final single = img.Image(width: 64, height: 32);
      img.fill(single, color: img.ColorRgb8(10, 20, 30));
      final source = img.encodeGif(single);

      final result = normalizeForShareSync(
        source,
        shape: MemeShape(
          format: 'gif',
          isAnimated: false,
          width: 64,
          height: 32,
          byteSize: source.length,
        ),
      );

      expect(result.isConverted, isFalse);
      expect(result.isFailed, isFalse);
    });

    test('非 GIF 内容但库内标为 gif 动图 → 解码失败并回退（不抛异常）', () {
      final png = img.encodePng(img.Image(width: 8, height: 8));
      final result = normalizeForShareSync(
        png,
        shape: MemeShape(
          format: 'gif',
          isAnimated: true,
          width: 2000,
          height: 2000,
          byteSize: png.length,
        ),
      );

      expect(result.isConverted, isFalse);
      expect(result.isFailed, isTrue);
    });
  });
}
