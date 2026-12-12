/// 品牌标志的归一化几何；Flutter 与离线图标生成共用，避免构图漂移。
abstract final class BrandGeometry {
    static const canvasSize = 1024.0;
    static const cornerRadius = 0.22;
    static const simplifiedMaxSize = 32.0;
    static const ahogeMinSize = 48.0;

    static const letterStroke = 0.15;
    static const letterX = 0.30;
    static const letterTop = 0.22;
    static const letterBottom = 0.70;
    static const letterRight = 0.72;
    static const letterCorner = 0.62;

    static const leftEyeX = 0.43;
    static const rightEyeX = 0.59;
    static const eyeY = 0.43;
    static const eyeRadius = 0.036;
    static const eyeHighlightRadius = 0.011;

    static const mouthStroke = 0.024;
    static const mouthY = 0.55;
    static const blushY = 0.55;
    static const blushRadius = 0.030;

    static const ahogeStroke = 0.052;
}
