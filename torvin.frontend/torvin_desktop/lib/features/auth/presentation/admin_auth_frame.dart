import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Mjere i boje prijave za administratore (`dizajn-admin-auth`), koje ostatak desktopa nema.
abstract final class AdminAuthStyle {
  static const double panelWidth = 540;
  static const double narrowPanelWidth = 480;
  static const double narrowWindow = 1100;
  static const double formWidth = 380;
  static const double controlHeight = 52;
  static const double fieldGap = 20;

  /// Zaglavlje i dugme su 6 dalje od polja nego polja međusobno.
  static const double submitGap = fieldGap + 6;
  static const double logoLeft = 56;
  static const double logoTop = 58;
  static const double markSize = 48;
  static const double eyeIconSize = 19;
  static const double borderWidth = 1.5;
  static const String displayFont = 'Outfit';

  static const Color background = Color(0xFF08080A);
  static const Color field = Color(0xFF141417);
  static const Color fieldBorder = Color(0xFF2A2A2F);
  static const Color text = Color(0xFFFDFDFD);
  static const Color label = Color(0xFFB4B4BC);
  static const Color muted = Color(0xFF8B8B93);
  static const Color placeholder = Color(0xFF6B6B73);
  static const Color slogan = Color(0xFFA1A1AA);
  static const Color primary = Color(0xFFFB2C36);
  static const Color errorFill = Color(0xFF2A0D0F);
  static const Color errorRing = Color(0xFF5C1A1E);
  static const Color errorText = Color(0xFFFFB3B6);
  static const Color errorIcon = Color(0xFFFF6467);

  // Providnost panela je iz dizajna: linije s pozadine se nastavljaju ispod njega
  static const LinearGradient panel = LinearGradient(
    colors: [Color(0x4D0C0C0E), Color(0xB80C0C0E), Color(0xDB0C0C0E), Color(0xDB0C0C0E)],
    stops: [0, 0.14, 0.32, 1],
  );
  static const Color panelBorder = Color(0x12FFFFFF);
  static const Color focusRing = Color(0x26FB2C36);
  static const LinearGradient mark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF4A52), Color(0xFFE7000B), Color(0xFF8A0007)],
    stops: [0, 0.6, 1],
  );
  static const LinearGradient button = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF1F2A), Color(0xFFE7000B)],
  );
  static const BoxShadow buttonShadow = BoxShadow(color: Color(0x59E7000B), offset: Offset(0, 10), blurRadius: 24);
  static const Color buttonHighlight = Color(0x40FFFFFF);
}

/// Tema prijave: uvijek tamna, jer svijetla nije nacrtana, a pozadina je tamna slika.
ThemeData _adminAuthTheme() {
  final base = AppTheme.theme(AppTheme.darkScheme(), TorvinColors.dark, AdminAuthStyle.controlHeight);
  final text = base.textTheme;
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppConstants.radiusControl),
    borderSide: BorderSide(color: color, width: width),
    // Kao u `AppTheme`: bez Materialovog razmaka tekst stoji 16 od ivice
    gapPadding: 0,
  );
  final focused = border(AdminAuthStyle.primary, AdminAuthStyle.borderWidth);

  return base.copyWith(
    scaffoldBackgroundColor: AdminAuthStyle.background,
    // Dugme dok zahtjev traje uzima boju teksta odavde
    colorScheme: base.colorScheme.copyWith(onPrimary: AdminAuthStyle.text),
    // Tekst u polju je 15/500
    textTheme: text.copyWith(
      bodyLarge: text.bodyLarge!.copyWith(color: AdminAuthStyle.text, fontWeight: FontWeight.w500),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: AdminAuthStyle.field,
      hintStyle: text.bodyLarge!.copyWith(color: AdminAuthStyle.placeholder, fontWeight: FontWeight.w500),
      suffixIconColor: AdminAuthStyle.muted,
      // Material crta okvir po visini sadržaja, a ne po zadatoj visini, pa 52 daje tek vertikalni razmak
      contentPadding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: 15),
      border: border(AdminAuthStyle.fieldBorder, AppConstants.borderWidthThin),
      enabledBorder: border(AdminAuthStyle.fieldBorder, AppConstants.borderWidthThin),
      disabledBorder: border(AdminAuthStyle.fieldBorder, AppConstants.borderWidthThin),
      focusedBorder: _RingedBorder(focused),
      errorBorder: focused,
      focusedErrorBorder: focused,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: base.iconButtonTheme.style!.copyWith(
        foregroundColor: const WidgetStatePropertyAll(AdminAuthStyle.muted),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style!.copyWith(
        textStyle: WidgetStatePropertyAll(text.bodyLarge!.copyWith(fontWeight: FontWeight.w600)),
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: const WidgetStatePropertyAll(AdminAuthStyle.text),
        iconColor: const WidgetStatePropertyAll(AdminAuthStyle.text),
        iconSize: const WidgetStatePropertyAll(AppConstants.iconSize),
        side: const WidgetStatePropertyAll(BorderSide.none),
        backgroundBuilder: _buttonBackground,
      ),
    ),
    extensions: const [TorvinColors.dark, FieldLabelTheme(AdminAuthStyle.label)],
  );
}

/// Preliv odozgo prema dolje sa svijetlom linijom na vrhu i crvenom sjenom ispod.
Widget _buttonBackground(BuildContext context, Set<WidgetState> states, Widget? child) {
  final radius = BorderRadius.circular(AppConstants.radiusControl);
  final pressed = states.contains(WidgetState.hovered) || states.contains(WidgetState.pressed);
  return DecoratedBox(
    decoration: BoxDecoration(
      gradient: pressed ? null : AdminAuthStyle.button,
      color: pressed ? AdminAuthStyle.button.colors.last : null,
      borderRadius: radius,
      boxShadow: const [AdminAuthStyle.buttonShadow],
    ),
    child: CustomPaint(foregroundPainter: const _TopHighlight(), child: child),
  );
}

class _TopHighlight extends CustomPainter {
  const _TopHighlight();

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppConstants.radiusControl));
    // Razlika oblika i istog oblika spuštenog za 1 je linija samo uz gornju ivicu
    final line = Path.combine(
      PathOperation.difference,
      Path()..addRRect(outer),
      Path()..addRRect(outer.shift(const Offset(0, 1))),
    );
    canvas.drawPath(line, Paint()..color = AdminAuthStyle.buttonHighlight);
  }

  @override
  bool shouldRepaint(_TopHighlight oldDelegate) => false;
}

/// Ivica fokusa s prstenom 4 izvan polja.
class _RingedBorder extends OutlineInputBorder {
  _RingedBorder(OutlineInputBorder border)
    : super(borderRadius: border.borderRadius, borderSide: border.borderSide, gapPadding: border.gapPadding);

  static const double _ring = 4;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) {
    final field = borderRadius.toRRect(rect);
    canvas.drawDRRect(field.inflate(_ring), field, Paint()..color = AdminAuthStyle.focusRing);
    super.paint(
      canvas,
      rect,
      gapStart: gapStart,
      gapExtent: gapExtent,
      gapPercentage: gapPercentage,
      textDirection: textDirection,
    );
  }
}

/// Okvir ekrana prije ulaska u administraciju: slika s linijama preko cijelog prozora, logotip gore lijevo i panel s
/// formom desno. Prijava i obavezna promjena lozinke imaju isti okvir.
class AdminAuthFrame extends StatelessWidget {
  const AdminAuthFrame({super.key, required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  static final ThemeData _theme = _adminAuthTheme();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final panelWidth = width < AdminAuthStyle.narrowWindow ? AdminAuthStyle.narrowPanelWidth : AdminAuthStyle.panelWidth;
    return Theme(
      data: _theme,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Image(
              image: AssetImage('assets/images/admin_auth_background.webp'),
              fit: BoxFit.cover,
              alignment: Alignment.centerLeft,
              excludeFromSemantics: true,
            ),
            const Positioned(left: AdminAuthStyle.logoLeft, top: AdminAuthStyle.logoTop, child: _Logo()),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: panelWidth,
                decoration: const BoxDecoration(
                  gradient: AdminAuthStyle.panel,
                  border: Border(left: BorderSide(color: AdminAuthStyle.panelBorder)),
                ),
                // Skrol je preko cijelog panela, da točkić radi i pored forme, a prsten i sjena ne budu odsječeni
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingLG),
                          child: SizedBox(width: AdminAuthStyle.formWidth, child: _content()),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: const TextStyle(
            fontFamily: AdminAuthStyle.displayFont,
            fontWeight: FontWeight.w700,
            fontSize: 34,
            height: 40 / 34,
            letterSpacing: -0.34,
            color: AdminAuthStyle.text,
          ),
        ),
      ),
      const SizedBox(height: AppConstants.spacingSM),
      Text(
        subtitle,
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 15,
          height: 22 / 15,
          color: AdminAuthStyle.muted,
        ),
      ),
      const SizedBox(height: AdminAuthStyle.submitGap),
      child,
    ],
  );
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppConstants.spacingRow,
          children: [
            ShaderMask(
              shaderCallback: AdminAuthStyle.mark.createShader,
              child: const TorvinMark(height: AdminAuthStyle.markSize),
            ),
            const Text(
              'Torvin',
              style: TextStyle(
                fontFamily: AdminAuthStyle.displayFont,
                fontWeight: FontWeight.w600,
                fontSize: 34,
                height: 50 / 34,
                letterSpacing: -0.4,
                color: AdminAuthStyle.text,
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(left: 2, top: 13),
          child: Text(
            'Administracija sistema',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontWeight: FontWeight.w500,
              fontSize: 14,
              height: 20 / 14,
              letterSpacing: 0.2,
              color: AdminAuthStyle.slogan,
            ),
          ),
        ),
      ],
    );
  }
}

/// Greška iznad polja. Uvod je podebljan samo kad ga ima ("Pogrešni podaci za prijavu.").
class AdminAuthError extends StatelessWidget {
  const AdminAuthError(this.message, {super.key, this.title});

  final String message;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Semantics(
      liveRegion: true,
      child: Container(
        // S ivicom od 1 je 14 i 12, kao u dizajnu
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: AdminAuthStyle.errorFill,
          borderRadius: BorderRadius.circular(AppConstants.radiusControl),
          border: Border.all(color: AdminAuthStyle.errorRing),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            const Icon(LucideIcons.circleAlert, size: AppConstants.iconSize, color: AdminAuthStyle.errorIcon),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    if (title != null)
                      TextSpan(
                        text: '$title ',
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AdminAuthStyle.text),
                      ),
                    TextSpan(text: message),
                  ],
                ),
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13.5,
                  height: 20 / 13.5,
                  color: AdminAuthStyle.errorText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
