/// 标签随机色生成（interaction-refine §2.2）：纯 Dart，不依赖 Flutter。
///
/// - HSL 取色不透明 ARGB：色相 H 在 0–359° 均匀随机、饱和度 S 60%–85%、
///   亮度 L 48%–64%（保证浅 / 深主题下色点与描边可见）；
/// - 与现有全部标签的色相环上最短距离 < [tagColorHueAvoidance] 度则重抽，
///   最多重试 [tagColorMaxRetries] 次后接受最后一次；
/// - 标签颜色属于用户数据，生成一次持久化后保持稳定。
library;

import 'dart:math';

/// 色相避让阈值（度）。
const double tagColorHueAvoidance = 24;

/// 生成随机色的最大重试次数。
const int tagColorMaxRetries = 8;

/// 生成一个不透明 ARGB 标签随机色。
///
/// [existingColors] 为现有标签的 ARGB（调用方过滤 NULL）；[random] 可注入
/// 以便测试复现。
int generateTagColor({required Iterable<int> existingColors, Random? random}) {
  final rng = random ?? Random();
  final existingHues = [
    for (final argb in existingColors) tagColorToHsl(argb).hue,
  ];
  var color = _sample(rng);
  var retries = 0;
  while (retries < tagColorMaxRetries &&
      !_isHueDistinct(tagColorToHsl(color).hue, existingHues)) {
    color = _sample(rng);
    retries++;
  }
  return color;
}

/// ARGB → HSL（H 0–360、S/L 0–1），供色相避让与生成约束校验。
({double hue, double saturation, double lightness}) tagColorToHsl(int argb) {
  final r = ((argb >> 16) & 0xFF) / 255;
  final g = ((argb >> 8) & 0xFF) / 255;
  final b = (argb & 0xFF) / 255;
  final maxC = max(r, max(g, b));
  final minC = min(r, min(g, b));
  final delta = maxC - minC;
  final lightness = (maxC + minC) / 2;
  final saturation = delta == 0
      ? 0.0
      : delta / (1 - (2 * lightness - 1).abs());
  final double hue;
  if (delta == 0) {
    hue = 0;
  } else if (maxC == r) {
    hue = 60 * (((g - b) / delta) % 6);
  } else if (maxC == g) {
    hue = 60 * (((b - r) / delta) + 2);
  } else {
    hue = 60 * (((r - g) / delta) + 4);
  }
  return (hue: hue, saturation: saturation, lightness: lightness);
}

int _sample(Random rng) {
  final hue = rng.nextInt(360).toDouble();
  final saturation = 0.60 + rng.nextDouble() * 0.25;
  final lightness = 0.48 + rng.nextDouble() * 0.16;
  return _hslToArgb(hue, saturation, lightness);
}

int _hslToArgb(double hue, double saturation, double lightness) {
  final chroma = (1 - (2 * lightness - 1).abs()) * saturation;
  final sector = hue / 60;
  final x = chroma * (1 - (sector % 2 - 1).abs());
  final (r1, g1, b1) = switch (sector.floor()) {
    0 => (chroma, x, 0.0),
    1 => (x, chroma, 0.0),
    2 => (0.0, chroma, x),
    3 => (0.0, x, chroma),
    4 => (x, 0.0, chroma),
    _ => (chroma, 0.0, x),
  };
  final m = lightness - chroma / 2;
  final r = ((r1 + m) * 255).round() & 0xFF;
  final g = ((g1 + m) * 255).round() & 0xFF;
  final b = ((b1 + m) * 255).round() & 0xFF;
  return 0xFF000000 | (r << 16) | (g << 8) | b;
}

/// 色相环上最短距离（度）。
double _hueDistance(double a, double b) {
  final d = (a - b) % 360.0;
  return d > 180.0 ? 360.0 - d : d;
}

bool _isHueDistinct(double hue, List<double> existingHues) {
  for (final existing in existingHues) {
    if (_hueDistance(hue, existing) < tagColorHueAvoidance) {
      return false;
    }
  }
  return true;
}
