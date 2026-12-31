import 'package:prism_ui/icons/icons.dart';

import '../l10n/generated/app_localizations.dart';

enum AppSection { library, settings }

enum AppNavigationItem {
    library,
    importAction,
    settings;

    AppSection? get section => switch (this) {
        AppNavigationItem.library => AppSection.library,
        AppNavigationItem.settings => AppSection.settings,
        AppNavigationItem.importAction => null,
    };

    Glyph get glyph => switch (this) {
        AppNavigationItem.library => _libraryGlyph,
        AppNavigationItem.importAction => _importGlyph,
        AppNavigationItem.settings => _settingsGlyph,
    };

    String label(AppLocalizations l10n) => switch (this) {
        AppNavigationItem.library => l10n.navLibrary,
        AppNavigationItem.importAction => l10n.importTitle,
        AppNavigationItem.settings => l10n.navSettings,
    };
}

// 移除标签入口后桌面主导航保留 表情库 / 导入表情 / 设置（D-TS-01）。
const desktopNavigationItems = <AppNavigationItem>[
    AppNavigationItem.library,
    AppNavigationItem.importAction,
    AppNavigationItem.settings,
];

// 移动底部 dock 精简为 3 项：库 / 导入 / 设置，导入自然居中（D-TS-05）。
const dockNavigationItems = <AppNavigationItem>[
    AppNavigationItem.library,
    AppNavigationItem.importAction,
    AppNavigationItem.settings,
];

const _libraryGlyph = Glyph([
    GlyphBox(3.5, 3.5, 10.5, 10.5, 1.8),
    GlyphBox(13.5, 3.5, 20.5, 10.5, 1.8),
    GlyphBox(3.5, 13.5, 10.5, 20.5, 1.8),
    GlyphBox(13.5, 13.5, 20.5, 20.5, 1.8),
]);

const _importGlyph = Glyph([
    GlyphPolyline([
        GlyphVertex(12, 4),
        GlyphVertex(12, 20),
    ], role: GlyphRole.line),
    GlyphPolyline([
        GlyphVertex(4, 12),
        GlyphVertex(20, 12),
    ], role: GlyphRole.line),
]);

const _settingsGlyph = Glyph([
    GlyphPolyline([
        GlyphVertex(4, 6),
        GlyphVertex(20, 6),
    ], role: GlyphRole.line),
    GlyphPolyline([
        GlyphVertex(4, 12),
        GlyphVertex(20, 12),
    ], role: GlyphRole.line),
    GlyphPolyline([
        GlyphVertex(4, 18),
        GlyphVertex(20, 18),
    ], role: GlyphRole.line),
    GlyphCircle(9, 6, 2.2, role: GlyphRole.detail),
    GlyphCircle(15, 12, 2.2, role: GlyphRole.detail),
    GlyphCircle(8, 18, 2.2, role: GlyphRole.detail),
]);
