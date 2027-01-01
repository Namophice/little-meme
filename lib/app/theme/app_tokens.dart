import 'dart:math' as math;

import 'package:flutter/widgets.dart' show Color;
import 'package:prism_ui/prism_ui.dart';

/// library-polish §2.6 的三档视觉令牌：结果计数前景、工具条描边、瓦片描边。
///
/// 三档都以主题色板为基准派生，并在派生时校验与实际画布
/// （[ColorScheme.surfaceContainerLowest]，即 `scaffoldBackgroundColor`）的对比度；
/// 不达标时向中性前景混合兜底，并由 [AppTokenSet.usedFallback] 供主题构建期记日志。
class AppTokenSet {
  const AppTokenSet({
    required this.countForeground,
    required this.toolbarOutline,
    required this.tileOutline,
    required this.usedFallback,
  });

  /// 结果计数前景：最高强调前景，与画布对比 ≥ 4.5:1（WCAG AA 正文硬底线）。
  final Color countForeground;

  /// 工具条控件描边：与画布及未选中 Chip 表面对比均 ≥ 3:1（非文本对比）。
  final Color toolbarOutline;

  /// 网格瓦片描边：装饰性边界，与画布对比 ≥ 1.5:1，仍需可目视分辨。
  final Color tileOutline;

  /// 任一档位走了兜底混合；仅主题构建期读取一次并记日志。
  final bool usedFallback;
}

/// 视觉令牌的派生与对比度校验（library-polish §2.3 / §2.4 / §2.6）。
abstract final class AppTokens {
  /// WCAG AA 正文对比度硬底线（计数文本）。
  static const double countMinContrast = 4.5;

  /// WCAG 1.4.11 非文本对比下限（工具条描边）。
  static const double toolbarMinContrast = 3.0;

  /// 装饰性边界可辨认下限（瓦片描边）。
  static const double tileMinContrast = 1.5;

  /// 兜底混合的档数：向中性前景每次靠近 1/10。
  static const int _blendSteps = 10;

  /// WCAG 相对亮度对比度，1 为相同，值越大对比越强。
  static double contrastRatio(Color first, Color second) {
    final firstLuminance = first.computeLuminance();
    final secondLuminance = second.computeLuminance();
    final lighter = math.max(firstLuminance, secondLuminance);
    final darker = math.min(firstLuminance, secondLuminance);
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// 按 [scheme] 派生整组令牌并校验对比度。
  static AppTokenSet of(ColorScheme scheme) {
    // 实际画布即主题的 scaffoldBackgroundColor；未选中 Chip 另有自身表面。
    final canvas = scheme.surfaceContainerLowest;
    final chipSurface = SurfaceLevel.card.colorOf(scheme);
    var usedFallback = false;

    // 计数前景基准即 onSurface；极端色板下退向与画布对比最强的纯黑 / 纯白。
    var countForeground = scheme.onSurface;
    if (contrastRatio(countForeground, canvas) < countMinContrast) {
      countForeground = _blendUntilPass(
        countForeground,
        _extremeAgainst(canvas),
        [canvas],
        countMinContrast,
      );
      usedFallback = true;
    }

    // 工具条描边同时校验画布与控件表面，兜底向 onSurface 提高对比。
    var toolbarOutline = scheme.outline;
    if (contrastRatio(toolbarOutline, canvas) < toolbarMinContrast ||
        contrastRatio(toolbarOutline, chipSurface) < toolbarMinContrast) {
      toolbarOutline = _blendUntilPass(
        toolbarOutline,
        scheme.onSurface,
        [canvas, chipSurface],
        toolbarMinContrast,
      );
      usedFallback = true;
    }

    var tileOutline = scheme.outlineVariant;
    if (contrastRatio(tileOutline, canvas) < tileMinContrast) {
      tileOutline = _blendUntilPass(
        tileOutline,
        scheme.onSurface,
        [canvas],
        tileMinContrast,
      );
      usedFallback = true;
    }

    return AppTokenSet(
      countForeground: countForeground,
      toolbarOutline: toolbarOutline,
      tileOutline: tileOutline,
      usedFallback: usedFallback,
    );
  }

  static Color countForeground(ColorScheme scheme) => of(scheme).countForeground;

  /// 结果计数胶囊底色（F4 / FR-I49-06 / D-I49-07）：
  ///
  /// 不透明，与多选操作条同一表面层级，保证在花哨图片背景上仍可读。
  static Color countPillSurface(ColorScheme scheme) =>
      scheme.surfaceContainerHigh;

  /// 结果计数在胶囊底色上的前景（F4 / FR-I49-06）：
  ///
  /// 与 [countPillSurface] 对比 ≥ [countMinContrast]（WCAG AA 正文硬底线）；
  /// 极端色板下向与胶囊底色对比最强的纯黑 / 纯白混合兜底，与既有计数前景同法。
  ///
  /// 与 [countForeground]（对画布）分开派生：胶囊有自己的底色，旧令牌的
  /// 对比基准（画布）不再适用。
  static Color countPillForeground(ColorScheme scheme) {
    final surface = countPillSurface(scheme);
    var foreground = scheme.onSurface;
    if (contrastRatio(foreground, surface) < countMinContrast) {
      foreground = _blendUntilPass(
        foreground,
        _extremeAgainst(surface),
        [surface],
        countMinContrast,
      );
    }
    return foreground;
  }

  static Color toolbarOutline(ColorScheme scheme) => of(scheme).toolbarOutline;

  static Color tileOutline(ColorScheme scheme) => of(scheme).tileOutline;

  /// 与 [background] 对比最强的纯黑 / 纯白，用作计数前景的兜底目标。
  static Color _extremeAgainst(Color background) {
    final whiteContrast = contrastRatio(const Color(0xFFFFFFFF), background);
    final blackContrast = contrastRatio(const Color(0xFF000000), background);
    return whiteContrast >= blackContrast
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
  }

  /// 向 [target] 逐档混合，直到对全部 [backgrounds] 达标；连目标都不达标则退回目标。
  static Color _blendUntilPass(
    Color base,
    Color target,
    List<Color> backgrounds,
    double minContrast,
  ) {
    for (var step = 1; step <= _blendSteps; step++) {
      final candidate = Color.lerp(base, target, step / _blendSteps)!;
      final passed = backgrounds.every(
        (background) => contrastRatio(candidate, background) >= minContrast,
      );
      if (passed) {
        return candidate;
      }
    }
    return target;
  }
}
