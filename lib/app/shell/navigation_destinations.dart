import 'package:prism_ui/icons/icons.dart';

import '../l10n/generated/app_localizations.dart';

enum AppSection { library, tags, settings }

enum AppNavigationItem {
    library,
    importAction,
    tags,
    settings;

    AppSection? get section => switch (this) {
        AppNavigationItem.library => AppSection.library,
        AppNavigationItem.tags => AppSection.tags,
        AppNavigationItem.settings => AppSection.settings,
        AppNavigationItem.importAction => null,
    };

    Glyph get glyph => switch (this) {
        AppNavigationItem.library => _libraryGlyph,
        AppNavigationItem.importAction => _importGlyph,
        AppNavigationItem.tags => _tagGlyph,
        AppNavigationItem.settings => _settingsGlyph,
    };

    String label(AppLocalizations l10n) => switch (this) {
        AppNavigationItem.library => l10n.navLibrary,
        AppNavigationItem.importAction => l10n.importTitle,
        AppNavigationItem.tags => l10n.navTags,
        AppNavigationItem.settings => l10n.navSettings,
    };
}

const desktopNavigationItems = <AppNavigationItem>[
    AppNavigationItem.library,
    AppNavigationItem.importAction,
    AppNavigationItem.tags,
    AppNavigationItem.settings,
];

const dockNavigationItems = <AppNavigationItem>[
    AppNavigationItem.library,
    AppNavigationItem.tags,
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

const _tagGlyph = Glyph([
    GlyphPolyline([
        GlyphVertex(3.5, 4),
        GlyphVertex(11.5, 4, 1.2),
        GlyphVertex(20.5, 13),
        GlyphVertex(13, 20.5, 1.2),
        GlyphVertex(3.5, 11.5),
    ], closed: true),
    GlyphCircle(8, 8.5, 1.5, role: GlyphRole.detail),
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
