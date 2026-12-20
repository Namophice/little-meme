import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 缩略图最长边像素（T-IM-05）。
const int _defaultMaxEdge = 320;

/// 缩略图编码结果。
class ThumbnailBytes {
  const ThumbnailBytes({required this.bytes, required this.extension});

  final Uint8List bytes;

  /// 不含点，如 `webp` / `jpg`。
  final String extension;
}

/// 在后台 isolate 中生成缩略图：动图取第一帧、修正 EXIF 方向、
/// 等比缩放到 [maxEdge] 以内，优先 WebP 有损编码。
Future<ThumbnailBytes> generateThumbnail(
  File file, {
  int maxEdge = _defaultMaxEdge,
}) async {
  final bytes = await file.readAsBytes();
  return Isolate.run(() => generateThumbnailSync(bytes, maxEdge: maxEdge));
}

/// 同步版本；公开以便单元测试。
ThumbnailBytes generateThumbnailSync(
  Uint8List source, {
  int maxEdge = _defaultMaxEdge,
}) {
  final decoded = img.decodeImage(source);
  if (decoded == null) {
    throw const FormatException('无法解码图片');
  }
  final oriented = img.bakeOrientation(decoded);

  final longest = oriented.width > oriented.height
      ? oriented.width
      : oriented.height;
  final img.Image resized;
  if (longest > maxEdge) {
    final scale = maxEdge / longest;
    resized = img.copyResize(
      oriented,
      width: (oriented.width * scale).round(),
      height: (oriented.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  } else {
    resized = oriented;
  }

  try {
    // image 4.13.1 的 WebP 默认 lossless，会静默忽略 quality（D-P06）；
    // 必须显式 lossless: false。singleFrame 防动图多帧落盘。
    final encoded = img.encodeWebP(
      resized,
      lossless: false,
      quality: 80,
      singleFrame: true,
    );
    return ThumbnailBytes(bytes: encoded, extension: 'webp');
  } catch (_) {
    // WebP 编码失败（如调色板格式）回退 JPEG。
    final encoded = img.encodeJpg(resized, quality: 85);
    return ThumbnailBytes(bytes: encoded, extension: 'jpg');
  }
}
