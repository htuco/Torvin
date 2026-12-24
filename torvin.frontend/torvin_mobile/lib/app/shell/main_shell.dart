import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/notifications/data/notification_providers.dart';
import '../router/app_routes.dart';
import 'torvin_dock.dart';

/// Okvir prijavljenog korisnika: tab u tijelu i dock ispod njega. Svaki tab je grana `StatefulShellRoute`, pa
/// pamti svoj stog ekrana dok se korisnik prebacuje između tabova. Okvir čita broj nepročitanih za tab Obavijesti, pa
/// polling (30 s) radi dok je korisnik prijavljen, na kojem god tabu bio.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell, required this.openMenu});

  final StatefulNavigationShell navigationShell;

  /// Meni otvoren u tabu (`TabMenuObserver`), inače `null`.
  final ValueListenable<Route<dynamic>?> openMenu;

  // Ponovni dodir na aktivan tab vraća na njegov prvi ekran
  void _select(int index) => navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex);

  // Sakriveno drži svoje mjesto, pa se sadržaj ne pomjera dok je meni otvoren
  Widget _hideWhileMenuOpen(Widget child) => ValueListenableBuilder(
        valueListenable: openMenu,
        builder: (_, menu, child) => Visibility(
          // Meni čiji je navigator nestao (odjava) više nije otvoren
          visible: !(menu?.isActive ?? false),
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: child!,
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(notificationPollerProvider);
    // Razgovor s Vinom ima polje nalijepljeno iznad docka, pa bi ga gradijent izblijedio
    final fade = GoRouterState.of(context).uri.path != AppRoutes.assistant;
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
        // Sadržaj ide i iza docka, a razmak koliki je dock dobija kroz `MediaQuery.padding.bottom`
        extendBody: true,
        body: Stack(
          fit: StackFit.expand,
          children: [
            navigationShell,
            if (fade) Positioned(left: 0, right: 0, bottom: 0, child: _hideWhileMenuOpen(const DockFade())),
          ],
        ),
        bottomNavigationBar: _hideWhileMenuOpen(
          TorvinDock(currentIndex: navigationShell.currentIndex, onTap: _select, notificationsCount: unreadCount),
        ),
      ),
    );
  }
}
