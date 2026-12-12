import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:little_meme/app/branding/brand_geometry.dart';

final _white = img.ColorUint8.rgba(255, 255, 255, 255);
final _face = img.ColorUint8.rgba(58, 36, 24, 255);
final _blush = img.ColorUint8.rgba(255, 154, 162, 140);

void main() {
    if (!File('pubspec.yaml').existsSync()) {
        throw StateError('参数 - 请在 LittleMeme 项目根目录运行图标生成脚本。');
    }

    const androidSizes = <String, int>{
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
    };
    for (final entry in androidSizes.entries) {
        _writePng(
            'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
            entry.value,
        );
    }

    final icoImages = [
        for (final size in [16, 24, 32, 48, 64, 128, 256])
            _renderIcon(size),
    ];
    _writeBytes(
        'windows/runner/resources/app_icon.ico',
        img.IcoEncoder().encodeImages(icoImages),
    );

    for (final size in [192, 512]) {
        _writePng('web/icons/Icon-$size.png', size);
        _writePng(
            'web/icons/Icon-maskable-$size.png',
            size,
            maskable: true,
        );
    }
    _writePng('web/favicon.png', 32);
    _writePng('assets/branding/little_meme_logo.png', 256);

    stdout.writeln('已生成 Android 5 档、Windows ICO 7 档、Web 与 README 品牌图标。');
}

void _writePng(String path, int size, {bool maskable = false}) {
    if (path.trim().isEmpty || size <= 0) {
        throw ArgumentError('参数 - 图标路径不能为空，尺寸必须为正数。');
    }
    final image = _renderIcon(size, maskable: maskable);
    _writeBytes(path, img.PngEncoder().encode(image, singleFrame: true));
}

void _writeBytes(String path, List<int> bytes) {
    final file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes, flush: true);
}

img.Image _renderIcon(int outputSize, {bool maskable = false}) {
    final workingSize = math.max(64, outputSize * 2);
    final rendered = _paintIcon(
        workingSize,
        simplified: outputSize <= BrandGeometry.simplifiedMaxSize,
        contentScale: maskable ? 0.66 : 1,
    );
    if (workingSize == outputSize) {
        return rendered;
    }
    return img.copyResize(
        rendered,
        width: outputSize,
        height: outputSize,
        interpolation: img.Interpolation.cubic,
        linearBlend: true,
    );
}

img.Image _paintIcon(
    int size, {
    required bool simplified,
    required double contentScale,
}) {
    final image = img.Image(
        width: size,
        height: size,
        numChannels: 4,
        backgroundColor: img.ColorUint8.rgba(0, 0, 0, 0),
    );
    _paintBackground(image);
    final canvas = _Canvas(image, contentScale);

    final letter = <_Point>[
        const _Point(BrandGeometry.letterX, BrandGeometry.letterTop),
        const _Point(BrandGeometry.letterX, BrandGeometry.letterCorner),
        ..._quadratic(
            const _Point(BrandGeometry.letterX, BrandGeometry.letterCorner),
            const _Point(BrandGeometry.letterX, BrandGeometry.letterBottom),
            const _Point(0.38, BrandGeometry.letterBottom),
        ),
        const _Point(BrandGeometry.letterRight, BrandGeometry.letterBottom),
    ];
    canvas.stroke(letter, _white, BrandGeometry.letterStroke);

    for (final eyeX in [BrandGeometry.leftEyeX, BrandGeometry.rightEyeX]) {
        final center = _Point(eyeX, BrandGeometry.eyeY);
        canvas.circle(center, BrandGeometry.eyeRadius, _face);
        if (!simplified) {
            canvas.circle(
                _Point(
                    eyeX + BrandGeometry.eyeRadius * 0.32,
                    BrandGeometry.eyeY - BrandGeometry.eyeRadius * 0.32,
                ),
                BrandGeometry.eyeHighlightRadius,
                _white,
            );
        }
    }

    if (simplified) {
        canvas.stroke(
            _quadratic(
                const _Point(0.46, 0.54),
                const _Point(0.51, 0.62),
                const _Point(0.57, 0.54),
            ),
            _face,
            BrandGeometry.mouthStroke,
        );
    } else {
        _drawDetailedFace(canvas);
        if (size >= BrandGeometry.ahogeMinSize) {
            _drawAhoge(canvas);
        }
    }
    return image;
}

void _paintBackground(img.Image image) {
    final size = image.width;
    final radius = BrandGeometry.cornerRadius;
    for (var y = 0; y < size; y++) {
        final ny = y / (size - 1);
        for (var x = 0; x < size; x++) {
            final nx = x / (size - 1);
            if (!_insideSuperellipse(nx, ny, radius)) {
                continue;
            }
            final t = (nx + ny) / 2;
            var red = 255.0;
            var green = 122 + (176 - 122) * t;
            var blue = 69 + (122 - 69) * t;
            final distance = math.sqrt(
                math.pow(nx - 0.08, 2) + math.pow(ny - 0.08, 2),
            );
            final highlight = math.max(0, 1 - distance / 0.7) * 0.12;
            red = red + (255 - red) * highlight;
            green = green + (255 - green) * highlight;
            blue = blue + (255 - blue) * highlight;
            image.setPixel(
                x,
                y,
                img.ColorUint8.rgba(
                    red.round(),
                    green.round(),
                    blue.round(),
                    255,
                ),
            );
        }
    }
}

bool _insideSuperellipse(double x, double y, double radius) {
    final qx = math.max(0, (x - 0.5).abs() - (0.5 - radius));
    final qy = math.max(0, (y - 0.5).abs() - (0.5 - radius));
    if (qx == 0 || qy == 0) {
        return true;
    }
    return math.pow(qx, 4) + math.pow(qy, 4) <= math.pow(radius, 4);
}

void _drawDetailedFace(_Canvas canvas) {
    canvas.stroke(
        _cubic(
            const _Point(0.47, 0.53),
            const _Point(0.43, 0.57),
            const _Point(0.45, 0.62),
            const _Point(0.49, 0.59),
        ),
        _face,
        BrandGeometry.mouthStroke,
    );
    canvas.stroke(
        _quadratic(
            const _Point(0.49, 0.59),
            const _Point(0.515, 0.56),
            const _Point(0.515, 0.55),
        ),
        _face,
        BrandGeometry.mouthStroke,
    );
    canvas.stroke(
        _cubic(
            const _Point(0.56, 0.53),
            const _Point(0.60, 0.57),
            const _Point(0.58, 0.62),
            const _Point(0.54, 0.59),
        ),
        _face,
        BrandGeometry.mouthStroke,
    );
    canvas.stroke(
        _quadratic(
            const _Point(0.54, 0.59),
            const _Point(0.515, 0.56),
            const _Point(0.515, 0.55),
        ),
        _face,
        BrandGeometry.mouthStroke,
    );
    canvas.circle(const _Point(0.39, BrandGeometry.blushY),
        BrandGeometry.blushRadius, _blush);
    canvas.circle(const _Point(0.64, BrandGeometry.blushY),
        BrandGeometry.blushRadius, _blush);
}

void _drawAhoge(_Canvas canvas) {
    canvas.stroke([
        ..._quadratic(
            const _Point(0.30, 0.20),
            const _Point(0.32, 0.07),
            const _Point(0.43, 0.06),
        ),
        ..._quadratic(
            const _Point(0.43, 0.06),
            const _Point(0.49, 0.06),
            const _Point(0.45, 0.14),
        ),
    ], _white, BrandGeometry.ahogeStroke);
}

List<_Point> _quadratic(_Point start, _Point control, _Point end) {
    return [
        for (var index = 1; index <= 16; index++)
            _quadraticAt(start, control, end, index / 16),
    ];
}

_Point _quadraticAt(_Point start, _Point control, _Point end, double t) {
    final inverse = 1 - t;
    return _Point(
        inverse * inverse * start.x +
            2 * inverse * t * control.x +
            t * t * end.x,
        inverse * inverse * start.y +
            2 * inverse * t * control.y +
            t * t * end.y,
    );
}

List<_Point> _cubic(
    _Point start,
    _Point first,
    _Point second,
    _Point end,
) {
    return [
        for (var index = 1; index <= 20; index++)
            _cubicAt(start, first, second, end, index / 20),
    ];
}

_Point _cubicAt(
    _Point start,
    _Point first,
    _Point second,
    _Point end,
    double t,
) {
    final inverse = 1 - t;
    return _Point(
        inverse * inverse * inverse * start.x +
            3 * inverse * inverse * t * first.x +
            3 * inverse * t * t * second.x +
            t * t * t * end.x,
        inverse * inverse * inverse * start.y +
            3 * inverse * inverse * t * first.y +
            3 * inverse * t * t * second.y +
            t * t * t * end.y,
    );
}

class _Canvas {
    const _Canvas(this.image, this.contentScale);

    final img.Image image;
    final double contentScale;

    int _coordinate(double value) {
        final scaled = 0.5 + (value - 0.5) * contentScale;
        return (scaled * (image.width - 1)).round();
    }

    double _width(double normalized) {
        return normalized * (image.width - 1) * contentScale;
    }

    void stroke(List<_Point> points, img.Color color, double width) {
        if (points.isEmpty || width <= 0) {
            throw ArgumentError('参数 - 描边坐标不能为空，线宽必须为正数。');
        }
        final thickness = _width(width);
        for (var index = 1; index < points.length; index++) {
            final previous = points[index - 1];
            final current = points[index];
            img.drawLine(
                image,
                x1: _coordinate(previous.x),
                y1: _coordinate(previous.y),
                x2: _coordinate(current.x),
                y2: _coordinate(current.y),
                color: color,
                thickness: thickness,
                antialias: true,
            );
        }
        for (final point in [points.first, points.last]) {
            circle(point, width / 2, color);
        }
    }

    void circle(_Point center, double radius, img.Color color) {
        img.fillCircle(
            image,
            x: _coordinate(center.x),
            y: _coordinate(center.y),
            radius: math.max(1, _width(radius).round()),
            color: color,
            antialias: true,
        );
    }
}

class _Point {
    const _Point(this.x, this.y);

    final double x;
    final double y;
}
