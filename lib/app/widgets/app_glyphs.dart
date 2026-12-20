import 'package:prism_ui/icons/icons.dart';

/// 应用共享 Glyph：侧栏与库页瓦片共用的星形 / 未打标签，以及 M3 随机抽取
/// 的骰子图标（`Glyphs.*` 无对应形状，按导航图标同款路径画法自绘）。
const appStarGlyph = Glyph([
    GlyphPolyline([
        GlyphVertex(12, 3),
        GlyphVertex(14.8, 8.7),
        GlyphVertex(21, 9.6),
        GlyphVertex(16.5, 14),
        GlyphVertex(17.6, 20.2),
        GlyphVertex(12, 17.2),
        GlyphVertex(6.4, 20.2),
        GlyphVertex(7.5, 14),
        GlyphVertex(3, 9.6),
        GlyphVertex(9.2, 8.7),
    ], closed: true),
]);

const appUntaggedGlyph = Glyph([
    GlyphCircle(12, 12, 8.5),
    GlyphPolyline([
        GlyphVertex(6, 18),
        GlyphVertex(18, 6),
    ], role: GlyphRole.line),
]);

/// 骰子：五点面，语义上表达「随机一张」。
const appRandomGlyph = Glyph([
    GlyphBox(3.5, 3.5, 20.5, 20.5, 4.5),
    GlyphCircle(8.2, 8.2, 1.5, solid: true),
    GlyphCircle(15.8, 8.2, 1.5, solid: true),
    GlyphCircle(12, 12, 1.5, solid: true),
    GlyphCircle(8.2, 15.8, 1.5, solid: true),
    GlyphCircle(15.8, 15.8, 1.5, solid: true),
]);

/// 标签：与导航栏标签页同款轮廓，供右键菜单等复用。
const appTagGlyph = Glyph([
    GlyphPolyline([
        GlyphVertex(3.5, 4),
        GlyphVertex(11.5, 4, 1.2),
        GlyphVertex(20.5, 13),
        GlyphVertex(13, 20.5, 1.2),
        GlyphVertex(3.5, 11.5),
    ], closed: true),
    GlyphCircle(8, 8.5, 1.5, role: GlyphRole.detail),
]);

/// 合并：两条路径汇入一条带箭头的主线，供「合并标签」窄屏图标使用
/// （`Glyphs.*` 无对应形状，按导航图标同款路径画法自绘）。
const appMergeGlyph = Glyph([
    GlyphPolyline([
        GlyphVertex(4, 5.5),
        GlyphVertex(11, 12.5),
        GlyphVertex(4, 19.5),
    ], role: GlyphRole.line),
    GlyphPolyline([
        GlyphVertex(11, 12.5),
        GlyphVertex(20, 12.5),
    ], role: GlyphRole.line),
    GlyphPolyline([
        GlyphVertex(16.5, 9),
        GlyphVertex(20, 12.5),
        GlyphVertex(16.5, 16),
    ], role: GlyphRole.line),
]);
