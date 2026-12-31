import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/fonts/font_app_providers.dart';
import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/fonts/font_family_info.dart';
import '../../../core/fonts/font_preference.dart';
import '../../../core/fonts/font_providers.dart';
import '../../settings/application/settings_controller.dart';
import 'font_ui_helpers.dart';

/// 字体选择面板：预览 + 搜索 + 语言覆盖过滤 + 开发者/通用字体分组
/// （FR-F03 / D-F13）。
///
/// 选中列表项即时更新预览（懒加载注册对应字体文件）；
/// 最终确认由外部完成（引导页“下一步” / 对话框“使用此字体”）。
class FontPickerPanel extends ConsumerStatefulWidget {
  const FontPickerPanel({
    super.key,
    required this.onSelectionChanged,
    this.initialPreference,
    this.itemSpacing = 0,
  }) : assert(itemSpacing >= 0, '参数 - itemSpacing 不能为负数');

  final ValueChanged<FontFamilyInfo> onSelectionChanged;

  /// 初始选中项；null 时使用当前活动字体。
  final FontPreference? initialPreference;

  /// 相邻字体列表项之间的垂直间距（FR-V20-01 / D-V20-04）。
  /// 默认 0 保持既有紧凑布局，仅首启引导页传入 8。
  final double itemSpacing;

  @override
  ConsumerState<FontPickerPanel> createState() => _FontPickerPanelState();
}

class _FontPickerPanelState extends ConsumerState<FontPickerPanel> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedId = '';
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPreference;
    if (initial != null) {
      _selectedId = FontFamilyInfo.idOf(initial.source, initial.family);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _select(FontFamilyInfo item) {
    setState(() => _selectedId = item.id);
    widget.onSelectionChanged(item);
    // 懒加载：选中即注册对应字体文件，让预览立即生效（FR-F05）。
    if (item.isBundled) {
      unawaited(
        ref.read(activeFontControllerProvider.notifier).preloadFont(item),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final catalog = ref.watch(fontCatalogProvider);
    final loading = ref.watch(bundledFontsProvider).isLoading;
    final locale = ref.watch(settingsControllerProvider).locale;
    final active = ref.watch(activeFontControllerProvider).preference;

    var selected = catalog.findBy(source: active.source, family: active.family);
    if (_selectedId.isNotEmpty) {
      selected = catalog.itemById(_selectedId) ?? selected;
    }
    if (catalog.items.isNotEmpty) {
      selected ??= catalog.items.first;
    }

    final visible = catalog.visible(
      languageCode: locale,
      showAll: _showAll,
      query: _searchController.text,
    );
    final bundledVisible = visible.where((item) => item.isBundled).toList();
    final genericVisible = visible.where((item) => !item.isBundled).toList();

    final listChildren = <Widget>[];
    final itemSpacing = widget.itemSpacing;
    if (bundledVisible.isNotEmpty) {
      listChildren.add(_sectionHeader(theme, l10n.fontSectionBundled));
      for (var index = 0; index < bundledVisible.length; index++) {
        if (index > 0 && itemSpacing > 0) {
          listChildren.add(SizedBox(height: itemSpacing));
        }
        final item = bundledVisible[index];
        listChildren.add(
          _FontTile(
            item: item,
            locale: locale,
            selected: item.id == selected?.id,
            onTap: () => _select(item),
          ),
        );
      }
    }
    if (genericVisible.isNotEmpty) {
      listChildren.add(_sectionHeader(theme, l10n.fontSectionGeneric));
      for (var index = 0; index < genericVisible.length; index++) {
        if (index > 0 && itemSpacing > 0) {
          listChildren.add(SizedBox(height: itemSpacing));
        }
        final item = genericVisible[index];
        listChildren.add(
          _FontTile(
            item: item,
            locale: locale,
            selected: item.id == selected?.id,
            onTap: () => _select(item),
          ),
        );
      }
    }

    // 可滚动布局：小窗口（首启移动端 / 测试视口）下整体滚动，
    // 空间充足时与固定布局无异，避免 RenderFlex 溢出。
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _FontPreviewCard(item: selected, locale: locale),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SearchField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              hintText: l10n.fontSearchHint,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: PressRegion(
            onTap: () => setState(() => _showAll = !_showAll),
            child: ListRow(
              title: Text(l10n.fontShowAll),
              subtitle: Text(l10n.fontShowAllHint),
              padding: EdgeInsets.zero,
              trailing: Switch(
                value: _showAll,
                onChanged: (value) => setState(() => _showAll = value),
              ),
            ),
          ),
        ),
        if (loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: ActivityIndicator()),
            ),
          )
        else if (visible.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text(l10n.fontNoMatch)),
            ),
          )
        else
          // 列表规模小（内置 + 通用族），一次性构建即可，也便于测试断言。
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: listChildren,
            ),
          ),
      ],
    );
  }

  Widget _sectionHeader(ThemeData theme, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      title,
      style: AppTextStyle.subheadline
          .of(context, emphasized: true)
          .copyWith(color: theme.colorScheme.primary),
    ),
  );
}

class _FontPreviewCard extends StatelessWidget {
  const _FontPreviewCard({required this.item, required this.locale});

  final FontFamilyInfo? item;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final info = item;
    final family = info?.family;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                l10n.fontPreviewLabel,
                style: AppTextStyle.caption2
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
              const Spacer(),
              if (info != null && info.isDefault) ...[
                _Badge(label: l10n.fontDefaultBadge, color: scheme.primary),
                const SizedBox(width: 4),
              ],
              if (info != null && !info.supportsLanguage(locale))
                _Badge(label: l10n.fontMissingGlyphBadge, color: scheme.error),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            fontPreviewSample,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: family,
              fontSize: 26,
              fontWeight: _weightFrom(info?.weightValue),
              fontStyle: info?.italic == true
                  ? FontStyle.italic
                  : FontStyle.normal,
              height: 1.3,
            ),
          ),
          Text(
            fontPreviewSampleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: family,
              fontSize: 14,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            info == null
                ? l10n.fontLoading
                : '${l10n.fontCurrentFont}：'
                      '${fontDisplayName(context, info)}'
                      '（${fontSourceLabel(context, info)}）',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  FontWeight? _weightFrom(int? value) {
    if (value == null) {
      return null;
    }
    for (final weight in FontWeight.values) {
      if (weight.value == value) {
        return weight;
      }
    }
    return null;
  }
}

class _FontTile extends StatelessWidget {
  const _FontTile({
    required this.item,
    required this.locale,
    required this.selected,
    required this.onTap,
  });

  final FontFamilyInfo item;
  final String locale;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final missingGlyphs = !item.supportsLanguage(locale);

    return Card(
      onPressed: onTap,
      isSelected: selected,
      padding: EdgeInsets.zero,
      child: ListRow(
        title: Row(
          children: [
            Flexible(
              child: Text(
                fontDisplayName(context, item),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            if (item.isDefault) ...[
              _Badge(label: l10n.fontDefaultBadge, color: scheme.primary),
              const SizedBox(width: 4),
            ],
            if (missingGlyphs)
              _Badge(label: l10n.fontMissingGlyphBadge, color: scheme.error),
          ],
        ),
        // 用该字体渲染的示例（FR-F03）。
        subtitle: Text(
          '${fontSourceLabel(context, item)} · Aa 永',
          style: TextStyle(fontFamily: item.family),
        ),
        trailing: selected
            ? GlyphIcon(Glyphs.check, color: scheme.primary)
            : null,
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
