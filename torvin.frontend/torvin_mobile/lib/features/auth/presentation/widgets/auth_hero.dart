import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:torvin_core/torvin_core.dart';

import 'auth_theme.dart';

/// Tamni gornji dio auth ekrana: prijava (logo, telefon i kartica), ikona ili korak registracije (rečenica i
/// kartica), zadnja dva s dugmetom nazad. Pozadina i kartica se lagano pomjeraju, osim kad uređaj traži manje pokreta.
class AuthHero extends StatefulWidget {
  const AuthHero.login({super.key}) : icon = null, sentence = null, onBack = null;

  const AuthHero.icon({super.key, required IconData this.icon, required VoidCallback this.onBack}) : sentence = null;

  const AuthHero.step({super.key, required String this.sentence, required VoidCallback this.onBack}) : icon = null;

  final IconData? icon;
  final String? sentence;
  final VoidCallback? onBack;

  double get height => icon != null
      ? AuthStyle.iconHeroHeight
      : sentence != null
      ? AuthStyle.stepHeroHeight
      : AuthStyle.loginHeroHeight;

  @override
  State<AuthHero> createState() => _AuthHeroState();
}

class _AuthHeroState extends State<AuthHero> with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 4500));
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 8));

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
    final sentence = widget.sentence;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ClipRect(
        child: SizedBox(
          height: widget.height + top,
          child: CustomPaint(
            painter: _HeroBackground(CurvedAnimation(parent: _drift, curve: Curves.easeInOut)),
            child: Padding(
              padding: EdgeInsets.only(top: top),
              child: icon != null
                  ? _iconContent(icon)
                  : sentence != null
                  ? _stepContent(sentence)
                  : _login(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _login() => Stack(
    clipBehavior: Clip.none,
    children: [
      const Positioned(left: 24, top: 24, child: _AuthLogo(markSize: 30, gap: 10, textHeight: 26)),
      const Positioned(
        left: 24,
        top: 64,
        child: Text('pare brže od poruke.', style: TextStyle(fontSize: 13, height: 18 / 13, color: AuthStyle.heroSlogan)),
      ),
      // Slike imaju prostor za sjenu oko sebe, pa su pozicije pomjerene za taj rub
      Positioned(right: -86, top: 10, child: _art('assets/images/hero_phone.png', width: 312)),
      Positioned(left: -38, top: 88, child: _card(degrees: -10)),
    ],
  );

  Widget _stepContent(String sentence) => Stack(
    clipBehavior: Clip.none,
    children: [
      // Na ekranu užem od dizajna kartica ide udesno, da ne prekrije rečenicu
      Positioned(
        right: -94 - math.max(0, AuthStyle.designWidth - MediaQuery.sizeOf(context).width),
        top: -6,
        child: _card(degrees: 8),
      ),
      _backButton(),
      Positioned(
        left: 24,
        bottom: 34,
        width: 180,
        child: Text(
          sentence,
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontSize: 21,
            height: 26 / 21,
            fontWeight: FontWeight.w600,
            color: AuthStyle.heroText,
          ),
        ),
      ),
    ],
  );

  Widget _iconContent(IconData icon) => Stack(
    children: [
      _backButton(),
      const Positioned(
        right: 20,
        top: 26,
        child: Opacity(opacity: 0.9, child: _AuthLogo(markSize: 18, gap: 6, textHeight: 16)),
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

  Widget _backButton() => Positioned(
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
  );

  /// Kartica koja lagano pluta. Zakreće se oko svog centra, koji nije centar slike (sjena je ispod duža).
  Widget _card({required double degrees}) => AnimatedBuilder(
    animation: _float,
    builder: (_, child) => Transform.translate(
      offset: Offset(0, 6 * (1 - Curves.easeInOut.transform(_float.value))),
      child: child,
    ),
    child: Transform.rotate(
      angle: degrees * math.pi / 180,
      origin: const Offset(0, -24),
      child: _art('assets/images/hero_card.png', width: 326),
    ),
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

/// Znak i natpis složeni s razmakom iz dizajna, koji je širi nego u horizontalnom logotipu.
class _AuthLogo extends StatelessWidget {
  const _AuthLogo({required this.markSize, required this.gap, required this.textHeight});

  final double markSize;
  final double gap;
  final double textHeight;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Torvin',
    image: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: gap,
      children: [
        SvgPicture.asset('assets/images/torvin_mark_white.svg', height: markSize, excludeFromSemantics: true),
        SvgPicture.asset('assets/images/torvin_wordmark_white.svg', height: textHeight, excludeFromSemantics: true),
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
