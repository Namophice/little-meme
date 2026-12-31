/// 分享前规格化策略与阈值（Issue #40 / #41，take-out §4.4）。
///
/// 阈值来自公开实测与聊天软件（微信）表情制备限制的公开资料，**非官方文档**，
/// 可能随对方版本变化，因此全部集中在这里，便于真机校准：
///
/// - 微信以图片形式发送 GIF 需宽高 ≤ 1000 px、体积 ≤ 5 MiB，跨端自动播放需
///   ≤ 1 MiB；原生表情制备限制为 ≤ 1 MiB、≤ 200 帧、≤ 10 秒、最长边 ≤ 1024，
///   超限即回退静态图（实测 186 个真实聊天 GIF 中 153 个超过 1 MiB）。
/// - 静态图只在「尺寸偏大」时压缩（最长边 > 1920 px 或体积 > 3 MiB），同时
///   解决「分享图片尺寸偏大」（#41）。
///
/// 口径：**原图永不改动**，规格化只作用于 `tmp/share/` 下的临时副本；不超规格
/// 时零拷贝直接分享原图。
abstract final class SharePolicy {
  /// 动图目标最长边（px）：微信图片形式的动图上限。
  static const int animatedMaxEdge = 1000;

  /// 动图目标体积（字节）：1 MiB，微信跨端自动播放上限。
  static const int animatedMaxBytes = 1024 * 1024;

  /// 动图目标帧数：原生表情制备上限。
  static const int animatedMaxFrames = 200;

  /// 动图目标总时长（毫秒）：10 秒。
  static const int animatedMaxDurationMs = 10 * 1000;

  /// 动图缩放阶梯：逐档降级直到满足体积要求。
  static const List<int> animatedEdgeLadder = <int>[1000, 768, 512, 384, 256];

  /// 动图编码时允许的缩放下限；已是最末一档仍不达标则回退原图。
  static const int animatedMinEdge = 256;

  /// 静态图压缩门槛：最长边超过该值才压缩（1920 px）。
  static const int staticMaxEdge = 1920;

  /// 静态图压缩门槛：体积超过该值才压缩（3 MiB）。
  static const int staticMaxBytes = 3 * 1024 * 1024;

  /// 静态图压缩后的目标最长边（px）。
  static const int staticTargetEdge = 1920;

  /// 静态图有损编码质量。
  static const int staticQuality = 85;

  /// 处理上限：动图原文件超过该体积不做规格化，直接分享原图，
  /// 避免解码全部帧导致内存峰值（20 MiB）。
  static const int animatedSourceMaxBytes = 20 * 1024 * 1024;

  /// 数据库内的格式值：`png | jpg | webp | gif`（`tables.dart`）。
  static const String gifFormat = 'gif';

  /// 动图规格化仅处理真 GIF 动图；APNG / 动态 WebP 本次不处理。
  static bool isNormalizableAnimated({
    required String format,
    required bool isAnimated,
  }) => format == gifFormat && isAnimated;

  /// 动图原文件是否大到不处理（直接回退原图）。
  static bool isAnimatedSourceTooLarge(int byteSize) =>
      byteSize > animatedSourceMaxBytes;

  /// 动图原文件是否已经满足可动规格：满足则零拷贝直接分享原图。
  static bool animatedWithinTarget({
    required int width,
    required int height,
    required int byteSize,
    int? frameCount,
    int? durationMs,
  }) {
    final longest = width > height ? width : height;
    if (longest > animatedMaxEdge || byteSize > animatedMaxBytes) {
      return false;
    }
    if (frameCount != null && frameCount > animatedMaxFrames) {
      return false;
    }
    if (durationMs != null && durationMs > animatedMaxDurationMs) {
      return false;
    }
    return true;
  }

  /// 静态图是否需要压缩（最长边或体积超门槛）。
  static bool staticNeedsCompression({
    required int width,
    required int height,
    required int byteSize,
  }) {
    final longest = width > height ? width : height;
    return longest > staticMaxEdge || byteSize > staticMaxBytes;
  }

  /// 这张图是否需要经过规格化（原图已达标时返回 false，零拷贝直发）。
  ///
  /// 判定只依据库内记录的宽高 / 体积 / 格式 / 是否动图，不读文件内容；
  /// 动图的帧数与总时长需在解码后再确认（见 [animatedWithinTarget]）。
  static bool needsNormalization({
    required String format,
    required bool isAnimated,
    required int width,
    required int height,
    required int byteSize,
  }) {
    if (isNormalizableAnimated(format: format, isAnimated: isAnimated)) {
      if (isAnimatedSourceTooLarge(byteSize)) {
        // 超处理上限：不重编码，但需要提示“可能显示为静图”。
        return true;
      }
      if (!animatedWithinTarget(width: width, height: height, byteSize: byteSize)) {
        return true;
      }
      // 宽高与体积都在范围内，但帧数 / 总时长是否达标库内没有记录：
      // 交给解码后判定（原图达标时仍会零拷贝）。
      return true;
    }
    if (isAnimated) {
      // APNG / 动态 WebP 本次不处理。
      return false;
    }
    return staticNeedsCompression(width: width, height: height, byteSize: byteSize);
  }

  /// 动图解码后（帧数 / 总时长已知）是否已经满足可动规格。
  static bool animatedMeetsTarget({
    required int width,
    required int height,
    required int byteSize,
    required int frameCount,
    required int durationMs,
  }) {
    return animatedWithinTarget(
      width: width,
      height: height,
      byteSize: byteSize,
      frameCount: frameCount,
      durationMs: durationMs,
    );
  }
}
