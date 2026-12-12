import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// 品牌标志：暖橙渐变圆角底 + 白色 L 与笑嘴弧线。
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.22),
        gradient: const LinearGradient(
          colors: [AppColors.brand, AppColors.brandSoft],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: CustomPaint(painter: _BrandMarkPainter()),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final left = size.width * 0.34;
    final top = size.height * 0.24;
    final bottom = size.height * 0.62;
    final right = size.width * 0.68;

    final letterL = Path()
      ..moveTo(left, top)
      ..lineTo(left, bottom - size.height * 0.08)
      ..quadraticBezierTo(left, bottom, left + size.width * 0.09, bottom)
      ..lineTo(right, bottom);
    canvas.drawPath(letterL, stroke);

    final smile = Path()
      ..moveTo(size.width * 0.37, size.height * 0.74)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.86,
        size.width * 0.69,
        size.height * 0.75,
      );
    canvas.drawPath(smile, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
