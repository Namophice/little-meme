import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/tags/tag_colors.dart';

/// 标签随机色生成约束（interaction-refine §2.2 / A-IR04）：HSL 色域、
/// 色相避让、重试上限与可复现性。
void main() {
  test('生成色落在 HSL 色域约束内（S 60–85% / L 48–64%）', () {
    final random = Random(20261217);
    for (var i = 0; i < 200; i++) {
      final argb = generateTagColor(existingColors: const [], random: random);
      expect(argb >> 24, 0xFF, reason: '必须是不透明 ARGB');
      final hsl = tagColorToHsl(argb);
      expect(hsl.hue, inInclusiveRange(0, 360));
      // 8 bit 量化回读有 ≤ 0.01 的偏差，留同量容差。
      expect(
        hsl.saturation,
        inInclusiveRange(0.60 - 0.01, 0.85 + 0.01),
      );
      expect(
        hsl.lightness,
        inInclusiveRange(0.48 - 0.01, 0.64 + 0.01),
      );
    }
  });

  test('与现有标签色相差 24° 内时避让重抽', () {
    // 现有色集中在红 / 橙系（hue ≈ 0 与 ≈ 19）。
    const existing = [0xFFFF0000, 0xFFCC4400];
    final existingHues = [
      for (final argb in existing) tagColorToHsl(argb).hue,
    ];
    for (var seed = 0; seed < 50; seed++) {
      final argb = generateTagColor(
        existingColors: existing,
        random: Random(seed),
      );
      final hue = tagColorToHsl(argb).hue;
      for (final other in existingHues) {
        final distance = _hueDistance(hue, other);
        expect(
          distance,
          // 8 bit 量化回读有 ≤ 0.5° 的偏差。
          greaterThanOrEqualTo(tagColorHueAvoidance - 0.5),
          reason: 'seed=$seed 生成色相 $hue 未避开现有色相 $other',
        );
      }
    }
  });

  test('色相不可避让时重试至上限后接受最后一次', () {
    // 固定采样恒为 hue 0，与现有红色同色相，永远无法避开：
    // 验证初始 1 次 + 最多 [tagColorMaxRetries] 次重试后必然返回。
    final random = _FixedRandom();
    final argb = generateTagColor(
      existingColors: const [0xFFFF0000],
      random: random,
    );
    expect(argb >> 24, 0xFF);
    // 每次采样消耗恰好 1 次 nextInt。
    expect(random.sampleCount, 1 + tagColorMaxRetries);
  });

  test('同种子可复现', () {
    final a = generateTagColor(existingColors: const [], random: Random(42));
    final b = generateTagColor(existingColors: const [], random: Random(42));
    expect(a, b);
  });

  test('空现有色集直接返回采样色', () {
    final argb = generateTagColor(
      existingColors: const [],
      random: _FixedRandom(),
    );
    // hue 0 / S 0.725 / L 0.56 的确定色值。
    final hsl = tagColorToHsl(argb);
    expect(hsl.hue, closeTo(0, 1));
    expect(hsl.saturation, closeTo(0.725, 0.01));
    expect(hsl.lightness, closeTo(0.56, 0.01));
  });
}

/// 色相环上最短距离（度）。
double _hueDistance(double a, double b) {
  final d = (a - b) % 360.0;
  return d > 180.0 ? 360.0 - d : d;
}

/// 恒返回 hue 0 / S 0.725 / L 0.56 的假随机源，并统计采样次数。
class _FixedRandom implements Random {
  int sampleCount = 0;

  @override
  int nextInt(int max) {
    sampleCount++;
    return 0;
  }

  @override
  double nextDouble() => 0.5;

  @override
  bool nextBool() => false;
}
