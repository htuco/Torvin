import 'package:material_ui/material_ui.dart';

/// Pamti meni (padajuću listu) otvoren u tabu. Navigator taba seže ispod docka, a meni ne računa njegov razmak, pa okvir
/// dok je meni otvoren sakrije dock da ne prekrije donje stavke. Dijalozi idu na korijenski navigator i ne broje se.
class TabMenuObserver extends NavigatorObserver {
  TabMenuObserver(this.openMenu);

  final ValueNotifier<Route<dynamic>?> openMenu;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _track(route, route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _track(route, null);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _track(route, null);

  // Meni se zna ukloniti usred gradnje (rotacija ekrana), pa se okvir obavještava tek poslije nje
  void _track(Route<dynamic> route, Route<dynamic>? open) {
    if (route is PopupRoute) {
      WidgetsBinding.instance.addPostFrameCallback((_) => openMenu.value = open);
    }
  }
}
