import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'navigation_destinations.dart';

class AppDock extends StatelessWidget {
    const AppDock({
        super.key,
        required this.selectedSection,
        required this.onSelected,
    });

    final AppSection selectedSection;
    final ValueChanged<AppNavigationItem> onSelected;

    @override
    Widget build(BuildContext context) {
        final l10n = AppLocalizations.of(context);
        final selectedIndex = dockNavigationItems.indexWhere(
            (item) => item.section == selectedSection,
        );
        return NavigationDock(
            destinations: [
                for (final item in dockNavigationItems)
                    NavigationDockDestination(
                        glyph: item.glyph,
                        label: item.label(l10n),
                    ),
            ],
            selectedIndex: selectedIndex,
            onSelected: (index) => onSelected(dockNavigationItems[index]),
        );
    }
}
