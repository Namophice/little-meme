import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:little_meme/app/branding/brand_geometry.dart';

/// 品牌固定用色；与 lib/app/branding/brand_colors.dart 保持一致
/// （脚本运行于 Dart VM，不能引用 flutter 的 Color，故本地声明）。
final _fur = img.ColorUint8.rgba(76, 158, 235, 255); // #4C9EEB 天蓝
final _ice = img.ColorUint8.rgba(168, 221, 255, 255); // #A8DDFF 冰蓝
final _features = img.ColorUint8.rgba(30, 79, 163, 255); // #1E4FA3 深蓝
final _white = img.ColorUint8.rgba(255, 255, 255, 255);
final _black = img.ColorUint8.rgba(0, 0, 0, 255);

/// 单色版配色：底板单色，脸与五官反白/镂空（D-V13 规格）。
enum _Tone {
    color,
    monoBlack,
    monoWhite,
}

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
    // M4 托盘图标（FR-M4-05）：tray_manager 以 LoadImage(IMAGE_ICON) 加载，
    // 须为 flutter_assets 内的 .ico 资产。
    _writeBytes(
        'assets/branding/little_meme_tray.ico',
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
    _writePng(
        'assets/branding/little_meme_logo_mono_black.png',
        256,
        tone: _Tone.monoBlack,
    );
    _writePng(
        'assets/branding/little_meme_logo_mono_white.png',
        256,
        tone: _Tone.monoWhite,
    );

    // macOS 应用图标（16/32/64/128/256/512/1024 各档，复用 _renderIcon；
    // Contents.json 里 16@2x/32@1x 共用 32、128@2x/256@1x 共用 256、
    // 256@2x/512@1x 共用 512、512@2x 用 1024）。
    for (final size in [16, 32, 64, 128, 256, 512, 1024]) {
        _writePng(
            'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$size.png',
            size,
        );
    }

    stdout.writeln(
        '已生成 Android 5 档、Windows ICO 7 档、Web、macOS AppIcon、README 徽标与单色版品牌图标。',
    );
}

void _writePng(
    String path,
    int size, {
    bool maskable = false,
    _Tone tone = _Tone.color,
}) {
    if (path.trim().isEmpty || size <= 0) {
        throw ArgumentError('参数 - 图标路径不能为空，尺寸必须为正数。');
    }
    final image = _renderIcon(size, maskable: maskable, tone: tone);
    _writeBytes(path, img.PngEncoder().encode(image, singleFrame: true));
}

void _writeBytes(String path, List<int> bytes) {
    final file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes, flush: true);
}

img.Image _renderIcon(
    int outputSize, {
    bool maskable = false,
    _Tone tone = _Tone.color,
}) {
    if (outputSize <= 0) {
        throw ArgumentError('参数 - 图标尺寸必须为正数。');
    }
    final workingSize = math.max(64, outputSize * 2);
    final simplified = outputSize <= BrandGeometry.simplifiedMaxSize;
    final rendered = _paintIcon(
        workingSize,
        simplified: simplified,
        contentScale: maskable ? 0.66 : 1,
        tone: tone,
        showAhoge: !simplified && outputSize >= BrandGeometry.ahogeMinSize,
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

/// 逐像素分层合成；工作分辨率取 2 倍再缩回，借下采样抗锯齿。
img.Image _paintIcon(
    int size, {
    required bool simplified,
    required double contentScale,
    required _Tone tone,
    required bool showAhoge,
}) {
    final image = img.Image(
        width: size,
        height: size,
        numChannels: 4,
        backgroundColor: img.ColorUint8.rgba(0, 0, 0, 0),
    );
    for (var y = 0; y < size; y++) {
        final ny = y / (size - 1);
        for (var x = 0; x < size; x++) {
            final nx = x / (size - 1);
            if (!_insideSuperellipse(nx, ny, BrandGeometry.cornerRadius)) {
                continue;
            }
            var color = _backgroundAt(nx, ny, tone);
            // maskable 前景收缩到 66% 安全区：内容坐标系以中心为原点缩放。
            final sx = 0.5 + (nx - 0.5) / contentScale;
            final sy = 0.5 + (ny - 0.5) / contentScale;
            color = _contentAt(
                sx,
                sy,
                color,
                simplified: simplified,
                tone: tone,
            );
            image.setPixel(x, y, color);
        }
    }
    _paintFeatures(
        image,
        contentScale: contentScale,
        simplified: simplified,
        tone: tone,
        showAhoge: showAhoge,
    );
    return image;
}

/// 底板：135° 蓝白渐变 + 左上 12% 白色内高光；单色版为纯色。
img.Color _backgroundAt(double nx, double ny, _Tone tone) {
    if (tone != _Tone.color) {
        return tone == _Tone.monoBlack ? _black : _white;
    }
    final t = (nx + ny) / 2;
    var red = 76.0 + (168 - 76) * t;
    var green = 158.0 + (221 - 158) * t;
    var blue = 235.0 + (255 - 235) * t;
    final distance = math.sqrt(
        math.pow(nx - 0.08, 2) + math.pow(ny - 0.08, 2),
    );
    final highlight = math.max(0, 1 - distance / 0.7) * 0.12;
    red = red + (255 - red) * highlight;
    green = green + (255 - green) * highlight;
    blue = blue + (255 - blue) * highlight;
    return img.ColorUint8.rgba(red.round(), green.round(), blue.round(), 255);
}

/// 前景分层：脸 → 头顶条带 → 双耳 → 内耳 → 腮红。
img.Color _contentAt(
    double sx,
    double sy,
    img.Color base, {
    required bool simplified,
    required _Tone tone,
}) {
    final silhouette = tone == _Tone.monoBlack ? _white : _black;
    final fur = tone == _Tone.color ? _fur : silhouette;
    final inFace = _insideCircle(
        sx,
        sy,
        BrandGeometry.faceCenterX,
        BrandGeometry.faceCenterY,
        BrandGeometry.faceRadius,
    );
    var color = base;
    if (inFace) {
        color = tone == _Tone.color ? _white : silhouette;
    }
    if (inFace && sy < _hairlineY(sx)) {
        color = fur;
    }
    if (_insideEar(sx, sy)) {
        color = fur;
    }
    if (!simplified && tone == _Tone.color && _insideInnerEar(sx, sy)) {
        color = _ice;
    }
    if (!simplified && _insideBlush(sx, sy)) {
        color = tone == _Tone.color ? _blend(color, _ice, 0.6) : base;
    }
    return color;
}

/// 眼、嘴、呆毛（含高光）；用矢量图元绘制，最后压在分层结果之上。
void _paintFeatures(
    img.Image image, {
    required double contentScale,
    required bool simplified,
    required _Tone tone,
    required bool showAhoge,
}) {
    final canvas = _Canvas(image, contentScale);
    final mono = tone != _Tone.color;
    final eyeColor = mono
        ? (tone == _Tone.monoBlack ? _black : _white)
        : _features;
    final highlightColor = mono
        ? (tone == _Tone.monoBlack ? _white : _black)
        : _white;
    for (final eyeX in [BrandGeometry.leftEyeX, BrandGeometry.rightEyeX]) {
        canvas.circle(
            _Point(eyeX, BrandGeometry.eyeY),
            BrandGeometry.eyeRadius,
            eyeColor,
        );
        if (simplified) {
            continue;
        }
        canvas.circle(
            _Point(
                eyeX +
                    BrandGeometry.eyeRadius *
                        BrandGeometry.eyeHighlightOffset,
                BrandGeometry.eyeY -
                    BrandGeometry.eyeRadius *
                        BrandGeometry.eyeHighlightOffset,
            ),
            BrandGeometry.eyeHighlightRadius,
            highlightColor,
        );
        canvas.circle(
            _Point(
                eyeX +
                    BrandGeometry.eyeRadius *
                        BrandGeometry.eyeHighlightSmallOffsetX,
                BrandGeometry.eyeY +
                    BrandGeometry.eyeRadius *
                        BrandGeometry.eyeHighlightSmallOffsetY,
            ),
            BrandGeometry.eyeHighlightSmallRadius,
            highlightColor,
        );
    }

    if (simplified) {
        canvas.stroke(
            _quadratic(
                const _Point(BrandGeometry.smileStartX, BrandGeometry.smileY),
                const _Point(
                    BrandGeometry.smileControlX,
                    BrandGeometry.smileControlY,
                ),
                const _Point(BrandGeometry.smileEndX, BrandGeometry.smileY),
            ),
            eyeColor,
            BrandGeometry.smileStroke,
        );
    } else {
        for (final mirrored in [false, true]) {
            double x(double value) => mirrored ? 1 - value : value;
            final points = <_Point>[
                ..._cubic(
                    _Point(x(BrandGeometry.mouthArmX), BrandGeometry.mouthArmY),
                    _Point(
                        x(BrandGeometry.mouthFootControlX),
                        BrandGeometry.mouthFootControlY,
                    ),
                    _Point(
                        x(BrandGeometry.mouthFootControl2X),
                        BrandGeometry.mouthFootControl2Y,
                    ),
                    _Point(
                        x(BrandGeometry.mouthFootX),
                        BrandGeometry.mouthFootY,
                    ),
                ),
                ..._quadratic(
                    _Point(
                        x(BrandGeometry.mouthFootX),
                        BrandGeometry.mouthFootY,
                    ),
                    const _Point(
                        BrandGeometry.mouthJoinControlX,
                        BrandGeometry.mouthJoinControlY,
                    ),
                    const _Point(
                        BrandGeometry.mouthJoinX,
                        BrandGeometry.mouthJoinY,
                    ),
                ),
            ];
            canvas.stroke(points, eyeColor, BrandGeometry.mouthStroke);
        }
    }

    if (showAhoge) {
        final ahoge = <_Point>[
            ..._cubic(
                const _Point(
                    BrandGeometry.ahogeStartX,
                    BrandGeometry.ahogeStartY,
                ),
                const _Point(
                    BrandGeometry.ahogeControl1X,
                    BrandGeometry.ahogeControl1Y,
                ),
                const _Point(
                    BrandGeometry.ahogeControl2X,
                    BrandGeometry.ahogeControl2Y,
                ),
                const _Point(BrandGeometry.ahogeMidX, BrandGeometry.ahogeMidY),
            ),
            ..._cubic(
                const _Point(BrandGeometry.ahogeMidX, BrandGeometry.ahogeMidY),
                const _Point(
                    BrandGeometry.ahogeControl3X,
                    BrandGeometry.ahogeControl3Y,
                ),
                const _Point(
                    BrandGeometry.ahogeControl4X,
                    BrandGeometry.ahogeControl4Y,
                ),
                const _Point(BrandGeometry.ahogeEndX, BrandGeometry.ahogeEndY),
            ),
        ];
        canvas.stroke(
            ahoge,
            mono ? highlightColor : _white,
            BrandGeometry.ahogeStroke,
        );
    }
}

img.Color _blend(img.Color under, img.Color over, double opacity) {
    return img.ColorUint8.rgba(
        (under.r + (over.r - under.r) * opacity).round(),
        (under.g + (over.g - under.g) * opacity).round(),
        (under.b + (over.b - under.b) * opacity).round(),
        255,
    );
}

bool _insideSuperellipse(double x, double y, double radius) {
    final qx = math.max(0, (x - 0.5).abs() - (0.5 - radius));
    final qy = math.max(0, (y - 0.5).abs() - (0.5 - radius));
    if (qx == 0 || qy == 0) {
        return true;
    }
    return math.pow(qx, 4) + math.pow(qy, 4) <= math.pow(radius, 4);
}

bool _insideCircle(double x, double y, double cx, double cy, double radius) {
    final dx = x - cx;
    final dy = y - cy;
    return dx * dx + dy * dy <= radius * radius;
}

/// 发际线二次贝塞尔在 x 处的 y 值（x 关于 t 线性，解一元二次回代）。
double _hairlineY(double x) {
    const x0 = BrandGeometry.hairlineStartX;
    const xc = BrandGeometry.hairlineControlX;
    const x1 = BrandGeometry.hairlineEndX;
    final a = x0 - 2 * xc + x1;
    final b = 2 * (xc - x0);
    final c = x0 - x;
    double t;
    if (a.abs() < 1e-9) {
        t = b == 0 ? 0 : -c / b;
    } else {
        final discriminant = b * b - 4 * a * c;
        t = discriminant < 0
            ? 0
            : (-b + math.sqrt(discriminant)) / (2 * a);
    }
    t = t.clamp(0.0, 1.0);
    final inverse = 1 - t;
    return inverse * inverse * BrandGeometry.hairlineStartY +
        2 * inverse * t * BrandGeometry.hairlineControlY +
        t * t * BrandGeometry.hairlineEndY;
}

/// 命中左/右耳返回 true（右耳为 x 镜像）。
bool _insideEar(double x, double y) {
    return _insideTriangle(
            x,
            y,
            BrandGeometry.leftEarTipX,
            BrandGeometry.leftEarTipY,
            BrandGeometry.leftEarOuterX,
            BrandGeometry.leftEarOuterY,
            BrandGeometry.leftEarInnerX,
            BrandGeometry.leftEarInnerY,
        ) ||
        _insideTriangle(
            x,
            y,
            1 - BrandGeometry.leftEarTipX,
            BrandGeometry.leftEarTipY,
            1 - BrandGeometry.leftEarOuterX,
            BrandGeometry.leftEarOuterY,
            1 - BrandGeometry.leftEarInnerX,
            BrandGeometry.leftEarInnerY,
        );
}

bool _insideInnerEar(double x, double y) {
    return _insideTriangle(
            x,
            y,
            BrandGeometry.leftInnerEarTipX,
            BrandGeometry.leftInnerEarTipY,
            BrandGeometry.leftInnerEarOuterX,
            BrandGeometry.leftInnerEarOuterY,
            BrandGeometry.leftInnerEarInnerX,
            BrandGeometry.leftInnerEarInnerY,
        ) ||
        _insideTriangle(
            x,
            y,
            1 - BrandGeometry.leftInnerEarTipX,
            BrandGeometry.leftInnerEarTipY,
            1 - BrandGeometry.leftInnerEarOuterX,
            BrandGeometry.leftInnerEarOuterY,
            1 - BrandGeometry.leftInnerEarInnerX,
            BrandGeometry.leftInnerEarInnerY,
        );
}

bool _insideBlush(double x, double y) {
    for (final cx in [
        BrandGeometry.blushLeftX,
        BrandGeometry.blushRightX,
    ]) {
        final dx = (x - cx) / BrandGeometry.blushRadiusX;
        final dy = (y - BrandGeometry.blushY) / BrandGeometry.blushRadiusY;
        if (dx * dx + dy * dy <= 1) {
            return true;
        }
    }
    return false;
}

bool _insideTriangle(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
    double cx,
    double cy,
) {
    final d1 = _sign(px, py, ax, ay, bx, by);
    final d2 = _sign(px, py, bx, by, cx, cy);
    final d3 = _sign(px, py, cx, cy, ax, ay);
    final hasNeg = d1 < 0 || d2 < 0 || d3 < 0;
    final hasPos = d1 > 0 || d2 > 0 || d3 > 0;
    return !(hasNeg && hasPos);
}

double _sign(double px, double py, double ax, double ay, double bx, double by) {
    return (px - bx) * (ay - by) - (ax - bx) * (py - by);
}

List<_Point> _quadratic(_Point start, _Point control, _Point end) {
    return [
        for (var index = 1; index <= 32; index++)
            _quadraticAt(start, control, end, index / 32),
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
        for (var index = 1; index <= 48; index++)
            _cubicAt(start, first, second, end, index / 48),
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
        // 沿采样点密集戳圆盘形成胶囊描边；drawLine 的粗线渲染会产生条纹。
        final radius = width / 2;
        for (var index = 0; index < points.length; index++) {
            final current = points[index];
            circle(current, radius, color);
            if (index > 0) {
                final previous = points[index - 1];
                circle(
                    _Point(
                        (previous.x + current.x) / 2,
                        (previous.y + current.y) / 2,
                    ),
                    radius,
                    color,
                );
            }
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
