import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../features/import/presentation/import_options_sheet.dart';
import '../features/library/presentation/library_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/tags/presentation/tags_page.dart';
import 'l10n/generated/app_localizations.dart';
import 'shell/app_dock.dart';
import 'shell/grouped_sidebar.dart';
import 'shell/navigation_destinations.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppSection _section = AppSection.library;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 840;
    final isGrouped = width >= 1080;
    final body = IndexedStack(
      index: _section.index,
      children: const [LibraryPage(), TagsPage(), SettingsPage()],
    );
    final selectedIndex = desktopNavigationItems.indexWhere(
      (item) => item.section == _section,
    );

    return PopScope(
      canPop: !isMobile || _section == AppSection.library,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && isMobile && _section != AppSection.library) {
          setState(() => _section = AppSection.library);
        }
      },
      child: PrismScaffold(
        bar: const _EmptyScaffoldBar(),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isGrouped)
              GroupedSidebar(
                selectedSection: _section,
                onSelected: _handleDestination,
              )
            else if (!isMobile)
              NavigationSidebar(
                expanded: false,
                selectedIndex: selectedIndex,
                destinations: [
                  for (final item in desktopNavigationItems)
                    SidebarDestination(
                      glyph: item.glyph,
                      label: item.label(l10n),
                    ),
                ],
                onSelected: (index) =>
                    _handleDestination(desktopNavigationItems[index]),
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: isMobile ? NavigationDock.insetOf(context) : 0,
                ),
                child: body,
              ),
            ),
          ],
        ),
        foot: isMobile
            ? AppDock(selectedSection: _section, onSelected: _handleDestination)
            : null,
      ),
    );
  }

  void _handleDestination(AppNavigationItem item) {
    final section = item.section;
    if (section == null) {
      unawaited(_handleImport());
      return;
    }
    if (section != _section) {
      setState(() => _section = section);
    }
  }

  Future<void> _handleImport() async {
    final l10n = AppLocalizations.of(context);
    final source = await showImportOptionsSheet(context);
    if (!mounted || source == null) {
      return;
    }
    BannerHost.maybeOf(context)?.show(l10n.importComingSoon);
  }
}

class _EmptyScaffoldBar extends StatelessWidget
    implements PreferredSizeWidget {
  const _EmptyScaffoldBar();

  @override
  Size get preferredSize => Size.zero;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
