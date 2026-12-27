import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../cards/card_response.dart';
import '../formatting/date_formatter.dart';
import '../theme/app_constants.dart';
import '../theme/app_theme.dart';
import '../theme/card_skin.dart';
import 'card_network_logo.dart';

/// Lice virtuelne kartice (dizajn v3 §2): jedna komponenta za karusel, snop u listi i detalje. Crta se na širini 320
/// i srazmjerno skalira, pa je ista na svakoj širini. Pun broj kartice se nikad ne čuva ni ne prosljeđuje.
class TorvinCard extends StatelessWidget {
  const TorvinCard({
    super.key,
    required this.last4Digits,
    required this.holderName,
    required this.expiresAt,
    required this.skin,
    required this.typeName,
    required this.currency,
    this.network,
    this.blockedLabel,
    this.digitsOnTop = false,
  });

  /// Širina na kojoj su zadane mjere i omjer ISO kartice.
  static const double width = 320;
  static const double aspectRatio = 1.586;

  final String last4Digits;
  final String holderName;
  final DateTime expiresAt;
  final CardSkin skin;

  /// Naziv tipa iz referentnih podataka ("Debitna").
  final String typeName;
  final String currency;

  /// Bez mreže kartica nema njen logo.
  final CardNetwork? network;

  /// Status kartice koja se ne može koristiti ("Blokirana"), u oznaci s katancem preko sive kartice.
  final String? blockedLabel;

  /// Zadnje četiri cifre i pri vrhu, dok ostatak kartice pokriva druga kartica u snopu.
  final bool digitsOnTop;

  bool get _blocked => blockedLabel != null;

  @override
  Widget build(BuildContext context) {
    final skin = _blocked ? CardSkin.blocked : this.skin;
    return Semantics(
      container: true,
      label:
          '$typeName kartica${network == null ? '' : ' ${network!.apiName}'} ${CardResponse.mask(last4Digits)}, '
          '$holderName, važi do ${DateFormatter.cardExpiry(expiresAt)}${_blocked ? ', $blockedLabel' : ''}',
      excludeSemantics: true,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppConstants.cardFaceMaxWidth),
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: FittedBox(
              // Kartica je crtež, pa se njen tekst ne povećava sa sistemskim fontom
              child: MediaQuery.withNoTextScaling(
                child: SizedBox(width: width, height: width / aspectRatio, child: _face(skin)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _face(CardSkin skin) {
    const radius = BorderRadius.all(Radius.circular(AppConstants.cardFaceRadius));
    const text = TextStyle(fontFamily: AppTheme.fontFamily, color: CardSkin.ink);
    final small = text.copyWith(
      fontSize: 11,
      height: 14 / 11,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.88,
      color: skin.secondary,
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: skin.base, borderRadius: radius, boxShadow: const [AppConstants.cardFaceShadow]),
      foregroundDecoration: BoxDecoration(borderRadius: radius, border: Border.all(color: CardSkin.edge)),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            top: -14,
            child: CustomPaint(size: const Size.square(250), painter: TorvinMarkPainter(skin.motif)),
          ),
          Positioned(
            left: -width * 0.3,
            top: -width / aspectRatio * 0.6,
            width: width * 0.9,
            height: width / aspectRatio * 1.2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(colors: [skin.glow, skin.glow.withAlpha(0)]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const CustomPaint(size: Size.square(20), painter: TorvinMarkPainter(CardSkin.ink)),
                    const SizedBox(width: 7),
                    Text('Torvin', style: text.copyWith(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(width: AppConstants.spacingMD),
                    // Dug naziv tipa iz šifarnika se skrati, a ne prelijeva
                    Expanded(
                      child: Text(
                        '$typeName · $currency'.toUpperCase(),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: small.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const Row(
                  children: [
                    _Chip(width: 38, height: 28, radius: 7, lines: true),
                    SizedBox(width: 10),
                    CustomPaint(size: Size.square(20), painter: _ContactlessPainter()),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      CardResponse.mask(last4Digits),
                      style: text.copyWith(
                        fontSize: 18,
                        height: 22 / 18,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 1.8,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Dugo ime se skrati, da datum i mreža ostanu na kartici
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  holderName.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: small,
                                ),
                              ),
                              const SizedBox(width: AppConstants.spacingMD),
                              Text(DateFormatter.cardExpiry(expiresAt), style: small),
                            ],
                          ),
                        ),
                        if (network case final network?) ...[
                          const SizedBox(width: AppConstants.spacingMD),
                          CardNetworkLogo(network, height: AppConstants.cardNetworkLogoHeight),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (digitsOnTop)
            Positioned(
              top: 42,
              right: 20,
              child: Text(
                CardResponse.mask(last4Digits),
                style: small.copyWith(
                  fontWeight: FontWeight.w600,
                  color: CardSkin.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          if (blockedLabel case final label?)
            Positioned.fill(
              child: ColoredBox(
                color: CardSkin.blockedVeil,
                child: Center(
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: CardSkin.blockedPill,
                      borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppConstants.spacingSM,
                      children: [
                        const Icon(LucideIcons.lock, size: 16, color: CardSkin.blockedPillText),
                        Text(
                          label,
                          style: text.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: CardSkin.blockedPillText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Mala kartica 48×32 za redove liste: boja varijante, T gore lijevo i zlatni čip dolje lijevo.
class TorvinMiniCard extends StatelessWidget {
  const TorvinMiniCard({super.key, required this.skin, this.blocked = false});

  final CardSkin skin;
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppConstants.miniCardWidth,
      height: AppConstants.miniCardHeight,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: (blocked ? CardSkin.blocked : skin).base,
        borderRadius: BorderRadius.circular(AppConstants.miniCardRadius),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppConstants.miniCardRadius),
        border: Border.all(color: CardSkin.miniEdge),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CustomPaint(size: Size.square(10), painter: TorvinMarkPainter(CardSkin.ink)),
          _Chip(width: 10, height: 7, radius: 2),
        ],
      ),
    );
  }
}

/// Zlatni čip s linijama kontakata.
class _Chip extends StatelessWidget {
  const _Chip({required this.width, required this.height, required this.radius, this.lines = false});

  final double width;
  final double height;
  final double radius;
  final bool lines;

  @override
  Widget build(BuildContext context) {
    const line = BorderSide(color: CardSkin.chipLine);
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: CardSkin.chipEdge),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: CardSkin.chip,
          stops: [0, 0.55, 1],
        ),
      ),
      child: lines
          ? const Stack(
              children: [
                Positioned.fill(
                  left: 12,
                  right: 12,
                  child: DecoratedBox(decoration: BoxDecoration(border: Border.symmetric(vertical: line))),
                ),
                Positioned.fill(
                  top: 9,
                  bottom: 9,
                  child: DecoratedBox(decoration: BoxDecoration(border: Border.symmetric(horizontal: line))),
                ),
              ],
            )
          : null,
    );
  }
}

/// Znak "T" iz logotipa (`torvin-mark`, viewBox 140 140 315 315).
class TorvinMarkPainter extends CustomPainter {
  const TorvinMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(147, 149)
      ..lineTo(395, 149)
      ..cubicTo(425, 149, 445, 185, 446, 220)
      ..lineTo(350, 220)
      ..lineTo(350, 382)
      ..lineTo(257, 446)
      ..lineTo(257, 268)
      ..cubicTo(292, 258, 318, 240, 340, 222)
      ..lineTo(210, 221)
      ..cubicTo(178, 221, 163, 190, 147, 149)
      ..close();
    canvas
      ..scale(size.width / 315)
      ..translate(-140, -140)
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(TorvinMarkPainter oldDelegate) => oldDelegate.color != color;
}

/// Beskontaktni znak: tri luka otvorena ulijevo, na mreži 24.
class _ContactlessPainter extends CustomPainter {
  const _ContactlessPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = CardSkin.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.scale(size.width / 24);
    for (final (x, top, radius) in const [(4.5, 9.0, 4.0), (8.5, 6.5, 8.0), (12.5, 4.0, 12.0)]) {
      final path = Path()
        ..moveTo(x, top)
        ..arcToPoint(Offset(x, 24 - top), radius: Radius.circular(radius));
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_ContactlessPainter oldDelegate) => false;
}
