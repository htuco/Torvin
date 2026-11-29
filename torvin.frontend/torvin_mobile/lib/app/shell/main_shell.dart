import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

/// Tab donje trake, istim redom kao grane u routeru.
typedef _Tab = ({String label, IconData icon});

/// Okvir prijavljenog korisnika: tab u tijelu i donja traka (TabBar2). Svaki tab je grana `StatefulShellRoute`, pa
/// pamti svoj stog ekrana dok se korisnik prebacuje između tabova. Tab Obavijesti dolazi s notifikacijama.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const List<_Tab> _tabs = [
    (label: 'Početna', icon: LucideIcons.house),
    (label: 'Kartice', icon: LucideIcons.creditCard),
    (label: 'Transakcije', icon: LucideIcons.arrowLeftRight),
  ];

  // Ponovni dodir na aktivan tab vraća na njegov prvi ekran
  void _select(int index) => navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex);

  @override
  Widget build(BuildContext context) {
    // Android Nazad na prvom ekranu taba koji nije Početna vodi na Početnu, a na Početnoj izlazi iz aplikacije.
    // Ekran otvoren unutar taba se zatvara prije ovoga, jer Nazad prvo dobija navigator taba
    return PopScope(
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: _TabBar(tabs: _tabs, currentIndex: navigationShell.currentIndex, onSelect: _select),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.tabs, required this.currentIndex, required this.onSelect});

  final List<_Tab> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingSM),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(child: _TabItem(tab: tabs[i], selected: i == currentIndex, onTap: () => onSelect(i))),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.tab, required this.selected, required this.onTap});

  final _Tab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: AppConstants.tabIndicatorWidth,
              height: AppConstants.tabIndicatorHeight,
              decoration: BoxDecoration(
                color: selected ? scheme.primaryContainer : scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppConstants.radiusFull),
              ),
              child: Icon(tab.icon, size: AppConstants.actionTileIconSize, color: color),
            ),
            const SizedBox(height: AppConstants.spacingXS),
            Text(
              tab.label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
