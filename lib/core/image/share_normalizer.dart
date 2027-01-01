import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'share_policy.dart';

/// 分享前规格化结果。
///
/// [bytes] 非空表示已生成新文件字节；为空表示原图即可直接分享（零拷贝）。
class ShareNormalized {
  const ShareNormalized.unchanged() : bytes = null, extension = null, reason = null;

  const ShareNormalized.converted({required Uint8List this.bytes, required this.extension})
    : reason = null;

  const ShareNormalized.failed(this.reason) : bytes = null, extension = null;

  /// 规格化后的文件字节；null = 无需规格化，分享原图。
  final Uint8List? bytes;

  /// 规格化后文件的扩展名（不含点，如 `gif` / `jpg` / `png`）。
  final String? extension;

  /// 规格化失败原因（仅记日志，UI 只给统一提示）；null = 未失败。
  final String? reason;

  bool get isConverted => bytes != null;

  bool get isFailed => reason != null;
}

/// 库内记录的图片形态，作为判定是否需要规格化的依据。
class MemeShape {
  const MemeShape({
    required this.format,
    required this.isAnimated,
    required this.width,
    required this.height,
    required this.byteSize,
  });

  /// 数据库内的格式值：`png | jpg | webp | gif`。
  final String format;

  final bool isAnimated;

  final int width;

  final int height;

  final int byteSize;
}

/// 在后台 isolate 中把图片压进聊天软件的可动 / 可发送规格（Issue #40 / #41）。
///
/// 输入源文件字节与 [MemeShape]（库内记录的宽高 / 体积 / 格式），输出：
/// - 原图已满足规格 → [ShareNormalized.unchanged]，调用方直接分享原图；
/// - 需要规格化 → [ShareNormalized.converted]，调用方写临时副本后分享；
/// - 解码失败 / 无法压进规格 → [ShareNormalized.failed]，调用方回退原图并提示。
Future<ShareNormalized> normalizeForShare(Uint8List source, {required MemeShape shape}) {
  return Isolate.run(() => normalizeForShareSync(source, shape: shape));
}

/// 同步版本；公开以便单元测试。
///
/// **GIF 一律以文件内容为准判定是否动图（B3 / Issue #40 根因修复）**：
/// 库内 `isAnimated` 来自 `image_probe`，而 `image` 包的 `GifDecoder` 在帧子矩形
/// 超出逻辑屏幕时会对同一个文件给出「单帧」结论，导致真实多帧 GIF 被当成静态图、
/// 被转成 PNG/JPG 发出去（#40：分享 GIF 到聊天软件后实际发送的是静图）。
/// 因此只要内容是 GIF（魔数）或库内标为 GIF 动图，都进 [_normalizeGif]，由其
/// 用 `startDecode` 的真实帧数重新判定。
ShareNormalized normalizeForShareSync(Uint8List source, {required MemeShape shape}) {
  if (_looksLikeGif(source) ||
      SharePolicy.isNormalizableAnimated(
        format: shape.format,
        isAnimated: shape.isAnimated,
      )) {
    return _normalizeGif(source, shape);
  }
  if (shape.isAnimated) {
    // APNG / 动态 WebP 本次不处理，原图直发。
    return const ShareNormalized.unchanged();
  }
  if (!SharePolicy.staticNeedsCompression(
    width: shape.width,
    height: shape.height,
    byteSize: shape.byteSize,
  )) {
    return const ShareNormalized.unchanged();
  }
  return _normalizeStatic(source);
}

/// 是否为 GIF 字节（魔数 `GIF8`）。
bool _looksLikeGif(Uint8List source) {
  return source.length >= 4 &&
      source[0] == 0x47 && // G
      source[1] == 0x49 && // I
      source[2] == 0x46 && // F
      source[3] == 0x38; // 8
}

/// 动图：取真实帧数与时长 → 判定是否达标 → 等比缩放 → 必要时抽帧 →
/// GIF 重编码 → 校验硬指标。
///
/// **不可直接用 `img.decodeGif(source).frames.length` 判断是否动图**：
/// `image` 包 4.13.1 的 `GifDecoder._decodeImage` 在
/// `x + w > 逻辑宽 || y + h > 逻辑高` 时返回 null，`_decode` 随即 `break`，
/// 只保留已解出的帧。真实站点 GIF 常见「帧子矩形超出逻辑屏幕」，
/// 于是 `decodeGif` 对多帧 GIF 也只返回 1 帧，旧代码据此走静态分支把动图
/// 转成 PNG —— 即 Issue #40。这里改用 `startDecode` 解析图像描述符得到真实
/// 帧数（`GifInfo.numFrames`）与帧时长（`GifImageDesc.duration`），二者不受
/// 该限制影响。
ShareNormalized _normalizeGif(Uint8List source, MemeShape shape) {
  if (SharePolicy.isAnimatedSourceTooLarge(shape.byteSize)) {
    return const ShareNormalized.failed('动图原文件超过处理上限，未做规格化');
  }

  // ① 真实帧数 / 逻辑屏幕尺寸 / 总时长（只解析描述符，不解码像素）。
  final img.GifInfo? info;
  try {
    info = img.GifDecoder().startDecode(source);
  } on Object {
    return const ShareNormalized.failed('GIF 解码失败');
  }
  if (info == null) {
    return const ShareNormalized.failed('GIF 解码失败');
  }
  final declaredFrameCount = info.numFrames;
  if (declaredFrameCount < 2) {
    // 真的是单帧 GIF。
    if (shape.isAnimated) {
      // 库内标为动图但实际单帧：按静态图处理，避免发出可动不了的“GIF”。
      return _normalizeStatic(source, forcePng: true);
    }
    // 库内也视为静态 GIF：沿用静态压缩门槛，避免把小静态 GIF 无谓转码。
    if (!SharePolicy.staticNeedsCompression(
      width: info.width,
      height: info.height,
      byteSize: source.length,
    )) {
      return const ShareNormalized.unchanged();
    }
    return _normalizeStatic(source, forcePng: true);
  }

  // ② 多帧：按逻辑屏幕尺寸 + 真实帧数 + 帧时长判定是否已达标（零拷贝）。
  final declaredDurationMs = _declaredTotalDurationMs(info);
  if (SharePolicy.animatedMeetsTarget(
    width: info.width,
    height: info.height,
    byteSize: source.length,
    frameCount: declaredFrameCount,
    durationMs: declaredDurationMs,
  )) {
    return const ShareNormalized.unchanged();
  }

  // ③ 需要规格化 → 完整解码全部帧。
  final img.Image? decoded;
  try {
    decoded = img.decodeGif(source);
  } on Object {
    return const ShareNormalized.failed('GIF 解码失败');
  }
  if (decoded == null) {
    return const ShareNormalized.failed('GIF 解码失败');
  }
  final frames = decoded.frames;
  if (frames.length < 2) {
    // 关键修复（B3 / #40）：描述符声明为多帧，但无法解出全部帧（典型原因是
    // 帧子矩形超出逻辑屏幕）。此时**绝不能**转成静态 PNG —— 那会让用户发出
    // 静图。返回 failed 让调用方回退分享原图，原图仍是动图。
    return const ShareNormalized.failed('GIF 帧无法完整解码，保持原图');
  }

  // 解码后仍可再判一次（以实际像素帧为准），全部达标才零拷贝。
  final baseDurationMs = _totalDurationMs(frames);
  if (SharePolicy.animatedMeetsTarget(
    width: decoded.width,
    height: decoded.height,
    byteSize: source.length,
    frameCount: frames.length,
    durationMs: baseDurationMs,
  )) {
    return const ShareNormalized.unchanged();
  }

  final frameCountOk = frames.length <= SharePolicy.animatedMaxFrames;
  final durationOk = baseDurationMs <= SharePolicy.animatedMaxDurationMs;

  // 缩放阶梯逐档尝试；每档都从原始帧重新缩放，避免逐档累积画质损失。
  var edgeIndex = 0;
  while (true) {
    final edge = SharePolicy.animatedEdgeLadder[edgeIndex];
    final scaled = _scaleFrames(frames, decoded.width, decoded.height, edge);
    if (scaled == null) {
      return const ShareNormalized.failed('GIF 帧缩放失败');
    }

    final img.Image animated;
    try {
      animated = _buildAnimation(
        scaled,
        maxFrames: frameCountOk ? null : SharePolicy.animatedMaxFrames,
        maxDurationMs: durationOk ? null : SharePolicy.animatedMaxDurationMs,
      );
    } on Object {
      return const ShareNormalized.failed('GIF 帧重排失败');
    }

    final Uint8List encoded;
    try {
      encoded = img.encodeGif(animated);
    } on Object {
      return const ShareNormalized.failed('GIF 重编码失败');
    }

    final okFrames = animated.numFrames <= SharePolicy.animatedMaxFrames && animated.numFrames > 1;
    final okDuration = _totalDurationMs(animated.frames) <= SharePolicy.animatedMaxDurationMs;
    if (okFrames && okDuration && encoded.length <= SharePolicy.animatedMaxBytes) {
      return ShareNormalized.converted(bytes: encoded, extension: 'gif');
    }

    if (edge <= SharePolicy.animatedMinEdge || edgeIndex == SharePolicy.animatedEdgeLadder.length - 1) {
      return const ShareNormalized.failed('GIF 压不进可动规格');
    }
    edgeIndex += 1;
  }
}

/// 由图像描述符累加总时长（毫秒）。
///
/// `GifImageDesc.duration` 是 GIF 时间单位（1/100 秒），与解码器的
/// `frameDuration = duration * 10` 换算一致。
int _declaredTotalDurationMs(img.GifInfo info) {
  var total = 0;
  for (final frame in info.frames) {
    final duration = frame.duration;
    total += duration <= 0 ? 100 : duration * 10;
  }
  return total;
}

/// 静态图：等比缩放到目标边长内，带透明保持 PNG，不透明走 JPEG。
ShareNormalized _normalizeStatic(Uint8List source, {bool forcePng = false}) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(source);
  } on Object {
    return const ShareNormalized.failed('图片解码失败');
  }
  if (decoded == null) {
    return const ShareNormalized.failed('图片解码失败');
  }
  final oriented = img.bakeOrientation(decoded);
  final longest = oriented.width > oriented.height ? oriented.width : oriented.height;
  final img.Image resized;
  if (longest > SharePolicy.staticTargetEdge) {
    final scale = SharePolicy.staticTargetEdge / longest;
    resized = img.copyResize(
      oriented,
      width: (oriented.width * scale).round().clamp(1, 1 << 20),
      height: (oriented.height * scale).round().clamp(1, 1 << 20),
      interpolation: img.Interpolation.average,
    );
  } else {
    resized = oriented;
  }

  // JPEG 不支持透明：带 alpha 通道或原为 GIF 时保持 PNG。
  final hasAlpha = resized.numChannels >= 4;
  try {
    if (hasAlpha || forcePng) {
      return ShareNormalized.converted(bytes: img.encodePng(resized), extension: 'png');
    }
    return ShareNormalized.converted(
      bytes: img.encodeJpg(resized, quality: SharePolicy.staticQuality),
      extension: 'jpg',
    );
  } on Object {
    return const ShareNormalized.failed('静态图重编码失败');
  }
}

/// 逐帧等比缩放到最长边不超过 [maxEdge]；已更小则原样返回。
List<img.Image>? _scaleFrames(List<img.Image> frames, int width, int height, int maxEdge) {
  final longest = width > height ? width : height;
  if (longest <= maxEdge) {
    return frames;
  }
  final scale = maxEdge / longest;
  final targetWidth = (width * scale).round().clamp(1, 1 << 20);
  final targetHeight = (height * scale).round().clamp(1, 1 << 20);
  try {
    return <img.Image>[
      for (final frame in frames)
        img.copyResize(
          frame,
          width: targetWidth,
          height: targetHeight,
          interpolation: img.Interpolation.average,
        ),
    ];
  } on Object {
    return null;
  }
}

/// 组装动图：可选抽帧与缩短总时长。
///
/// 抽帧时把被跳过帧的延时累加到前一个保留帧，**保持总播放时长不变**；总时长
/// 超限时按比例缩短每帧延时。
img.Image _buildAnimation(List<img.Image> frames, {required int? maxFrames, required int? maxDurationMs}) {
  var selected = frames;
  var delays = [for (final frame in frames) _frameDelayMs(frame)];

  if (maxFrames != null && selected.length > maxFrames) {
    final totalFrames = selected.length;
    // 均匀取样保留帧，最后一帧始终保留（避免循环末段被截断）。
    final keepFlags = <bool>[];
    for (var i = 0; i < totalFrames; i++) {
      final isLast = i == totalFrames - 1;
      final keepSlot = (i * maxFrames) ~/ totalFrames;
      final nextSlot = ((i + 1) * maxFrames) ~/ totalFrames;
      keepFlags.add(isLast || keepSlot != nextSlot);
    }

    final kept = <img.Image>[];
    final keptDelays = <int>[];
    var pendingDelay = 0;
    for (var i = 0; i < totalFrames; i++) {
      if (keepFlags[i]) {
        kept.add(selected[i]);
        // 被跳过帧的延时累加到下一个保留帧，总播放时长精确保持不变。
        keptDelays.add(delays[i] + pendingDelay);
        pendingDelay = 0;
      } else {
        pendingDelay += delays[i];
      }
    }
    selected = kept;
    delays = keptDelays;
  }

  var totalMs = 0;
  for (final delay in delays) {
    totalMs += delay;
  }
  if (maxDurationMs != null && totalMs > maxDurationMs && totalMs > 0) {
    final ratio = maxDurationMs / totalMs;
    delays = [for (final delay in delays) (delay * ratio).round().clamp(1, 1 << 20)];
  }

  final first = _singleFrame(selected.first, delays.first);
  for (var i = 1; i < selected.length; i++) {
    first.addFrame(_singleFrame(selected[i], delays[i]));
  }
  return first;
}

/// 由一帧独立构造新图：`img.Image.from()` 会连同原图的 frames 一起复制，
/// 直接 addFrame 会多出重复帧，因此这里只取单帧的像素与尺寸。
img.Image _singleFrame(img.Image source, int delayMs) {
  final frame = img.Image.from(source, noAnimation: true);
  frame.frameDuration = delayMs;
  return frame;
}

/// 单帧延时（毫秒）；非法值按 GIF 惯例回退 100 ms。
int _frameDelayMs(img.Image frame) {
  final duration = frame.frameDuration;
  if (duration <= 0) {
    return 100;
  }
  return duration;
}

/// 总时长（毫秒）。
int _totalDurationMs(List<img.Image> frames) {
  var total = 0;
  for (final frame in frames) {
    total += _frameDelayMs(frame);
  }
  return total;
}
