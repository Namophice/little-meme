import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/image/share_normalizer.dart';
import 'package:little_meme/core/image/share_policy.dart';

/// 合成 [width]×[height] 的多帧 GIF，每帧纯色交替。
Uint8List _gif({
  required int width,
  required int height,
  required int frames,
  int frameDurationMs = 100,
}) {
  final first = img.Image(width: width, height: height);
  img.fill(first, color: img.ColorRgb8(255, 0, 0));
  first.frameDuration = frameDurationMs;
  for (var i = 1; i < frames; i++) {
    final frame = img.Image(width: width, height: height);
    img.fill(frame, color: img.ColorRgb8((i * 37) % 256, (i * 91) % 256, (i * 13) % 256));
    frame.frameDuration = frameDurationMs;
    first.addFrame(frame);
  }
  return img.encodeGif(first);
}

/// 合成噪点图（体积大，用来触发压缩）。
///
/// [random] 用固定种子线性同余生成真随机像素：重复图案会被 PNG 的 LZ77 压缩到
/// 很小，无法稳定越过 3 MiB 门槛。
Uint8List _noisePng(int width, int height, {bool alpha = false}) {
  final image = img.Image(width: width, height: height, numChannels: alpha ? 4 : 3);
  var state = 0x12345678;
  int next() {
    state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
    return (state >> 16) & 0xFF;
  }

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgba(x, y, next(), next(), next(), alpha ? ((x + y) % 2 == 0 ? 0 : 255) : 255);
    }
  }
  return img.encodePng(image);
}

/// 合成噪点 GIF（体积大，用来触发动图规格化）。
///
/// [sharedNoise] 为真时各帧共用同一份噪点：GIF 的 LZW 能跨帧复用，
/// 文件体积可控，但仍可按帧数触发抽帧。
Uint8List _noiseGif({
  required int width,
  required int height,
  required int frames,
  int frameDurationMs = 100,
  bool sharedNoise = false,
}) {
  final first = img.Image(width: width, height: height);
  _paintNoise(first, 0);
  first.frameDuration = frameDurationMs;
  for (var i = 1; i < frames; i++) {
    final frame = img.Image(width: width, height: height);
    _paintNoise(frame, sharedNoise ? 0 : i);
    frame.frameDuration = frameDurationMs;
    first.addFrame(frame);
  }
  return img.encodeGif(first);
}

void _paintNoise(img.Image image, int seed) {
  var state = (0x9E3779B9 ^ (seed * 2654435761)) & 0x7FFFFFFF;
  int next() {
    state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
    return (state >> 16) & 0xFF;
  }

  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      image.setPixelRgb(x, y, next(), next(), next());
    }
  }
}

MemeShape _gifShape(Uint8List bytes, {int? width, int? height}) {
  final decoded = img.decodeGif(bytes)!;
  return MemeShape(
    format: 'gif',
    isAnimated: decoded.numFrames > 1,
    width: width ?? decoded.width,
    height: height ?? decoded.height,
    byteSize: bytes.length,
  );
}

void main() {
  group('SharePolicy', () {
    test('动图阈值：1000px / 1 MiB / 200 帧 / 10 秒', () {
      expect(SharePolicy.animatedMaxEdge, 1000);
      expect(SharePolicy.animatedMaxBytes, 1024 * 1024);
      expect(SharePolicy.animatedMaxFrames, 200);
      expect(SharePolicy.animatedMaxDurationMs, 10 * 1000);
    });

    test('只有 gif 动图走动图规格化，APNG / 动态 WebP 不处理', () {
      expect(
        SharePolicy.isNormalizableAnimated(format: 'gif', isAnimated: true),
        isTrue,
      );
      expect(
        SharePolicy.isNormalizableAnimated(format: 'png', isAnimated: true),
        isFalse,
      );
      expect(
        SharePolicy.isNormalizableAnimated(format: 'webp', isAnimated: true),
        isFalse,
      );
      expect(
        SharePolicy.isNormalizableAnimated(format: 'gif', isAnimated: false),
        isFalse,
      );
    });

    test('未超规格时不需要规格化（零拷贝）', () {
      expect(
        SharePolicy.needsNormalization(
          format: 'png',
          isAnimated: false,
          width: 800,
          height: 600,
          byteSize: 300 * 1024,
        ),
        isFalse,
      );
      // 动图的帧数 / 总时长库内没有记录，一律解码后再判定是否需要编码。
      expect(
        SharePolicy.needsNormalization(
          format: 'gif',
          isAnimated: true,
          width: 480,
          height: 320,
          byteSize: 200 * 1024,
        ),
        isTrue,
      );
    });

    test('超规格时需要规格化', () {
      expect(
        SharePolicy.needsNormalization(
          format: 'gif',
          isAnimated: true,
          width: 1280,
          height: 960,
          byteSize: 200 * 1024,
        ),
        isTrue,
      );
      expect(
        SharePolicy.needsNormalization(
          format: 'gif',
          isAnimated: true,
          width: 480,
          height: 320,
          byteSize: 2 * 1024 * 1024,
        ),
        isTrue,
      );
      expect(
        SharePolicy.needsNormalization(
          format: 'png',
          isAnimated: false,
          width: 3000,
          height: 2000,
          byteSize: 100 * 1024,
        ),
        isTrue,
      );
      expect(
        SharePolicy.needsNormalization(
          format: 'jpg',
          isAnimated: false,
          width: 800,
          height: 600,
          byteSize: 4 * 1024 * 1024,
        ),
        isTrue,
      );
    });

    test('动图原文件超 20 MiB 判定为过大', () {
      expect(SharePolicy.isAnimatedSourceTooLarge(20 * 1024 * 1024), isFalse);
      expect(SharePolicy.isAnimatedSourceTooLarge(20 * 1024 * 1024 + 1), isTrue);
    });
  });

  group('动图规格化', () {
    test('超大尺寸 GIF 缩放到最长边 1000 内且仍可解码、多帧、扩展名 gif', () {
      final source = _noiseGif(width: 1600, height: 1200, frames: 6);
      expect(source.length, greaterThan(SharePolicy.animatedMaxBytes));

      final result = normalizeForShareSync(source, shape: _gifShape(source));

      expect(result.isConverted, isTrue);
      expect(result.extension, 'gif');
      final bytes = result.bytes!;
      expect(bytes.length, lessThanOrEqualTo(SharePolicy.animatedMaxBytes));
      expect(bytes.length, lessThan(source.length));

      final decoded = img.decodeGif(bytes);
      expect(decoded, isNotNull, reason: '规格化后仍可解码');
      expect(decoded!.numFrames, greaterThan(1), reason: '仍是动图');
      expect(decoded.numFrames, lessThanOrEqualTo(SharePolicy.animatedMaxFrames));
      expect(decoded.width, lessThanOrEqualTo(SharePolicy.animatedMaxEdge));
      expect(decoded.height, lessThanOrEqualTo(SharePolicy.animatedMaxEdge));
    });

    test('帧数过多时抽帧，且总时长不缩短（被跳过帧延时累加）', () {
      // 帧数 260 > 200、单帧 30 ms → 总时长 7.8 秒（≤ 10 秒）：只触发帧数
      // 抽帧，不触发时长压缩，因此总时长必须原样保留。
      final source = _gif(width: 200, height: 150, frames: 260, frameDurationMs: 30);
      expect(img.decodeGif(source)!.numFrames, 260);

      final result = normalizeForShareSync(source, shape: _gifShape(source));

      expect(result.isConverted, isTrue);
      final decoded = img.decodeGif(result.bytes!)!;
      expect(decoded.numFrames, lessThanOrEqualTo(SharePolicy.animatedMaxFrames));
      expect(decoded.numFrames, greaterThan(1));

      // 抽帧只累加延时、不改变总时长（260 × 30 ms = 7800 ms）。
      final originalTotal = _totalDuration(img.decodeGif(source)!.frames);
      expect(originalTotal, 7800);
      final resultTotal = _totalDuration(decoded.frames);
      expect(resultTotal, originalTotal, reason: '抽帧后总时长不缩短');
    });

    test('总时长超过 10 秒时按目标时长缩短', () {
      final source = _gif(width: 40, height: 30, frames: 4, frameDurationMs: 3000);
      expect(_totalDuration(img.decodeGif(source)!.frames), 12000);
      final shape = MemeShape(
        format: 'gif',
        isAnimated: true,
        width: 40,
        height: 30,
        byteSize: source.length,
      );

      // 体积 / 尺寸都达标，但总时长超 10 秒 → 仍需规格化并压缩时长。
      final result = normalizeForShareSync(source, shape: shape);

      expect(result.isConverted, isTrue);
      final decoded = img.decodeGif(result.bytes!)!;
      expect(
        _totalDuration(decoded.frames),
        lessThanOrEqualTo(SharePolicy.animatedMaxDurationMs),
      );
    });

    test('未超规格时零拷贝：返回 unchanged', () {
      final source = _gif(width: 64, height: 32, frames: 4, frameDurationMs: 100);

      final result = normalizeForShareSync(source, shape: _gifShape(source));

      expect(result.isConverted, isFalse);
      expect(result.isFailed, isFalse);
      expect(result.bytes, isNull);
    });

    test('动图原文件超过处理上限时失败并回退（reason 非空）', () {
      final source = _gif(width: 64, height: 32, frames: 4);
      final shape = MemeShape(
        format: 'gif',
        isAnimated: true,
        width: 64,
        height: 32,
        byteSize: SharePolicy.animatedSourceMaxBytes + 1,
      );

      final result = normalizeForShareSync(source, shape: shape);

      expect(result.isFailed, isTrue);
      expect(result.reason, isNotNull);
    });

    test('损坏的 GIF 返回失败而不是抛异常', () {
      final broken = Uint8List.fromList(const [0x47, 0x49, 0x46, 0x38, 0x39, 0x61]);
      final shape = MemeShape(
        format: 'gif',
        isAnimated: true,
        width: 2000,
        height: 2000,
        byteSize: 3 * 1024 * 1024,
      );

      final result = normalizeForShareSync(broken, shape: shape);

      expect(result.isFailed, isTrue);
    });

    test('标为动图但实际单帧的 GIF 输出单帧 PNG', () {
      final single = img.Image(width: 1200, height: 900);
      img.fill(single, color: img.ColorRgb8(10, 20, 30));
      final source = img.encodeGif(single);
      final shape = MemeShape(
        format: 'gif',
        isAnimated: true,
        width: 1200,
        height: 900,
        byteSize: source.length,
      );

      final result = normalizeForShareSync(source, shape: shape);

      expect(result.isConverted, isTrue);
      expect(result.extension, 'png');
      final decoded = img.decodeImage(result.bytes!)!;
      expect(decoded.numFrames, 1);
      expect(decoded.width, lessThanOrEqualTo(SharePolicy.staticTargetEdge));
    });
  });

  group('静态图压缩', () {
    test('超大静态图缩放到 1920 内并压缩体积，不透明走 JPEG', () {
      final source = _noisePng(2400, 1800);
      expect(source.length, greaterThan(SharePolicy.staticMaxBytes));

      final result = normalizeForShareSync(
        source,
        shape: MemeShape(
          format: 'png',
          isAnimated: false,
          width: 2400,
          height: 1800,
          byteSize: source.length,
        ),
      );

      expect(result.isConverted, isTrue);
      expect(result.extension, 'jpg');
      final decoded = img.decodeImage(result.bytes!)!;
      expect(decoded.width, lessThanOrEqualTo(SharePolicy.staticTargetEdge));
      expect(decoded.height, lessThanOrEqualTo(SharePolicy.staticTargetEdge));
      expect(result.bytes!.length, lessThan(source.length));
    });

    test('带透明的大图保持 PNG（JPEG 不支持透明）', () {
      final source = _noisePng(2400, 1800, alpha: true);

      final result = normalizeForShareSync(
        source,
        shape: MemeShape(
          format: 'png',
          isAnimated: false,
          width: 2400,
          height: 1800,
          byteSize: source.length,
        ),
      );

      expect(result.isConverted, isTrue);
      expect(result.extension, 'png');
      final decoded = img.decodeImage(result.bytes!)!;
      expect(decoded.numChannels, greaterThanOrEqualTo(4));
    });

    test('未超门槛的静态图零拷贝', () {
      final source = _noisePng(400, 300);

      final result = normalizeForShareSync(
        source,
        shape: MemeShape(
          format: 'png',
          isAnimated: false,
          width: 400,
          height: 300,
          byteSize: source.length,
        ),
      );

      expect(result.isConverted, isFalse);
      expect(result.isFailed, isFalse);
    });
  });

  group('其他格式', () {
    test('APNG / 动态 WebP 不处理（原图直发）', () {
      final source = _noisePng(2400, 1800);

      for (final format in const ['png', 'webp']) {
        final result = normalizeForShareSync(
          source,
          shape: MemeShape(
            format: format,
            isAnimated: true,
            width: 2400,
            height: 1800,
            byteSize: source.length,
          ),
        );
        expect(result.isConverted, isFalse, reason: '$format 动图本次不处理');
        expect(result.isFailed, isFalse);
      }
    });
  });
}

int _totalDuration(List<img.Image> frames) {
  var total = 0;
  for (final frame in frames) {
    total += frame.frameDuration <= 0 ? 100 : frame.frameDuration;
  }
  return total;
}
