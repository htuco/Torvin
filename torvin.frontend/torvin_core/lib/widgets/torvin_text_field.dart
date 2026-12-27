import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_constants.dart';
import 'field_note.dart';

/// Polje forme kao u dizajnu v2: labela iznad polja, placeholder u polju, a ispod objašnjenje formata ili greška
/// s ikonom. Labela se ne smanjuje u ivicu polja kao kod Material `labelText`.
///
/// Radi kao `TextFormField`: validator i `forceErrorText` (greška s backenda). Polje se provjerava poslije svoje
/// izmjene, a ne kad korisnik mijenja drugo polje, pa prazno polje koje još nije dirano ne javlja grešku. Sva polja
/// se provjere pri slanju forme (`formKey.currentState!.validate()`).
class TorvinTextField extends FormField<String> {
  TorvinTextField({
    super.key,
    required String label,
    required TextEditingController controller,
    FocusNode? focusNode,
    String? hint,
    String? helper,
    FormFieldValidator<String>? validator,
    super.forceErrorText,
    super.autovalidateMode = AutovalidateMode.onUserInteraction,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onFieldSubmitted,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    Iterable<String>? autofillHints,
    bool obscureText = false,
    int minLines = 1,
    int maxLines = 1,
    Widget? prefix,
    Widget? suffix,
    bool optional = false,
    // Tanji dodatak labeli s vlastitim tekstom ("(nije obavezan)")
    String? labelNote,
    // Razmak oko `prefix`, kad nije obična ikona (čip s pozivnim brojem)
    EdgeInsets prefixPadding = const EdgeInsets.only(left: AppConstants.spacingMD, right: AppConstants.spacingXS),
    // Link desno od labele ("Zaboravljena lozinka?")
    Widget? labelAction,
    // Ivica greške bez poruke ispod polja, kad poruka stoji na drugom mjestu (okvir greške prijave)
    bool highlightError = false,
    // Ivica fokusa i bez fokusa, kad polje ima vrijednost koja već važi (iznos u QR kodu)
    bool highlighted = false,
    super.enabled,
  }) : super(
          initialValue: controller.text,
          // Validira se tekst iz controllera, pa je provjera tačna i kad ekran sam upiše vrijednost (npr. email)
          validator: validator == null ? null : (_) => validator(controller.text),
          builder: (field) {
            final theme = Theme.of(field.context);
            final inputTheme = theme.inputDecorationTheme;
            final hasError = field.errorText != null || highlightError;
            // "(opciono)" je tanji od labele (1k)
            final labelText = Text.rich(
              TextSpan(
                text: label,
                children: [
                  if (optional) const TextSpan(text: ' (opciono)', style: TextStyle(fontWeight: FontWeight.w400)),
                  if (labelNote != null)
                    TextSpan(
                      text: ' $labelNote',
                      style: TextStyle(fontWeight: FontWeight.w400, color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
              style: FieldNote.labelStyle(theme),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (labelAction == null)
                  labelText
                else
                  // Uz veći tekst link prelazi u novi red umjesto da se prelije
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppConstants.spacingSM,
                    children: [labelText, labelAction],
                  ),
                const SizedBox(height: AppConstants.spacingSM),
                TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  obscureText: obscureText,
                  minLines: minLines,
                  maxLines: maxLines,
                  keyboardType: keyboardType,
                  textInputAction: textInputAction,
                  textCapitalization: textCapitalization,
                  inputFormatters: inputFormatters,
                  autofillHints: autofillHints,
                  // Onemogućeno polje ima sekundarni tekst (DS), a `style` bi inače pregazio Materialovu boju
                  style: enabled
                      ? theme.textTheme.bodyLarge
                      : theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  onChanged: (value) {
                    field.didChange(value);
                    onChanged?.call(value);
                  },
                  onSubmitted: onFieldSubmitted,
                  decoration: InputDecoration(
                    hintText: hint,
                    // Ikona lijevo (lupa) stoji 16 od ivice i 8 od teksta, bez Materialovog kvadrata 48. Material 3
                    // sam dodaje 4 između ikone i teksta (`prefixToInputGap`), pa je ovdje desno samo 4
                    prefixIcon: prefix == null
                        ? null
                        : Padding(padding: prefixPadding, child: prefix),
                    prefixIconConstraints: prefix == null ? null : const BoxConstraints(),
                    // Tema drži polje na tačno 48, a višeredno (obrazloženje, 1q) raste od 72, s 12 iznad i ispod
                    // teksta
                    constraints: maxLines > 1
                        ? const BoxConstraints(minHeight: AppConstants.multilineFieldMinHeight)
                        : null,
                    contentPadding: maxLines > 1
                        ? const EdgeInsets.symmetric(
                            horizontal: AppConstants.spacingMD,
                            vertical: AppConstants.spacingRow,
                          )
                        : null,
                    suffixIcon: suffix,
                    // Greška ne ide u Material red ispod polja nego u `FieldNote`, pa se ivica bira ovdje
                    enabledBorder: hasError ? inputTheme.errorBorder : (highlighted ? inputTheme.focusedBorder : null),
                    focusedBorder: hasError ? inputTheme.focusedErrorBorder : null,
                  ),
                ),
                FieldNote(error: field.errorText, helper: helper),
              ],
            );
          },
        );
}
