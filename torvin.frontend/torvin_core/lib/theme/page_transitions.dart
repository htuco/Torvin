import 'package:material_ui/material_ui.dart';

/// Prelaz između ekrana mobilne: novi ekran se pojavi i malo priđe odozdo. Uz isključene animacije na uređaju ekran
/// se samo zamijeni.
class TorvinPageTransitionsBuilder extends PageTransitionsBuilder {
  const TorvinPageTransitionsBuilder();

  static const Offset _from = Offset(0, 0.04);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    // `drive` ne pravi `CurvedAnimation`, koju bi trebalo osloboditi
    final curve = CurveTween(curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: animation.drive(curve),
      child: SlideTransition(
        position: animation.drive(Tween(begin: _from, end: Offset.zero).chain(curve)),
        child: child,
      ),
    );
  }
}

/// Desktop mijenja ekran odmah, bez animacije: meni i "Nazad" su radni alat, a ne tok kroz ekrane.
class NoPageTransitionsBuilder extends PageTransitionsBuilder {
  const NoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
