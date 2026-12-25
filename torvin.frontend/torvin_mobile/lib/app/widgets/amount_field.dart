import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:torvin_core/torvin_core.dart';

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

  static final _allowed = FilteringTextInputFormatter.allow(RegExp('[0-9.,]'));

  @override
  Widget build(BuildContext context) {
    final currency = this.currency;
    return TorvinTextField(
      controller: controller,
      label: label,
      optional: optional,
      hint: hint,
      helper: helper,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [_allowed],
      suffix: currency == null
          ? null
          // `Center` drži valutu u sredini polja: sufiks dobija cijelu visinu polja
          : Center(
              widthFactor: 1,
              child: Padding(
                padding: const EdgeInsets.only(right: AppConstants.spacingMD),
                child: Text(
                  currency,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ),
      forceErrorText: forceErrorText,
      onChanged: onChanged,
      validator: validator,
    );
  }
}

/// Kartica iznosa u formi slanja (1k): labela u kartici, iznos 36/44 bez okvira polja i valuta u pilu, a ispod
/// `child` (brze sume). Unos, validacija i pretvaranje u feninge su isti kao u `AmountField`. Greška stoji ispod
/// kartice, a ivica kartice je tada 2 u boji greške (1m).
class AmountCardField extends FormField<String> {
  AmountCardField({
    super.key,
    required TextEditingController controller,
    required String label,
    required String currency,
    required FormFieldValidator<String> validator,
    super.forceErrorText,
    ValueChanged<String>? onChanged,
    Widget? child,
  }) : super(
          initialValue: controller.text,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          // Kao `TorvinTextField`: provjerava se tekst iz controllera, i kad ga upiše brza suma ili QR kod
          validator: (_) => validator(controller.text),
          builder: (field) {
            final theme = Theme.of(field.context);
            final scheme = theme.colorScheme;
            final hasError = field.errorText != null;
            final border = hasError ? AppConstants.borderWidthMedium : AppConstants.borderWidthThin;
            final amountStyle = theme.textTheme.displaySmall;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  // Deblja ivica greške ide na račun paddinga, da kartica ne promijeni veličinu (1m)
                  padding: EdgeInsets.all(AppConstants.spacingMD + AppConstants.borderWidthThin - border),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppConstants.radiusCard),
                    border: Border.all(color: hasError ? scheme.error : scheme.outline, width: border),
                    // Kartica s greškom je bez sjene (1m)
                    boxShadow: hasError ? null : const [AppConstants.cardShadow],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(label, style: FieldNote.labelStyle(theme)),
                      const SizedBox(height: AppConstants.spacingXS),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controller,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [AmountField._allowed],
                              style: amountStyle,
                              onChanged: (value) {
                                field.didChange(value);
                                onChanged?.call(value);
                              },
                              // Bez okvira, pozadine, visine i paddinga polja iz teme: iznos je tekst u kartici
                              decoration: InputDecoration(
                                isCollapsed: true,
                                hintText: '0,00',
                                hintStyle: amountStyle?.copyWith(color: scheme.onSurfaceVariant),
                                filled: false,
                                contentPadding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppConstants.spacingRow),
                          // Bez strelice, jer valutu određuje kartica s koje se šalje
                          Container(
                            height: AppConstants.currencyPillHeight,
                            padding: const EdgeInsets.symmetric(horizontal: AppConstants.amountPillPadding),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                            ),
                            child: Text(
                              currency,
                              style: theme.textTheme.titleSmall?.copyWith(color: scheme.onPrimaryContainer),
                            ),
                          ),
                        ],
                      ),
                      if (child != null) ...[const SizedBox(height: AppConstants.spacingRow), child],
                    ],
                  ),
                ),
                FieldNote(error: field.errorText),
              ],
            );
          },
        );
}
