import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dashboard/presentation/dashboard_screen.dart';
import '../menu/menu_screen.dart';
import '../settings/platform_config_screen.dart';
import '../accounting/accounting_screen.dart';
import '../delivery/delivery_screen.dart';

/// Shell responsive: NavigationRail en pantallas anchas (web/desktop)
/// y NavigationBar inferior en móvil.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _destinations = [
    (
      icon: Icons.dashboard_outlined,
      selected: Icons.dashboard,
      label: 'Dashboard'
    ),
    (
      icon: Icons.account_tree_outlined,
      selected: Icons.account_tree,
      label: 'Contabilidad'
    ),
    (
      icon: Icons.restaurant_menu_outlined,
      selected: Icons.restaurant_menu,
      label: 'Menú'
    ),
    (
      icon: Icons.delivery_dining_outlined,
      selected: Icons.delivery_dining,
      label: 'Repartidores'
    ),
    (icon: Icons.tune_outlined, selected: Icons.tune, label: 'Configuración'),
  ];

  static const _pages = [
    DashboardScreen(),
    AccountingScreen(),
    MenuScreen(),
    DeliveryScreen(),
    PlatformConfigScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 800;
    final extendedRail = width >= 1180;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delivery_dining,
                  color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Text(
              'DeliveryProfit',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            if (isWide) ...[
              const SizedBox(width: 12),
              Container(
                width: 1,
                height: 22,
                color: theme.colorScheme.outlineVariant,
              ),
              const SizedBox(width: 12),
              Text(
                _destinations[_index].label,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: Row(
        children: [
          if (isWide)
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _selectPage,
              extended: extendedRail,
              minWidth: extendedRail ? 220 : 84,
              minExtendedWidth: 220,
              labelType: extendedRail
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              groupAlignment: -0.85,
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selected),
                    label: Text(d.label),
                  ),
              ],
            ),
          Expanded(
            child: SafeArea(
              top: false,
              child: IndexedStack(
                index: _index,
                children: _pages,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _selectPage,
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selected),
                    label: d.label,
                  ),
              ],
            ),
    );
  }

  void _selectPage(int index) {
    if (_index == index) return;
    setState(() => _index = index);
  }
}
