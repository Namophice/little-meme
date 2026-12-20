import 'package:flutter/widgets.dart';

import '../branding/brand_colors.dart';
import '../branding/brand_geometry.dart';

/// 品牌标志：固定蓝白渐变底板上的萌系小猫脸，不随主题色变化（D-V11/D-V13）。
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
        _drawBackground(canvas, size);
        _drawFace(canvas, size);
        _drawFurStrip(canvas, size);
        _drawEars(canvas, size);
        _drawEyes(canvas, size);
        _drawMouth(canvas, size);
        if (!simplified) {
            _drawBlush(canvas, size);
        }
        if (!simplified && size.shortestSide >= BrandGeometry.ahogeMinSize) {
            _drawAhoge(canvas, size);
        }
    }

    /// 蓝白渐变底板 + 左上白色内高光。
    void _drawBackground(Canvas canvas, Size size) {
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
    }

    /// 白色圆脸。
    void _drawFace(Canvas canvas, Size size) {
        canvas.drawCircle(
            Offset(
                size.width * BrandGeometry.faceCenterX,
                size.height * BrandGeometry.faceCenterY,
            ),
            size.width * BrandGeometry.faceRadius,
            Paint()..color = BrandColors.face,
        );
    }

    /// 天蓝头顶条带：裁剪到圆脸内、发际线以上。
    void _drawFurStrip(Canvas canvas, Size size) {
        final faceCircle = Path()
            ..addOval(
                Rect.fromCircle(
                    center: Offset(
                        size.width * BrandGeometry.faceCenterX,
                        size.height * BrandGeometry.faceCenterY,
                    ),
                    radius: size.width * BrandGeometry.faceRadius,
                ),
            );
        canvas.save();
        canvas.clipPath(faceCircle);
        final strip = Path()
            ..moveTo(
                size.width * BrandGeometry.hairlineStartX,
                size.height * BrandGeometry.hairlineStartY,
            )
            ..quadraticBezierTo(
                size.width * BrandGeometry.hairlineControlX,
                size.height * BrandGeometry.hairlineControlY,
                size.width * BrandGeometry.hairlineEndX,
                size.height * BrandGeometry.hairlineEndY,
            )
            ..lineTo(size.width * BrandGeometry.hairlineEndX, 0)
            ..lineTo(size.width * BrandGeometry.hairlineStartX, 0)
            ..close();
        canvas.drawPath(strip, Paint()..color = BrandColors.brand);
        canvas.restore();
    }

    /// 天蓝双耳（内耳冰蓝）；右耳为左耳的 x 镜像。
    void _drawEars(Canvas canvas, Size size) {
        _drawEar(canvas, size, mirrored: false);
        _drawEar(canvas, size, mirrored: true);
    }

    void _drawEar(Canvas canvas, Size size, {required bool mirrored}) {
        Offset at(double x, double y) => Offset(
            size.width * (mirrored ? 1 - x : x),
            size.height * y,
        );
        final outer = Path()
            ..moveTo(
                at(BrandGeometry.leftEarTipX, BrandGeometry.leftEarTipY).dx,
                at(BrandGeometry.leftEarTipX, BrandGeometry.leftEarTipY).dy,
            )
            ..lineTo(
                at(BrandGeometry.leftEarOuterX, BrandGeometry.leftEarOuterY).dx,
                at(BrandGeometry.leftEarOuterX, BrandGeometry.leftEarOuterY).dy,
            )
            ..lineTo(
                at(BrandGeometry.leftEarInnerX, BrandGeometry.leftEarInnerY).dx,
                at(BrandGeometry.leftEarInnerX, BrandGeometry.leftEarInnerY).dy,
            )
            ..close();
        canvas.drawPath(outer, Paint()..color = BrandColors.brand);
        if (simplified) {
            return;
        }
        final inner = Path()
            ..moveTo(
                at(
                    BrandGeometry.leftInnerEarTipX,
                    BrandGeometry.leftInnerEarTipY,
                ).dx,
                at(
                    BrandGeometry.leftInnerEarTipX,
                    BrandGeometry.leftInnerEarTipY,
                ).dy,
            )
            ..lineTo(
                at(
                    BrandGeometry.leftInnerEarOuterX,
                    BrandGeometry.leftInnerEarOuterY,
                ).dx,
                at(
                    BrandGeometry.leftInnerEarOuterX,
                    BrandGeometry.leftInnerEarOuterY,
                ).dy,
            )
            ..lineTo(
                at(
                    BrandGeometry.leftInnerEarInnerX,
                    BrandGeometry.leftInnerEarInnerY,
                ).dx,
                at(
                    BrandGeometry.leftInnerEarInnerX,
                    BrandGeometry.leftInnerEarInnerY,
                ).dy,
            )
            ..close();
        canvas.drawPath(inner, Paint()..color = BrandColors.gradientEnd);
    }

    /// 深蓝瞳 + 双白高光（简化态仅瞳）。
    void _drawEyes(Canvas canvas, Size size) {
        final eyePaint = Paint()..color = BrandColors.features;
        for (final eyeX in [BrandGeometry.leftEyeX, BrandGeometry.rightEyeX]) {
            final center = Offset(
                size.width * eyeX,
                size.height * BrandGeometry.eyeY,
            );
            final radius = size.width * BrandGeometry.eyeRadius;
            canvas.drawCircle(center, radius, eyePaint);
            if (simplified) {
                continue;
            }
            final highlight = Paint()..color = BrandColors.face;
            canvas.drawCircle(
                center.translate(
                    radius * BrandGeometry.eyeHighlightOffset,
                    -radius * BrandGeometry.eyeHighlightOffset,
                ),
                size.width * BrandGeometry.eyeHighlightRadius,
                highlight,
            );
            canvas.drawCircle(
                center.translate(
                    radius * BrandGeometry.eyeHighlightSmallOffsetX,
                    radius * BrandGeometry.eyeHighlightSmallOffsetY,
                ),
                size.width * BrandGeometry.eyeHighlightSmallRadius,
                highlight,
            );
        }
    }

    /// ω 猫嘴（简化态退化为单弧笑嘴）。
    void _drawMouth(Canvas canvas, Size size) {
        final stroke = _stroke(
            BrandColors.features,
            size,
            simplified ? BrandGeometry.smileStroke : BrandGeometry.mouthStroke,
        );
        if (simplified) {
            final smile = Path()
                ..moveTo(
                    size.width * BrandGeometry.smileStartX,
                    size.height * BrandGeometry.smileY,
                )
                ..quadraticBezierTo(
                    size.width * BrandGeometry.smileControlX,
                    size.height * BrandGeometry.smileControlY,
                    size.width * BrandGeometry.smileEndX,
                    size.height * BrandGeometry.smileY,
                );
            canvas.drawPath(smile, stroke);
            return;
        }
        for (final mirrored in [false, true]) {
            double x(double value) =>
                size.width * (mirrored ? 1 - value : value);
            double y(double value) => size.height * value;
            final lobe = Path()
                ..moveTo(x(BrandGeometry.mouthArmX), y(BrandGeometry.mouthArmY))
                ..cubicTo(
                    x(BrandGeometry.mouthFootControlX),
                    y(BrandGeometry.mouthFootControlY),
                    x(BrandGeometry.mouthFootControl2X),
                    y(BrandGeometry.mouthFootControl2Y),
                    x(BrandGeometry.mouthFootX),
                    y(BrandGeometry.mouthFootY),
                )
                ..quadraticBezierTo(
                    x(BrandGeometry.mouthJoinControlX),
                    y(BrandGeometry.mouthJoinControlY),
                    x(BrandGeometry.mouthJoinX),
                    y(BrandGeometry.mouthJoinY),
                );
            canvas.drawPath(lobe, stroke);
        }
    }

    /// 冰蓝腮红（60% 透明度）。
    void _drawBlush(Canvas canvas, Size size) {
        final blushPaint = Paint()
            ..color = BrandColors.gradientEnd.withValues(alpha: 0.6);
        for (final blushX in [
            BrandGeometry.blushLeftX,
            BrandGeometry.blushRightX,
        ]) {
            final oval = Rect.fromCenter(
                center: Offset(
                    size.width * blushX,
                    size.height * BrandGeometry.blushY,
                ),
                width: size.width * BrandGeometry.blushRadiusX * 2,
                height: size.height * BrandGeometry.blushRadiusY * 2,
            );
            canvas.drawOval(oval, blushPaint);
        }
    }

    /// 白色呆毛：头顶向右上弯出的圆头 S 曲线。
    void _drawAhoge(Canvas canvas, Size size) {
        double x(double value) => size.width * value;
        double y(double value) => size.height * value;
        final path = Path()
            ..moveTo(x(BrandGeometry.ahogeStartX), y(BrandGeometry.ahogeStartY))
            ..cubicTo(
                x(BrandGeometry.ahogeControl1X),
                y(BrandGeometry.ahogeControl1Y),
                x(BrandGeometry.ahogeControl2X),
                y(BrandGeometry.ahogeControl2Y),
                x(BrandGeometry.ahogeMidX),
                y(BrandGeometry.ahogeMidY),
            )
            ..cubicTo(
                x(BrandGeometry.ahogeControl3X),
                y(BrandGeometry.ahogeControl3Y),
                x(BrandGeometry.ahogeControl4X),
                y(BrandGeometry.ahogeControl4Y),
                x(BrandGeometry.ahogeEndX),
                y(BrandGeometry.ahogeEndY),
            );
        canvas.drawPath(path, _stroke(BrandColors.face, size, BrandGeometry.ahogeStroke));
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
