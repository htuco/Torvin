import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../features/profile/data/my_photo.dart';
import '../../features/profile/presentation/photo_dialog.dart';
import '../../features/reversals/data/reversal_providers.dart';
import '../../shared/system_admin.dart';
import '../../shared/user_avatar.dart';
import '../router/app_routes.dart';
import 'password_dialog.dart';

/// Okvir admin aplikacije (dizajn v3, `ADMIN-SHELL.md`): meni s grupama modula i korisničkim blokom lijevo, gornja
/// traka i sadržaj rute desno.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.canGoBack, required this.child});

  final String location;

  /// Ekran je otvoren s drugog ekrana (npr. transakcija s Anomalija), pa gornja traka ima povratak na njega.
  final bool canGoBack;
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

  static const _NavGroup _administration = _NavGroup(
    label: 'Administracija',
    items: [_NavItem(label: 'Administratori', icon: LucideIcons.shieldCheck, route: AppRoutes.administrators)],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Polling broja na čekanju radi na svakom ekranu admina, ne samo na Poništenjima
    final pendingReversals = ref.watch(pendingReversalsPollerProvider) ?? 0;

    return Scaffold(
      body: Row(
        children: [
          _Sidebar(
            location: location,
            groups: [..._groups, if (ref.watch(isSystemAdminProvider)) _administration],
            pendingReversals: pendingReversals,
          ),
          Expanded(
            child: Column(
              children: [
                _TopBar(canGoBack: canGoBack),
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
    final scheme = theme.colorScheme;

    return Container(
      width: AppConstants.sidebarWidth,
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingRow,
        AppConstants.spacingMD,
        AppConstants.spacingRow,
        AppConstants.spacingRow,
      ),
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
              spacing: AppConstants.sidebarLogoGap,
              children: [
                TorvinMark(height: AppConstants.kpiValueSize - AppConstants.spacingXS, color: scheme.primary),
                Text('Torvin', style: theme.textTheme.titleLarge),
                Container(
                  height: AppConstants.adminChipHeight,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingSM),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(AppConstants.adminChipRadius),
                    border: Border.all(color: scheme.surfaceContainerHighest),
                  ),
                  child: Text(
                    'Admin',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.sidebarGroupGap),
          // Na niskom prozoru (720) sve stavke ne stanu, pa se skrolaju između loga i korisničkog bloka
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, group) in groups.indexed) ...[
                    if (index > 0) const SizedBox(height: AppConstants.sidebarGroupGap),
                    _SidebarGroup(group: group, location: location, pendingReversals: pendingReversals),
                  ],
                ],
              ),
            ),
          ),
          Divider(color: colors.sidebarBorder),
          const SizedBox(height: AppConstants.spacingSM),
          const _UserMenu(),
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
            AppConstants.sidebarLogoGap,
            0,
            AppConstants.sidebarLogoGap,
            AppConstants.sidebarGroupLabelGap,
          ),
          child: Text(group.label, style: theme.textTheme.labelMedium?.copyWith(color: context.torvinColors.subdued)),
        ),
        for (final item in group.items) ...[
          const SizedBox(height: AppConstants.borderWidthThin),
          _SidebarItem(item: item, selected: item.route == location, badge: item.countsPending ? pendingReversals : 0),
        ],
      ],
    );
  }
}

/// Stavka menija. Aktivna ima tihu podlogu s ivicom i crvenu ikonu; crvena traka preko cijele stavke ne postoji.
class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.item, required this.selected, required this.badge});

  final _NavItem item;
  final bool selected;

  /// Broj na badgeu desno; 0 se ne crta.
  final int badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.torvinColors;
    final foreground = selected ? scheme.onSurface : colors.sidebarText;
    final radius = BorderRadius.circular(AppConstants.navRadius);

    return Material(
      color: selected ? scheme.surfaceContainerHigh : colors.sidebar,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected ? BorderSide(color: scheme.surfaceContainerHighest) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: radius,
        hoverColor: selected ? Colors.transparent : scheme.surfaceContainer,
        onTap: () => context.go(item.route),
        child: SizedBox(
          height: AppConstants.sidebarItemHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.sidebarLogoGap),
            child: Row(
              spacing: AppConstants.sidebarLogoGap,
              children: [
                Icon(
                  item.icon,
                  size: AppConstants.navIconSize,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: foreground, fontWeight: FontWeight.w500),
                  ),
                ),
                if (badge > 0) _Badge(count: badge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Broj na čekanju: tekst upozorenja na tamnom tintu. Crta se samo kad ima šta čekati.
class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.torvinColors;

    return Container(
      constraints: const BoxConstraints(minWidth: AppConstants.sidebarBadgeHeight),
      height: AppConstants.sidebarBadgeHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.sidebarBadgePadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.warningTint,
        borderRadius: BorderRadius.circular(AppConstants.sidebarBadgePadding),
      ),
      child: Text(
        CountFormatter.format(count),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 0, color: colors.warningText),
      ),
    );
  }
}

/// Korisnički blok na dnu menija: avatar, ime i rola, a klik otvara meni s temom, lozinkom i odjavom.
class _UserMenu extends ConsumerWidget {
  const _UserMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).value;
    if (session == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final photoKey = ref.watch(myPhotoProvider).value;

    final itemStyle = MenuItemButton.styleFrom(
      minimumSize: const Size(
        AppConstants.sidebarWidth - 2 * AppConstants.spacingRow - 2 * AppConstants.spacingSM,
        AppConstants.sidebarItemHeight,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.navRadius)),
    );

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLowest),
        elevation: const WidgetStatePropertyAll(0),
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.adminRadius)),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(AppConstants.spacingSM)),
      ),
      menuChildren: [
        MenuItemButton(
          style: itemStyle,
          leadingIcon: Icon(dark ? LucideIcons.sun : LucideIcons.moon, size: AppConstants.iconSize),
          onPressed: () => ref.read(themeModeControllerProvider.notifier).toggle(theme.brightness),
          child: Text(dark ? 'Svijetla tema' : 'Tamna tema'),
        ),
        MenuItemButton(
          style: itemStyle,
          leadingIcon: const Icon(LucideIcons.camera, size: AppConstants.iconSize),
          onPressed: () => showPhotoDialog(context),
          child: const Text('Moja slika'),
        ),
        MenuItemButton(
          style: itemStyle,
          leadingIcon: const Icon(LucideIcons.keyRound, size: AppConstants.iconSize),
          onPressed: () => showPasswordDialog(context),
          child: const Text('Promijeni lozinku'),
        ),
        const Divider(),
        MenuItemButton(
          style: itemStyle,
          leadingIcon: Icon(LucideIcons.logOut, size: AppConstants.iconSize, color: scheme.error),
          onPressed: () => confirmSignOut(context, ref),
          child: Text('Odjava', style: TextStyle(color: scheme.error)),
        ),
      ],
      builder: (context, menu, _) => Tooltip(
        message: 'Korisnički meni',
        child: InkWell(
          borderRadius: BorderRadius.circular(AppConstants.sidebarLogoGap),
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.spacingSM),
            child: Row(
              spacing: AppConstants.sidebarLogoGap,
              children: [
                UserAvatar(
                  firstName: session.firstName,
                  lastName: session.lastName,
                  photoKey: photoKey,
                  placeholder: Container(
                    width: AppConstants.avatarSize,
                    height: AppConstants.avatarSize,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: scheme.surfaceContainerHighest, shape: BoxShape.circle),
                    child: Text(
                      '${session.firstName.characters.take(1)}${session.lastName.characters.take(1)}'.toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StarredName(
                        name: Text(
                          '${session.firstName} ${session.lastName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                        ),
                        starred: session.isSystemAdmin,
                      ),
                      Text(
                        session.isSystemAdmin ? SystemAdminStar.label : 'Administrator',
                        style: theme.textTheme.labelMedium?.copyWith(color: context.torvinColors.subdued),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronsUpDown, size: AppConstants.kpiLabelIconSize, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Zajednički prekidač teme u mjerama trake (34, zaobljenje 8, siva ikona 17).
class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          fixedSize: const Size.square(AppConstants.topBarButton),
          iconSize: AppConstants.navIconSize,
          foregroundColor: scheme.onSurfaceVariant,
          hoverColor: scheme.surfaceContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.navRadius)),
        ),
      ),
      child: const ThemeModeButton(),
    );
  }
}

/// Gornja traka: povratak na prethodni ekran, kad postoji, i brzi prekidač teme. Naslov stranice je u sadržaju, pa
/// breadcrumba nema.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.canGoBack});

  final bool canGoBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      height: AppConstants.topBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.adminGutter),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          if (canGoBack)
            TextButton.icon(
              onPressed: context.pop,
              icon: const Icon(LucideIcons.arrowLeft, size: AppConstants.iconSize),
              label: const Text('Nazad'),
            ),
          const Spacer(),
          const _ThemeToggle(),
        ],
      ),
    );
  }
}
