import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../features/notifications/data/notification_providers.dart';

/// Tab donje trake, istim redom kao grane u routeru.
typedef _Tab = ({String label, IconData icon});

/// Okvir prijavljenog korisnika: tab u tijelu i donja traka (TabBar2). Svaki tab je grana `StatefulShellRoute`, pa
/// pamti svoj stog ekrana dok se korisnik prebacuje između tabova. Okvir čita broj nepročitanih za tab Obavijesti, pa
/// polling (30 s) radi dok je korisnik prijavljen, na kojem god tabu bio.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const List<_Tab> _tabs = [
    (label: 'Početna', icon: LucideIcons.house),
    (label: 'Kartice', icon: LucideIcons.creditCard),
    (label: 'Transakcije', icon: LucideIcons.arrowLeftRight),
    (label: 'Obavijesti', icon: LucideIcons.bell),
  ];

  static const int _notificationsTab = 3;

  // Ponovni dodir na aktivan tab vraća na njegov prvi ekran
  void _select(int index) => navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(notificationPollerProvider);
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
        bottomNavigationBar: _TabBar(
          tabs: _tabs,
          currentIndex: navigationShell.currentIndex,
          onSelect: _select,
          unreadCount: unreadCount,
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.tabs, required this.currentIndex, required this.onSelect, required this.unreadCount});

  final List<_Tab> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  /// Broj nepročitanih obavijesti na tabu Obavijesti. Nula se ne prikazuje.
  final int unreadCount;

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
                Expanded(
                  child: _TabItem(
                    tab: tabs[i],
                    selected: i == currentIndex,
                    badge: i == MainShell._notificationsTab ? unreadCount : 0,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.tab, required this.selected, required this.badge, required this.onTap});

  final _Tab tab;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;

    return Semantics(
      selected: selected,
      button: true,
      value: badge > 0 ? 'Nepročitano: $badge' : null,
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
              // Stack puni indikator 56×32, pa se broj mjeri od njegovog gornjeg desnog ugla
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  Icon(tab.icon, size: AppConstants.actionTileIconSize, color: color),
                  if (badge > 0)
                    Positioned(top: 0, right: AppConstants.tabBadgeRight, child: _Badge(count: badge)),
                ],
              ),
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

/// Broj nepročitanih (TabBar2): 18 u boji greške s ivicom 2 u boji trake, a duži broj ga razvuče u pilulu.
class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const outer = AppConstants.tabBadgeSize + 2 * AppConstants.tabBadgeBorder;

    // Ivica je dio okvira (`Container` je dodaje unutrašnjem razmaku), pa je cijeli krug 22
    return Container(
      height: outer,
      constraints: const BoxConstraints(minWidth: outer),
      decoration: BoxDecoration(
        color: scheme.error,
        // TabBar2 zaobljava vanjsku ivicu s 9 (polovina unutrašnjih 18), pa krug nije sasvim okrugao
        borderRadius: BorderRadius.circular(AppConstants.tabBadgeSize / 2),
        border: Border.all(color: scheme.surfaceContainerLowest, width: AppConstants.tabBadgeBorder),
      ),
      alignment: Alignment.center,
      child: Text(
        count > AppConstants.tabBadgeMax ? '${AppConstants.tabBadgeMax}+' : '$count',
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onError,
          height: AppConstants.tabBadgeSize / theme.textTheme.labelSmall!.fontSize!,
          letterSpacing: 0,
        ),
      ),
    );
  }
}
