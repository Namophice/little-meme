import '../../../app/l10n/generated/app_localizations.dart';

/// 标签固定色板（D-M3-07）：10 个预设 ARGB + 无颜色（NULL），不随主题变化。
enum TagColorOption {
    none(null),
    orange(0xFFFF7A45), // 暖橙
    pink(0xFFF06292), // 樱粉
    berry(0xFFE5484D), // 莓红
    amber(0xFFE8A33D), // 琥珀
    yellow(0xFFEAB308), // 明黄
    green(0xFF22C55E), // 森绿
    mint(0xFF26B5A5), // 薄荷
    cyan(0xFF4C9EEB), // 天青
    iris(0xFF7C6BF2), // 鸢尾
    graphite(0xFF6E7480); // 石墨

    const TagColorOption(this.argb);

    /// 写入 `tags.color` 的 ARGB；`none` 为 NULL（UI 显示主题 outline 灰点）。
    final int? argb;

    /// 按存储色值反查选项；未知色值（历史数据）归为「无颜色」。
    static TagColorOption fromArgb(int? argb) {
        for (final option in TagColorOption.values) {
            if (option.argb == argb) {
                return option;
            }
        }
        return TagColorOption.none;
    }

    String label(AppLocalizations l10n) {
        return switch (this) {
            TagColorOption.none => l10n.tagColorNone,
            TagColorOption.orange => l10n.tagColorOrange,
            TagColorOption.pink => l10n.tagColorPink,
            TagColorOption.berry => l10n.tagColorBerry,
            TagColorOption.amber => l10n.tagColorAmber,
            TagColorOption.yellow => l10n.tagColorYellow,
            TagColorOption.green => l10n.tagColorGreen,
            TagColorOption.mint => l10n.tagColorMint,
            TagColorOption.cyan => l10n.tagColorCyan,
            TagColorOption.iris => l10n.tagColorIris,
            TagColorOption.graphite => l10n.tagColorGraphite,
        };
    }
}
