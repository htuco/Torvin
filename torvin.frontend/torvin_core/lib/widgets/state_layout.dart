import 'package:material_ui/material_ui.dart';

import '../theme/app_constants.dart';

/// Kvadrat ikone praznog stanja i greške: zaobljenje 20, ikona u sredini.
class StateIconBox extends StatelessWidget {
  const StateIconBox({
    super.key,
    required this.icon,
    required this.background,
    required this.color,
    this.size = AppConstants.emptyIconBox,
    this.iconSize = AppConstants.emptyIconSize,
  });

  final IconData icon;
  final Color background;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppConstants.radiusCard)),
      child: Icon(icon, size: iconSize, color: color),
    );
  }
}

/// Raspored stanja preko cijelog ekrana (1i, 1j, 1n, 1r): ikona, naslov 20/28, poruka 15/22 do 280 i akcija.
/// Razmaci su 16 do naslova i 12 do poruke (1i: 24 i 16), a sadržaj je centriran iznad donjeg razmaka, pa stoji malo
/// iznad sredine.
class ScreenStateLayout extends StatelessWidget {
  const ScreenStateLayout({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.bottomInset,
    this.action,
    this.actionGap = AppConstants.spacingMD,
    this.iconGap = AppConstants.spacingMD,
    this.messageGap = AppConstants.spacingRow,
    this.messageWidth = AppConstants.screenStateMessageWidth,
  });

  final Widget icon;
  final String title;
  final String message;
  final double bottomInset;
  final Widget? action;

  /// Razmak od poruke do akcije: 16, a glavno dugme 20 (1n).
  final double actionGap;

  /// Razmak od ikone do naslova: 16, a ispod isprekidane kartice 24 (1i).
  final double iconGap;

  /// Razmak od naslova do poruke: 12, a u 1i 16.
  final double messageGap;

  /// Najveća širina poruke: 280, a na desktopu admina 420 (2b, 2e).
  final double messageWidth;

  /// Naslov stanja preko cijelog ekrana: 20/28, 600.
  static TextStyle? titleStyle(ThemeData theme) => theme.textTheme.titleLarge?.copyWith(
        fontSize: AppConstants.screenStateTitleSize,
        height: AppConstants.screenStateTitleLineHeight / AppConstants.screenStateTitleSize,
      );

  /// Poruka stanja preko cijelog ekrana: 15/22, sekundarna.
  static TextStyle? messageStyle(ThemeData theme) =>
      theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final action = this.action;

    return Padding(
      // Ono što stoji preko dna (dock na mobilnoj) ne smije prekriti akciju, a na desktopu je nula
      padding: EdgeInsets.fromLTRB(
        AppConstants.spacingLG,
        0,
        AppConstants.spacingLG,
        bottomInset + MediaQuery.paddingOf(context).bottom,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            SizedBox(height: iconGap),
            Text(title, style: titleStyle(theme), textAlign: TextAlign.center),
            SizedBox(height: messageGap),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: messageWidth),
              child: Text(message, style: messageStyle(theme), textAlign: TextAlign.center),
            ),
            if (action != null) ...[SizedBox(height: actionGap), action],
          ],
        ),
      ),
    );
  }
}
