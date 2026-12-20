import 'package:flutter/widgets.dart';

/// 一套只允许通过 ID 选择的主题色预设。
@immutable
class ThemePreset {
    const ThemePreset({
        required this.id,
        required this.nameKey,
        required this.seedColor,
        this.isDefault = false,
    });

    final String id;
    final String nameKey;
    final Color seedColor;
    final bool isDefault;

    static const warmOrange = ThemePreset(
        id: 'warmOrange',
        nameKey: 'themeColorWarmOrange',
        seedColor: Color(0xFFFF7A45),
    );
    static const sakura = ThemePreset(
        id: 'sakura',
        nameKey: 'themeColorSakura',
        seedColor: Color(0xFFF06292),
    );
    static const berry = ThemePreset(
        id: 'berry',
        nameKey: 'themeColorBerry',
        seedColor: Color(0xFFE5484D),
    );
    static const amber = ThemePreset(
        id: 'amber',
        nameKey: 'themeColorAmber',
        seedColor: Color(0xFFE8A33D),
    );
    static const mint = ThemePreset(
        id: 'mint',
        nameKey: 'themeColorMint',
        seedColor: Color(0xFF26B5A5),
    );
    static const sky = ThemePreset(
        id: 'sky',
        nameKey: 'themeColorSky',
        seedColor: Color(0xFF4C9EEB),
        isDefault: true,
    );
    static const iris = ThemePreset(
        id: 'iris',
        nameKey: 'themeColorIris',
        seedColor: Color(0xFF7C6BF2),
    );
    static const graphite = ThemePreset(
        id: 'graphite',
        nameKey: 'themeColorGraphite',
        seedColor: Color(0xFF6E7480),
    );

    static const values = <ThemePreset>[
        warmOrange,
        sakura,
        berry,
        amber,
        mint,
        sky,
        iris,
        graphite,
    ];

    /// 默认预设取天青（D-V12/D-V14）：与蓝白 Logo 同色系；
    /// 已保存 `settings.theme_color` 的用户不迁移，仅键缺失/未知时落到这里。
    static const defaultPreset = sky;

    static ThemePreset byId(String? id) {
        for (final preset in values) {
            if (preset.id == id) {
                return preset;
            }
        }
        return defaultPreset;
    }
}
