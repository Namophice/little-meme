import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 单张图片的大小上限（REQ-IM-06），超过即拒收。
const int maxImageBytes = 100 * 1024 * 1024; // 100 MB

/// 单张图片的像素上限（宽 × 高），超过即拒收。
const int maxImagePixels = 32 * 1000 * 1000; // 32 MP

/// 图片超出上限（大文件或超大分辨率），导入时记为失败。
class ImageTooLargeException implements Exception {
  const ImageTooLargeException(this.message);

  final String message;

  @override
  String toString() => 'ImageTooLargeException: $message';
}

/// 解码探测结果（T-IM-03）。
class ImageProbeResult {
  const ImageProbeResult({
    required this.width,
    required this.height,
    required this.frameCount,
  });

  final int width;
  final int height;
  final int frameCount;

  bool get isAnimated => frameCount > 1;
}

/// 在后台 isolate 中探测图片尺寸与帧数，避免阻塞 UI 线程。
///
/// 返回 null 表示数据不是可解码的图片；超出上限抛
/// [ImageTooLargeException]。
Future<ImageProbeResult?> probe(File file) async {
  final bytes = await file.readAsBytes();
  return Isolate.run(() => probeSync(bytes));
}

/// 同步探测；公开以便单元测试。
ImageProbeResult? probeSync(Uint8List bytes) {
  if (bytes.length > maxImageBytes) {
    throw const ImageTooLargeException('图片超过 100 MB 上限');
  }
  final decoder = img.findDecoderForData(bytes);
  if (decoder == null) {
    return null;
  }
  final img.DecodeInfo? info;
  try {
    info = decoder.startDecode(bytes);
  } on img.ImageException {
    // 头部解析失败（截断 / 损坏，或超过 image 包内部的 256 MP 硬上限）。
    return null;
  }
  if (info == null || info.width <= 0 || info.height <= 0) {
    return null;
  }
  if (info.width * info.height > maxImagePixels) {
    throw ImageTooLargeException(
      '图片分辨率 ${info.width}×${info.height} 超过 32 MP 上限',
    );
  }
  // 可解码性以实际解码首帧为准（设计 §5.2）；只有头部的截断文件在这里拦截。
  final img.Image? frame;
  try {
    frame = decoder.decodeFrame(0);
  } on img.ImageException {
    return null;
  }
  if (frame == null) {
    return null;
  }
  return ImageProbeResult(
    width: info.width,
    height: info.height,
    frameCount: info.numFrames,
  );
}
