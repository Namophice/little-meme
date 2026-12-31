import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../app_info.dart';
import '../l10n/generated/app_localizations.dart';
import '../widgets/brand_mark.dart';
import 'navigation_destinations.dart';

class GroupedSidebar extends ConsumerWidget {
    const GroupedSidebar({
        super.key,
        required this.selectedSection,
        required this.onSelected,
    });

    final AppSection selectedSection;
    final ValueChanged<AppNavigationItem> onSelected;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = AppLocalizations.of(context);
        final scheme = Theme.of(context).colorScheme;

        return SizedBox(
            width: 264,
            child: Surface(
                color: scheme.chromeSurface,
                child: SafeArea(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            Padding(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                                child: Row(
                                    children: [
                                        const BrandMark(size: 40),
                                        const SizedBox(width: 12),
                                        Expanded(
                                            child: Text(
                                                AppInfo.name,
                                                style: AppTextStyle.headline.of(
                                                    context,
                                                ),
                                            ),
                                        ),
                                    ],
                                ),
                            ),
                            for (final item in desktopNavigationItems)
                                _SidebarRow(
                                    key: ValueKey(item),
                                    leading: GlyphIcon(item.glyph),
                                    label: item.label(l10n),
                                    height: 44,
                                    selected: item.section == selectedSection,
                                    onTap: () => onSelected(item),
                                ),
                        ],
                    ),
                ),
            ),
        );
    }
}

class _SidebarRow extends StatelessWidget {
    const _SidebarRow({
        super.key,
        required this.leading,
        required this.label,
        required this.height,
        required this.onTap,
        this.selected = false,
    });

    final Widget leading;
    final String label;
    final double height;
    final bool selected;
    final VoidCallback onTap;

    @override
    Widget build(BuildContext context) {
        final scheme = Theme.of(context).colorScheme;
        final selectedFill = scheme.primary.withValues(
            alpha: scheme.brightness == Brightness.dark ? 0.24 : 0.12,
        );
        return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            child: Semantics(
                button: true,
                selected: selected,
                child: FocusRing(
                    shape: AppShape.all(10),
                    child: PressRegion(
                        onTap: onTap,
                        shape: AppShape.all(10),
                        fill: selected ? selectedFill : null,
                        overlay: PressRegion.pressOverlay,
                        child: SizedBox(
                            height: height,
                            child: Stack(
                                children: [
                                    Positioned.fill(
                                        child: ListRow(
                                            leading: SizedBox(
                                                width: 24,
                                                height: 24,
                                                child: Center(child: leading),
                                            ),
                                            title: Text(
                                                label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                            ),
                                            minVerticalPadding: 0,
                                            minHeight: height,
                                        ),
                                    ),
                                    if (selected)
                                        PositionedDirectional(
                                            start: 0,
                                            top: (height - 20) / 2,
                                            child: Container(
                                                width: 3,
                                                height: 20,
                                                decoration: BoxDecoration(
                                                    color: scheme.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(2),
                                                ),
                                            ),
                                        ),
                                ],
                            ),
                        ),
                    ),
                ),
            ),
        );
    }
}
