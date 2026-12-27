import 'package:material_ui/material_ui.dart';

import '../formatting/money_formatter.dart';
import '../theme/torvin_colors.dart';

/// Iznos u formatu `1.245,00 BAM`. Uz `signed` priliv je zelen s `+`, a odliv crven s `−`
/// (red transakcije); bez njega je iznos u boji teksta (balans).
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.currency = MoneyFormatter.defaultCurrency,
    this.signed = false,
    this.style,
    this.hidden = false,
    this.currencySize,
  });

  /// Umjesto cifara kad korisnik sakrije iznose (`•••••• BAM`). Valuta ostaje, da se vidi koji je red koji.
  static const String hiddenDigits = '••••••';
  static const String hiddenLabel = 'Iznos je sakriven';

  final num amount;
  final String currency;
  final bool signed;

  /// Podrazumijevano `titleMedium` (DS: iznos 16/24).
  final TextStyle? style;

  /// Sakriven iznos (oko na Početnoj): bez cifara i bez boje smjera.
  final bool hidden;

  /// Valuta manjim slovima od iznosa (ukupan balans 1b: iznos 36, valuta 20). Bez nje je cijeli tekst isti.
  final double? currencySize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final baseStyle = style ?? theme.textTheme.titleMedium;
    final cents = MoneyFormatter.roundToCents(amount);

    final color = hidden || !signed || cents == 0
        ? theme.colorScheme.onSurface
        : (cents > 0 ? colors.successText : colors.errorText);
    final formatted =
        hidden ? '$hiddenDigits $currency' : MoneyFormatter.format(amount, currency: currency, signed: signed);
    final textStyle = baseStyle?.copyWith(
      color: color,
      // Cifre iste širine, da se iznosi u listi poravnaju
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final semanticsLabel = hidden ? hiddenLabel : null;

    final currencySize = this.currencySize;
    if (currencySize == null) {
      return Text(formatted, semanticsLabel: semanticsLabel, style: textStyle);
    }

    // Tekst uvijek završava s " <valuta>", pa je iznos sve prije toga
    final number = formatted.substring(0, formatted.length - currency.length);
    return Text.rich(
      TextSpan(text: number, children: [TextSpan(text: currency, style: TextStyle(fontSize: currencySize))]),
      semanticsLabel: semanticsLabel ?? formatted,
      style: textStyle,
    );
  }
}
