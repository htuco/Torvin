import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';
import '../theme/torvin_colors.dart';
import 'torvin_text_field.dart';

/// Polje za iznos u našem obliku (`1.245,00`). Propušta samo cifre, tačku i zarez, pa se minus ne može ukucati.
/// Tekst se pretvara u feninge kroz `MoneyFormatter.parseCents`, nikad kroz `double.parse`.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    this.currency,
    this.hint = '0,00',
    this.helper,
    this.forceErrorText,
    this.onChanged,
    this.optional = false,
    this.highlighted = false,
    this.onClear,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;

  /// Kod valute iza iznosa (valuta kartice). Bez njega polje nema sufiks.
  final String? currency;
  final String hint;
  final String? helper;
  final String? forceErrorText;
  final ValueChanged<String>? onChanged;

  /// Labela s "(opciono)" (npr. iznos na QR kodu za primanje).
  final bool optional;

  /// Ivica fokusa i kad polje nije u fokusu.
  final bool highlighted;

  /// "X" ispred valute, koji briše iznos.
  final VoidCallback? onClear;

  /// Isti unos ima i `AmountCardField` na mobilnoj.
  static final allowedInput = FilteringTextInputFormatter.allow(RegExp('[0-9.,]'));

  @override
  Widget build(BuildContext context) {
    final currency = this.currency;
    final onClear = this.onClear;
    return TorvinTextField(
      controller: controller,
      label: label,
      optional: optional,
      highlighted: highlighted,
      hint: hint,
      helper: helper,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [allowedInput],
      suffix: currency == null && onClear == null
          ? null
          // Red drži valutu u sredini polja: sufiks dobija cijelu visinu polja
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onClear != null) _ClearButton(onPressed: onClear),
                if (currency != null)
                  Padding(
                    padding: const EdgeInsets.only(right: AppConstants.spacingMD),
                    child: Text(
                      currency,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
              ],
            ),
      forceErrorText: forceErrorText,
      onChanged: onChanged,
      validator: validator,
    );
  }
}

class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: 'Obriši iznos',
      onPressed: onPressed,
      icon: Container(
        width: AppConstants.fieldClearSize,
        height: AppConstants.fieldClearSize,
        decoration: BoxDecoration(color: scheme.outline, shape: BoxShape.circle),
        child: Icon(LucideIcons.x, size: AppConstants.fieldClearIconSize, color: context.torvinColors.neutralChip),
      ),
    );
  }
}
