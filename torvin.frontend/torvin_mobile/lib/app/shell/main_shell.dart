import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/notifications/data/notification_providers.dart';
import '../refresh.dart';
import 'torvin_dock.dart';

/// Okvir prijavljenog korisnika: tab u tijelu i dock ispod njega. Svaki tab je grana `StatefulShellRoute`, pa
/// pamti svoj stog ekrana dok se korisnik prebacuje između tabova. Okvir čita broj nepročitanih za tab Obavijesti, pa
/// polling (30 s) radi dok je korisnik prijavljen, na kojem god tabu bio.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell, required this.openMenu});

  final StatefulNavigationShell navigationShell;

  /// Meni otvoren u tabu (`TabMenuObserver`), inače `null`.
  final ValueListenable<Route<dynamic>?> openMenu;

  // Ponovni dodir na aktivan tab vraća na njegov prvi ekran, osim s forme koja prvo pita za nesačuvan unos
  void _select(int index) {
    final again = index == navigationShell.currentIndex;
    if (again) {
      final navigator = navigationShell.route.branches[index].navigatorKey.currentState;
      Route<dynamic>? top;
      navigator?.popUntil((route) {
        top = route;
        return true;
      });
      if (top?.popDisposition == RoutePopDisposition.doNotPop) {
        navigator?.maybePop();
        return;
      }
    }
    navigationShell.goBranch(index, initialLocation: again);
  }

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
        body: RefreshOnNotification(child: navigationShell),
        bottomNavigationBar: _hideWhileMenuOpen(
          TorvinDock(currentIndex: navigationShell.currentIndex, onTap: _select, notificationsCount: unreadCount),
        ),
      ),
    );
  }
}
