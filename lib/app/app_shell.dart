import 'package:material_ui/material_ui.dart';

import 'l10n/generated/app_localizations.dart';
import 'widgets/brand_mark.dart';
import '../features/library/presentation/library_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/tags/presentation/tags_page.dart';

enum AppSection { library, tags, settings }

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
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;
    final body = IndexedStack(
      index: _section.index,
      children: const [LibraryPage(), TagsPage(), SettingsPage()],
    );

    if (!isDesktop) {
      return Scaffold(
        body: SafeArea(child: body),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _section.index,
          onDestinationSelected: (index) {
            setState(() => _section = AppSection.values[index]);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.grid_view_outlined),
              selectedIcon: const Icon(Icons.grid_view_rounded),
              label: l10n.navLibrary,
            ),
            NavigationDestination(
              icon: const Icon(Icons.sell_outlined),
              selectedIcon: const Icon(Icons.sell),
              label: l10n.navTags,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: l10n.navSettings,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NavigationRail(
            selectedIndex: _section.index,
            onDestinationSelected: (index) {
              setState(() => _section = AppSection.values[index]);
            },
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: BrandMark(size: 40),
            ),
            destinations: [
              NavigationRailDestination(
                icon: const Icon(Icons.grid_view_outlined),
                selectedIcon: const Icon(Icons.grid_view_rounded),
                label: Text(l10n.navLibrary),
              ),
              NavigationRailDestination(
                icon: const Icon(Icons.sell_outlined),
                selectedIcon: const Icon(Icons.sell),
                label: Text(l10n.navTags),
              ),
              NavigationRailDestination(
                icon: const Icon(Icons.settings_outlined),
                selectedIcon: const Icon(Icons.settings),
                label: Text(l10n.navSettings),
              ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: SafeArea(child: body)),
        ],
      ),
    );
  }
}
