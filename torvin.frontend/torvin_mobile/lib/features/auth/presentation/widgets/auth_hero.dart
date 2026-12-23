import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:torvin_core/torvin_core.dart';

import 'auth_theme.dart';

/// Tamni gornji dio auth ekrana: prijava (logo, telefon i kartica) ili ikona s dugmetom nazad. Pozadina i kartica se
/// lagano pomjeraju, osim kad uređaj traži manje pokreta.
class AuthHero extends StatefulWidget {
  const AuthHero.login({super.key}) : icon = null, onBack = null;

  const AuthHero.icon({
    super.key,
    required IconData this.icon,
    required VoidCallback this.onBack,
  });

  final IconData? icon;
  final VoidCallback? onBack;

  double get height =>
      icon == null ? AuthStyle.loginHeroHeight : AuthStyle.iconHeroHeight;

  @override
  State<AuthHero> createState() => _AuthHeroState();
}

class _AuthHeroState extends State<AuthHero> with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4500),
  );
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final controller in [_float, _drift]) {
      if (MediaQuery.disableAnimationsOf(context)) {
        controller
          ..stop()
          ..value = 1;
      } else if (!controller.isAnimating) {
        controller.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _float.dispose();
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Hero ide pod statusnu traku, pa se sadržaj spušta za njenu visinu
    final top = MediaQuery.paddingOf(context).top;
    final icon = widget.icon;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ClipRect(
        child: SizedBox(
          height: widget.height + top,
          child: CustomPaint(
            painter: _HeroBackground(
              CurvedAnimation(parent: _drift, curve: Curves.easeInOut),
            ),
            child: Padding(
              padding: EdgeInsets.only(top: top),
              child: icon == null ? _login() : _iconContent(icon),
            ),
          ),
        ),
      ),
    );
  }

  Widget _login() => Stack(
    clipBehavior: Clip.none,
    children: [
      const Positioned(left: 24, top: 24, child: _AuthLogo()),
      const Positioned(
        left: 24,
        top: 64,
        child: Text(
          'pare brže od poruke.',
          style: TextStyle(
            fontSize: 13,
            height: 18 / 13,
            color: AuthStyle.heroSlogan,
          ),
        ),
      ),
      // Slike imaju prostor za sjenu oko sebe, pa su pozicije pomjerene za taj rub
      Positioned(
        right: -86,
        top: 10,
        child: _art('assets/images/hero_phone.png', width: 312),
      ),
      Positioned(
        left: -38,
        top: 88,
        child: AnimatedBuilder(
          animation: _float,
          builder: (_, child) => Transform.translate(
            offset: Offset(
              0,
              6 * (1 - Curves.easeInOut.transform(_float.value)),
            ),
            child: child,
          ),
          child: Transform.rotate(
            angle: -10 * math.pi / 180,
            origin: const Offset(0, -24),
            child: _art('assets/images/hero_card.png', width: 326),
          ),
        ),
      ),
    ],
  );

  Widget _iconContent(IconData icon) => Stack(
    children: [
      Positioned(
        left: 16,
        top: 16,
        child: Semantics(
          button: true,
          label: 'Nazad',
          child: GestureDetector(
            onTap: widget.onBack,
            child: _glass(
              size: 44,
              radius: AppConstants.radiusControl,
              icon: LucideIcons.chevronLeft,
              iconSize: 22,
              fill: const Color(0x1FFFFFFF),
              border: const Color(0x33FFFFFF),
            ),
          ),
        ),
      ),
      Positioned(
        right: 20,
        top: 27,
        child: Opacity(opacity: 0.9, child: _logo(height: 16)),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 42,
        child: ExcludeSemantics(
          child: Center(
            child: Container(
              width: 160,
              height: 160,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0x24FFFFFF)),
              ),
              child: _glass(
                size: 96,
                radius: 30,
                icon: icon,
                iconSize: 40,
                fill: const Color(0x1AFFFFFF),
                border: const Color(0x38FFFFFF),
                shadow: true,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _glass({
    required double size,
    required double radius,
    required IconData icon,
    required double iconSize,
    required Color fill,
    required Color border,
    bool shadow = false,
  }) => CustomPaint(
    painter: shadow ? _OuterShadow(radius) : null,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      ),
      child: Icon(icon, size: iconSize, color: AuthStyle.heroText),
    ),
  );

  Widget _logo({required double height}) => SvgPicture.asset(
    'assets/images/torvin_logo_white.svg',
    height: height,
    semanticsLabel: 'Torvin',
  );

  Widget _art(String asset, {required double width}) =>
      Image.asset(asset, width: width, excludeFromSemantics: true);
}

/// Sjena samo izvan kvadrata, da ne potamni providnu podlogu. `BoxShadow` to ne može.
class _OuterShadow extends CustomPainter {
  const _OuterShadow(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas
      ..save()
      ..clipPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect((Offset.zero & size).inflate(80)),
          Path()..addRRect(box),
        ),
      )
      ..drawRRect(
        box.shift(const Offset(0, 20)),
        Paint()
          ..color = const Color(0x59000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_OuterShadow oldDelegate) => oldDelegate.radius != radius;
}

/// Znak 30 i natpis, s razmakom 10. Horizontalni logotip ima uži razmak.
class _AuthLogo extends StatelessWidget {
  const _AuthLogo();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Torvin',
    image: true,
    child: Row(
      spacing: 10,
      children: [
        SvgPicture.asset(
          'assets/images/torvin_mark_white.svg',
          height: 30,
          excludeFromSemantics: true,
        ),
        SvgPicture.asset(
          'assets/images/torvin_wordmark_white.svg',
          height: 26,
          excludeFromSemantics: true,
        ),
      ],
    ),
  );
}

/// Crna podloga s tačkicama i dva sjaja. Sjaj je kružni preliv, koji izgleda kao zamućen krug, a jeftiniji je od njega.
class _HeroBackground extends CustomPainter {
  _HeroBackground(this.drift) : super(repaint: drift);

  final Animation<double> drift;

  static const double _dotSpacing = 6;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AuthStyle.heroBackground,
    );

    // Mreža tačkica zakrenuta za 45 stepeni
    final dot = Paint()..color = const Color(0x29FF5050);
    final reach = size.longestSide;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(math.pi / 4);
    for (var x = -reach; x <= reach; x += _dotSpacing) {
      for (var y = -reach; y <= reach; y += _dotSpacing) {
        canvas.drawCircle(Offset(x, y), 1.1, dot);
      }
    }
    canvas.restore();

    final shift = Offset(-18 * (1 - drift.value), 12 * (1 - drift.value));
    _glow(
      canvas,
      Offset(size.width - 60, 70) + shift,
      230,
      const Color(0x80E7000B),
    );
    _glow(canvas, Offset(30, size.height - 40), 180, const Color(0x993B4A63));
  }

  void _glow(Canvas canvas, Offset center, double radius, Color color) {
    final circle = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * 0.6),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(circle),
    );
  }

  @override
  bool shouldRepaint(_HeroBackground oldDelegate) => false;
}
