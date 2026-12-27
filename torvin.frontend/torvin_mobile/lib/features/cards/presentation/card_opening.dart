import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import 'virtual_card_view.dart';

/// Kartica predata detaljima iz liste, da se vide odmah, bez učitavanja. Svjež podatak stigne poslije.
class OpenedCard {
  const OpenedCard(this.card, {this.from});

  final CardResponse card;

  /// Mjesto s kojeg kartica odleti na vrh detalja. Red u listi stanja je otvara bez leta.
  final CardPlace? from;
}

/// Gdje kartica stoji prije leta. Tabovi žive istovremeno, pa ista kartica u snopu i na Početnoj mora imati
/// različitu oznaku.
enum CardPlace { wallet, home }

/// Otvara detalje kartice. Uz isključeno kretanje nema leta.
void openCard(BuildContext context, CardResponse card, {CardPlace? from}) => context.push(
  AppRoutes.cardDetails(card.id),
  extra: OpenedCard(card, from: MediaQuery.disableAnimationsOf(context) ? null : from),
);

final _curve = CurveTween(curve: Curves.fastOutSlowIn);

/// Lice kartice koje leti između snopa ili karusela i detalja.
class CardHero extends StatelessWidget {
  const CardHero({super.key, required this.card, required this.place, required this.child});

  final CardResponse card;
  final CardPlace place;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: (place, card.id),
      // Pravom linijom, jer luk skrene karticu u stranu
      createRectTween: (begin, end) => RectTween(begin: begin, end: end),
      // Leti samo lice, bez cifara iz snopa. Tekst u letu nema `Material` ekrana iznad sebe
      flightShuttleBuilder: (_, _, _, _, _) =>
          Material(type: MaterialType.transparency, child: VirtualCardView.face(card)),
      child: child,
    );
  }
}

/// Detalji u koje kartica uleti: ekran se otkriva odozgo prema dolje, bez providnosti.
class CardDetailsPage extends Page<void> {
  const CardDetailsPage({super.key, super.name, required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _CardDetailsRoute(this);
}

/// Materijalna ruta, da ekran ispod prati otvaranje ([SlideAway]).
class _CardDetailsRoute extends PageRoute<void> with MaterialRouteTransitionMixin<void> {
  _CardDetailsRoute(CardDetailsPage page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as CardDetailsPage).child;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => AppConstants.cardOpenDuration;

  @override
  Duration get reverseTransitionDuration => AppConstants.cardOpenDuration;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => ClipRect(clipper: _RevealClipper(animation), child: child);
}

class _RevealClipper extends CustomClipper<Rect> {
  const _RevealClipper(this.animation) : super(reclip: animation);

  final Animation<double> animation;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height * _curve.evaluate(animation));

  @override
  bool shouldReclip(_RevealClipper oldClipper) => oldClipper.animation != animation;
}

/// Sadržaj koji sklizne dolje dok se preko ovog ekrana otvara kartica, a pri povratku se vrati istim putem.
class SlideAway extends StatelessWidget {
  const SlideAway({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return _RouteShift(
      animation: ModalRoute.of(context)?.secondaryAnimation,
      offset: (animation) => active ? height * _curve.evaluate(animation) : 0,
      child: child,
    );
  }
}

/// Sekcija detalja koja priđe odozdo dok kartica leti: što je niže, to putuje duže.
class CardSectionRise extends StatelessWidget {
  const CardSectionRise({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final distance = AppConstants.cardSectionRise * math.min(index + 1, AppConstants.cardSectionRiseSteps);
    return _RouteShift(
      animation: ModalRoute.of(context)?.animation,
      offset: (animation) => distance * (1 - _curve.evaluate(animation)),
      child: child,
    );
  }
}

/// Pomak po visini koji prati animaciju rute.
class _RouteShift extends StatelessWidget {
  const _RouteShift({required this.animation, required this.offset, required this.child});

  final Animation<double>? animation;
  final double Function(Animation<double> animation) offset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = this.animation;
    if (animation == null) {
      return child;
    }
    return AnimatedBuilder(
      animation: animation,
      builder: (_, child) => Transform.translate(offset: Offset(0, offset(animation)), child: child),
      child: child,
    );
  }
}
