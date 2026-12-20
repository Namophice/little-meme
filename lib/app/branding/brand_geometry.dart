/// 品牌标志的归一化几何；Flutter 与离线图标生成共用，避免构图漂移。
///
/// 构图为蓝白萌系小猫脸（D-V11/D-V13，规格见 docs/design/visual-refresh-2.md §7.2）：
/// 蓝白渐变底板 + 白色圆脸 + 天蓝双耳与头顶条带 + 动漫眼 + ω 猫嘴 + 冰蓝腮红 + 白色呆毛。
abstract final class BrandGeometry {
    static const canvasSize = 1024.0;
    static const cornerRadius = 0.22;
    static const simplifiedMaxSize = 32.0;
    static const ahogeMinSize = 48.0;

    /// 白色圆脸：约 62% 画布宽，居中略下沉。
    static const faceCenterX = 0.50;
    static const faceCenterY = 0.56;
    static const faceRadius = 0.31;

    /// 头顶条带（毛色）发际线：二次贝塞尔，向下微垂的弧。
    static const hairlineStartX = 0.20;
    static const hairlineStartY = 0.335;
    static const hairlineControlX = 0.50;
    static const hairlineControlY = 0.435;
    static const hairlineEndX = 0.80;
    static const hairlineEndY = 0.335;

    /// 双耳三角（尖端、外侧根、内侧根）；右耳为 x 镜像。
    static const leftEarTipX = 0.245;
    static const leftEarTipY = 0.075;
    static const leftEarOuterX = 0.21;
    static const leftEarOuterY = 0.42;
    static const leftEarInnerX = 0.47;
    static const leftEarInnerY = 0.27;

    /// 内耳（冰蓝）三角；右耳为 x 镜像。
    static const leftInnerEarTipX = 0.275;
    static const leftInnerEarTipY = 0.155;
    static const leftInnerEarOuterX = 0.245;
    static const leftInnerEarOuterY = 0.355;
    static const leftInnerEarInnerX = 0.415;
    static const leftInnerEarInnerY = 0.265;

    /// 动漫眼：眼距约脸宽 46%。
    static const leftEyeX = 0.3575;
    static const rightEyeX = 0.6425;
    static const eyeY = 0.50;
    static const eyeRadius = 0.055;

    /// 双白高光：右上大、左下小（偏移与半径均相对眼半径）。
    static const eyeHighlightRadius = 0.020;
    static const eyeHighlightOffset = 0.35;
    static const eyeHighlightSmallRadius = 0.010;
    static const eyeHighlightSmallOffsetX = -0.32;
    static const eyeHighlightSmallOffsetY = 0.40;

    /// ω 猫嘴：圆头描边，左右两瓣在中心汇合；右瓣为 x 镜像。
    static const mouthStroke = 0.022;
    static const mouthArmX = 0.455;
    static const mouthArmY = 0.62;
    static const mouthFootControlX = 0.415;
    static const mouthFootControlY = 0.66;
    static const mouthFootControl2X = 0.435;
    static const mouthFootControl2Y = 0.71;
    static const mouthFootX = 0.475;
    static const mouthFootY = 0.68;
    static const mouthJoinControlX = 0.50;
    static const mouthJoinControlY = 0.65;
    static const mouthJoinX = 0.50;
    static const mouthJoinY = 0.64;

    /// 简化态单弧笑嘴。
    static const smileStartX = 0.435;
    static const smileY = 0.645;
    static const smileControlX = 0.50;
    static const smileControlY = 0.712;
    static const smileEndX = 0.565;
    static const smileStroke = 0.026;

    /// 冰蓝腮红椭圆（60% 透明度）。
    static const blushY = 0.66;
    static const blushLeftX = 0.325;
    static const blushRightX = 0.675;
    static const blushRadiusX = 0.052;
    static const blushRadiusY = 0.036;

    /// 白色呆毛：头顶向右上弯出的圆头 S 曲线。
    static const ahogeStroke = 0.042;
    static const ahogeStartX = 0.50;
    static const ahogeStartY = 0.26;
    static const ahogeControl1X = 0.515;
    static const ahogeControl1Y = 0.135;
    static const ahogeControl2X = 0.615;
    static const ahogeControl2Y = 0.155;
    static const ahogeMidX = 0.635;
    static const ahogeMidY = 0.085;
    static const ahogeControl3X = 0.655;
    static const ahogeControl3Y = 0.035;
    static const ahogeControl4X = 0.735;
    static const ahogeControl4Y = 0.055;
    static const ahogeEndX = 0.715;
    static const ahogeEndY = 0.125;
}
