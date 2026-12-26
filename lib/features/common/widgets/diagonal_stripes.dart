import 'package:flutter/widgets.dart';

/// 图片框斜线纹底（D-UX17）：45° 斜向等宽条纹，固定中性灰不随主题 / 深浅
/// 模式变化，与透明棋盘格（`Checkerboard`）在语义上区分开——斜线 = 图片框、
/// 棋盘格 = PNG 透明。
///
/// 按 D-UX17 / D-UX31 层次垫在棋盘格之下（整格图片框语义兜底）；图片改为
/// `BoxFit.contain` 完整显示后，非正方形图的上下 / 左右留边稳定露出斜线纹
/// （Q-UX08 由此关闭），正方形图仍被图片完全覆盖、斜线不可见。
class DiagonalStripes extends StatelessWidget {
  const DiagonalStripes({super.key});

  /// 条纹宽度（逻辑像素），与间隔等宽（建议 6–8 px）。
  static const double stripeWidth = 7;

  /// 与棋盘格同族的中性灰；斜线略深于棋盘格 `#E8E8E8` 以便区分。
  static const Color base = Color(0xFFDEDEDE);
  static const Color stripe = Color(0xFFCBCBCB);

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: const _DiagonalStripesPainter());
  }
}

class _DiagonalStripesPainter extends CustomPainter {
  const _DiagonalStripesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final basePaint = Paint()..color = DiagonalStripes.base;
    canvas.drawRect(Offset.zero & size, basePaint);

    final stripePaint = Paint()
      ..color = DiagonalStripes.stripe
      ..strokeWidth = DiagonalStripes.stripeWidth
      ..strokeCap = StrokeCap.butt;

    // 45° 斜线（斜率 1）：从 (c, 0) 到 (c + h, h)，c 从 -h 扫到 w，覆盖整框。
    final period = DiagonalStripes.stripeWidth * 2;
    for (double c = -size.height; c <= size.width; c += period) {
      canvas.drawLine(
        Offset(c, 0),
        Offset(c + size.height, size.height),
        stripePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DiagonalStripesPainter oldDelegate) => false;
}
