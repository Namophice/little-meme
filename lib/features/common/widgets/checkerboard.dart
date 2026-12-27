import 'package:flutter/widgets.dart';

/// 透明图棋盘格垫底（D-UX07 / D-UX31）：8 px 见方双色棋盘（16×16 双格交替），
/// 固定浅色 `#FFFFFF` / `#E8E8E8`，不随主题 / 深浅模式变化。
///
/// 限定在图片 contain 显示矩形内（D-UX31）；图片按 `BoxFit.contain` 完整显示，
/// 不透明图完全覆盖棋盘格、视觉无变化，透明 PNG / APNG 的透明区露出格子；
/// 图片留边（contain 未铺到处）露出斜线纹而非棋盘格。
class Checkerboard extends StatelessWidget {
  const Checkerboard({super.key});

  /// 单格边长（逻辑像素）。
  static const double cellSize = 8;

  static const Color light = Color(0xFFFFFFFF);
  static const Color dark = Color(0xFFE8E8E8);

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: const _CheckerboardPainter());
  }
}

class _CheckerboardPainter extends CustomPainter {
  const _CheckerboardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 裁切到绘制尺寸：`ceil` 算出的最后一列 / 行可能超过实际尺寸（最多 ~7 px），
    // 超出部分会落在 contain 留边区域形成“一截棋盘格”（D-UX31）。
    canvas.clipRect(Offset.zero & size);
    final cell = Checkerboard.cellSize;
    final cols = (size.width / cell).ceil();
    final rows = (size.height / cell).ceil();
    final paint = Paint();
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        paint.color = (row + col).isEven
            ? Checkerboard.light
            : Checkerboard.dark;
        canvas.drawRect(
          Rect.fromLTWH(col * cell, row * cell, cell, cell),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CheckerboardPainter oldDelegate) => false;
}
