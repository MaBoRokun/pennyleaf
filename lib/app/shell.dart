import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'routes.dart';

/// Main navigation: a bar on phones, a rail on wide screens.
class AppShell extends StatelessWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  void _select(int index) => shell.goBranch(
    index,
    // Pressing the current tab returns to its first screen.
    initialLocation: index == shell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = [
      (Icons.space_dashboard_outlined, Icons.space_dashboard, l10n.navHome),
      (Icons.receipt_long_outlined, Icons.receipt_long, l10n.navTransactions),
      (Icons.speed_outlined, Icons.speed, l10n.navPlan),
      (Icons.donut_large_outlined, Icons.donut_large, l10n.navReports),
    ];
    final add = FloatingActionButton(
      tooltip: l10n.addTransaction,
      onPressed: () => context.push(Routes.newTransaction()),
      child: const Icon(Icons.add),
    );
    final size = MediaQuery.sizeOf(context);
    // A phone in landscape is wide but too low for a bottom bar.
    if (size.width >= 700) {
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              right: false,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: NavigationRail(
                        selectedIndex: shell.currentIndex,
                        onDestinationSelected: _select,
                        labelType: size.height < 500
                            ? NavigationRailLabelType.selected
                            : NavigationRailLabelType.all,
                        leading: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: add,
                        ),
                        destinations: [
                          for (final (icon, selected, label) in items)
                            NavigationRailDestination(
                              icon: Icon(icon),
                              selectedIcon: Icon(selected),
                              label: Text(label),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: SafeArea(top: false, left: false, child: shell)),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      floatingActionButton: add,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _select,
        destinations: [
          for (final (icon, selected, label) in items)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selected),
              label: label,
            ),
        ],
      ),
    );
  }
}
