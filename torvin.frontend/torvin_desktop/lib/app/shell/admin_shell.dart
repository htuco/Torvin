import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../features/reversals/data/reversal_providers.dart';
import '../router/app_routes.dart';

/// Okvir admin aplikacije (AdminSidebar2, AdminTopBar2): sidebar s grupama modula lijevo, top bar i sadržaj rute
/// desno. U meniju su samo moduli koji rade, a grupa bez njih se ne crta.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const List<_NavGroup> _groups = [
    _NavGroup(
      label: 'Pregled',
      items: [_NavItem(label: 'Dashboard', icon: LucideIcons.layoutDashboard, route: AppRoutes.dashboard)],
    ),
    _NavGroup(
      label: 'Korisnici i kartice',
      items: [
        _NavItem(label: 'Korisnici', icon: LucideIcons.users, route: AppRoutes.users),
        _NavItem(label: 'Kartice', icon: LucideIcons.creditCard, route: AppRoutes.cards),
      ],
    ),
    _NavGroup(
      label: 'Promet',
      items: [
        _NavItem(label: 'Transakcije', icon: LucideIcons.arrowLeftRight, route: AppRoutes.transactions),
        _NavItem(label: 'Poništenja', icon: LucideIcons.rotateCcw, route: AppRoutes.reversals, countsPending: true),
        _NavItem(label: 'Zahtjevi za novac', icon: LucideIcons.handCoins, route: AppRoutes.moneyRequests),
        _NavItem(label: 'Trajni nalozi', icon: LucideIcons.repeat, route: AppRoutes.standingOrders),
        _NavItem(label: 'Anomalije', icon: LucideIcons.triangleAlert, route: AppRoutes.anomalies),
      ],
    ),
    _NavGroup(
      label: 'Sistem',
      items: [
        _NavItem(label: 'Ref. podaci', icon: LucideIcons.database, route: AppRoutes.referenceData),
        _NavItem(label: 'Obavijesti', icon: LucideIcons.newspaper, route: AppRoutes.news),
        _NavItem(label: 'Izvještaji', icon: LucideIcons.fileText, route: AppRoutes.reports),
        _NavItem(label: 'Audit trag', icon: LucideIcons.scrollText, route: AppRoutes.audit),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = _groups.expand((group) => group.items).where((item) => item.route == location).firstOrNull;
    // Polling broja na čekanju radi na svakom ekranu admina, ne samo na Poništenjima
    final pendingReversals = ref.watch(pendingReversalsPollerProvider) ?? 0;

    return Scaffold(
      body: Row(
        children: [
          _Sidebar(location: location, groups: _groups, pendingReversals: pendingReversals),
          Expanded(
            child: Column(
              children: [
                _TopBar(crumb: current?.label ?? ''),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavGroup {
  const _NavGroup({required this.label, required this.items});

  final String label;
  final List<_NavItem> items;
}

class _NavItem {
  const _NavItem({required this.label, required this.icon, required this.route, this.countsPending = false});

  final String label;
  final IconData icon;
  final String route;

  /// Stavka nosi badge broja zahtjeva za poništenje na čekanju.
  final bool countsPending;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.location, required this.groups, required this.pendingReversals});

  final String location;
  final List<_NavGroup> groups;
  final int pendingReversals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final visible = groups.where((group) => group.items.isNotEmpty).toList();

    return Container(
      width: AppConstants.sidebarWidth,
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingLG, horizontal: AppConstants.spacingMD),
      decoration: BoxDecoration(
        color: colors.sidebar,
        border: Border(right: BorderSide(color: colors.sidebarBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingSM),
            child: Row(
              children: [
                Container(
                  width: AppConstants.avatarSize,
                  height: AppConstants.avatarSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
                  ),
                  child: Text('T', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onPrimary)),
                ),
                const SizedBox(width: AppConstants.sidebarLogoGap),
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      text: 'Torvin ',
                      children: [
                        TextSpan(
                          text: 'Admin',
                          style: TextStyle(fontWeight: FontWeight.w500, color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingLG),
          // Na niskom prozoru (720) sve stavke ne stanu, pa se skrolaju ispod loga
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, group) in visible.indexed) ...[
                    if (index > 0) const SizedBox(height: AppConstants.sidebarGroupGap),
                    _SidebarGroup(group: group, location: location, pendingReversals: pendingReversals),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarGroup extends StatelessWidget {
  const _SidebarGroup({required this.group, required this.location, required this.pendingReversals});

  final _NavGroup group;
  final String location;
  final int pendingReversals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppConstants.spacingRow,
            0,
            AppConstants.spacingRow,
            AppConstants.sidebarGroupLabelGap,
          ),
          child: Text(
            group.label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        // Razmak 2 je i ispod naslova grupe (kolona grupe u AdminSidebar2 ima `gap:2px`), pa je naslov 8 od prve stavke
        for (final item in group.items) ...[
          const SizedBox(height: AppConstants.sidebarItemGap),
          _SidebarItem(item: item, selected: item.route == location, badge: item.countsPending ? pendingReversals : 0),
        ],
      ],
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.item, required this.selected, required this.badge});

  final _NavItem item;
  final bool selected;

  /// Broj na badgeu desno; 0 se ne crta.
  final int badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    // Aktivna stavka je puna primarna (AdminSidebar2), s tekstom na primarnoj iz teme
    final foreground = selected ? theme.colorScheme.onPrimary : colors.sidebarText;

    return Material(
      color: selected ? theme.colorScheme.primary : colors.sidebar,
      borderRadius: BorderRadius.circular(AppConstants.radiusControl),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        onTap: () => context.go(item.route),
        child: SizedBox(
          height: AppConstants.sidebarItemHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingRow),
            child: Row(
              children: [
                Icon(item.icon, size: AppConstants.iconSize, color: foreground),
                const SizedBox(width: AppConstants.spacingRow),
                Expanded(
                  child: Text(
                    item.label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: foreground,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badge > 0) ...[const SizedBox(width: AppConstants.spacingRow), _Badge(count: badge)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge broja u stavci (AdminSidebar2): `warningDot` pozadina i tamni broj 11/20 600 u obje teme.
class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.torvinColors;

    return Container(
      constraints: const BoxConstraints(minWidth: AppConstants.sidebarBadgeMinWidth),
      height: AppConstants.sidebarBadgeHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.sidebarBadgePadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: colors.warningDot, borderRadius: BorderRadius.circular(AppConstants.radiusIcon)),
      child: Text(
        CountFormatter.format(count),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: AppConstants.sidebarBadgeTextSize,
          height: AppConstants.sidebarBadgeHeight / AppConstants.sidebarBadgeTextSize,
          letterSpacing: 0,
          color: colors.badgeText,
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.crumb});

  final String crumb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = ref.watch(authControllerProvider).value;
    // Avatar administratora kao avatar prijavljenog korisnika na mobilnoj: u tamnoj temi ivica s primarnim tekstom
    final (avatarBackground, avatarForeground) = theme.brightness == Brightness.dark
        ? (scheme.outline, scheme.onSurface)
        : (scheme.inverseSurface, scheme.onInverseSurface);
    final secondary = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w500);

    return Container(
      height: AppConstants.topBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingXL),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          Text('Torvin Admin', style: secondary),
          const SizedBox(width: AppConstants.spacingSM),
          Icon(LucideIcons.chevronRight, size: AppConstants.topBarIconSize, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppConstants.spacingSM),
          Text(crumb, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          const Spacer(),
          if (session != null) ...[
            Container(
              width: AppConstants.avatarSize,
              height: AppConstants.avatarSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: avatarBackground, shape: BoxShape.circle),
              child: Text(
                '${session.firstName.characters.take(1)}${session.lastName.characters.take(1)}'.toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(color: avatarForeground, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: AppConstants.spacingSM),
            Text(
              '${session.firstName} ${session.lastName}',
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(width: AppConstants.spacingMD),
          ],
          const ThemeModeButton(),
          const SizedBox(width: AppConstants.spacingMD),
          SizedBox(
            height: AppConstants.topBarDividerHeight,
            child: VerticalDivider(width: AppConstants.borderWidthThin, color: scheme.outline),
          ),
          const SizedBox(width: AppConstants.spacingMD),
          // Bez unutrašnjeg paddinga dugmeta "Odjava" stoji 32 od desne ivice, kao u AdminTopBar2
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, AppConstants.buttonHeightDesktop),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.logOut, size: AppConstants.topBarIconSize),
                SizedBox(width: AppConstants.topBarActionGap),
                Text('Odjava'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
