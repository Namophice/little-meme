import 'package:flutter/widgets.dart';

import '../branding/brand_colors.dart';
import '../branding/brand_geometry.dart';

/// 品牌标志：固定暖橙渐变、L 外框与原创动漫脸，不随主题色变化。
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    if (!size.isFinite || size <= 0) {
      throw ArgumentError.value(size, 'size', '参数 - 品牌标志尺寸必须为正数');
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: BrandMarkPainter(
          simplified: size <= BrandGeometry.simplifiedMaxSize,
        ),
      ),
    );
  }
}

class BrandMarkPainter extends CustomPainter {
  const BrandMarkPainter({required this.simplified});

  final bool simplified;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = RSuperellipse.fromRectAndRadius(
      rect,
      Radius.circular(size.width * BrandGeometry.cornerRadius),
    );
    final background = Path()..addRSuperellipse(shape);
    canvas.drawPath(
      background,
      Paint()
        ..shader = const LinearGradient(
          colors: [BrandColors.brand, BrandColors.gradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
    canvas.drawPath(
      background,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
          center: Alignment.topLeft,
          radius: 0.8,
        ).createShader(rect),
    );

    _drawLetter(canvas, size);
    _drawFace(canvas, size);
    if (!simplified && size.shortestSide >= BrandGeometry.ahogeMinSize) {
      _drawAhoge(canvas, size);
    }
  }

  void _drawLetter(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(
        size.width * BrandGeometry.letterX,
        size.height * BrandGeometry.letterTop,
      )
      ..lineTo(
        size.width * BrandGeometry.letterX,
        size.height * BrandGeometry.letterCorner,
      )
      ..quadraticBezierTo(
        size.width * BrandGeometry.letterX,
        size.height * BrandGeometry.letterBottom,
        size.width * 0.38,
        size.height * BrandGeometry.letterBottom,
      )
      ..lineTo(
        size.width * BrandGeometry.letterRight,
        size.height * BrandGeometry.letterBottom,
      );
    canvas.drawPath(path, _stroke(const Color(0xFFFFFFFF), size, 0.15));
  }

  void _drawFace(Canvas canvas, Size size) {
    final eyePaint = Paint()..color = BrandColors.face;
    for (final eyeX in [
      BrandGeometry.leftEyeX,
      BrandGeometry.rightEyeX,
    ]) {
      final center = Offset(
        size.width * eyeX,
        size.height * BrandGeometry.eyeY,
      );
      final radius = size.width * BrandGeometry.eyeRadius;
      canvas.drawCircle(center, radius, eyePaint);
      if (!simplified) {
        canvas.drawCircle(
          center.translate(radius * 0.32, -radius * 0.32),
          size.width * BrandGeometry.eyeHighlightRadius,
          Paint()..color = const Color(0xFFFFFFFF),
        );
      }
    }

    final faceStroke = _stroke(
      BrandColors.face,
      size,
      BrandGeometry.mouthStroke,
    );
    if (simplified) {
      final smile = Path()
        ..moveTo(size.width * 0.46, size.height * 0.54)
        ..quadraticBezierTo(
          size.width * 0.51,
          size.height * 0.62,
          size.width * 0.57,
          size.height * 0.54,
        );
      canvas.drawPath(smile, faceStroke);
      return;
    }

    final mouth = Path()
      ..moveTo(size.width * 0.47, size.height * 0.53)
      ..cubicTo(
        size.width * 0.43,
        size.height * 0.57,
        size.width * 0.45,
        size.height * 0.62,
        size.width * 0.49,
        size.height * 0.59,
      )
      ..quadraticBezierTo(
        size.width * 0.515,
        size.height * 0.56,
        size.width * 0.515,
        size.height * 0.55,
      )
      ..moveTo(size.width * 0.56, size.height * 0.53)
      ..cubicTo(
        size.width * 0.60,
        size.height * 0.57,
        size.width * 0.58,
        size.height * 0.62,
        size.width * 0.54,
        size.height * 0.59,
      )
      ..quadraticBezierTo(
        size.width * 0.515,
        size.height * 0.56,
        size.width * 0.515,
        size.height * 0.55,
      );
    canvas.drawPath(mouth, faceStroke);

    final blushPaint = Paint()
      ..color = BrandColors.blush.withValues(alpha: 0.55);
    canvas.drawCircle(
      Offset(size.width * 0.39, size.height * BrandGeometry.blushY),
      size.width * BrandGeometry.blushRadius,
      blushPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.64, size.height * BrandGeometry.blushY),
      size.width * BrandGeometry.blushRadius,
      blushPaint,
    );
  }

  void _drawAhoge(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.30, size.height * 0.20)
      ..quadraticBezierTo(
        size.width * 0.32,
        size.height * 0.07,
        size.width * 0.43,
        size.height * 0.06,
      )
      ..quadraticBezierTo(
        size.width * 0.49,
        size.height * 0.06,
        size.width * 0.45,
        size.height * 0.14,
      );
    canvas.drawPath(
      path,
      _stroke(const Color(0xFFFFFFFF), size, BrandGeometry.ahogeStroke),
    );
  }

  Paint _stroke(Color color, Size size, double normalizedWidth) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * normalizedWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }

  @override
  bool shouldRepaint(covariant BrandMarkPainter oldDelegate) =>
      simplified != oldDelegate.simplified;
}
