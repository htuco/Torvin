import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../formatting/date_formatter.dart';
import '../theme/app_constants.dart';
import 'field_note.dart';
import 'torvin_dialog.dart';

/// Polje datuma kao `TorvinDropdownField`: labela iznad, datum u polju s ikonom kalendara, a ispod objašnjenje ili
/// greška. Dodir otvara `DatePicker` (upute §6), pa se datum ne kuca. Opcionalni datum ima X koji ga briše.
class DateField extends FormField<DateTime> {
  DateField({
    super.key,
    required String label,
    required DateTime firstDate,
    required DateTime lastDate,
    required ValueChanged<DateTime?> onChanged,
    String hint = 'Izaberite datum',
    // Dan na kojem se kalendar otvara dok datum nije izabran, a bez njega je to `firstDate`
    DateTime? openAt,
    String? helper,
    bool optional = false,
    super.initialValue,
    super.validator,
    super.forceErrorText,
    super.autovalidateMode = AutovalidateMode.onUserInteraction,
    super.enabled,
  }) : super(
          builder: (field) {
            final context = field.context;
            final theme = Theme.of(context);
            final inputTheme = theme.inputDecorationTheme;
            final hasError = field.errorText != null;
            final value = field.value;
            final enabled = field.widget.enabled;
            final iconColor = theme.colorScheme.onSurfaceVariant;

            void change(DateTime? date) {
              field.didChange(date);
              onChanged(date);
            }

            Future<void> pick() async {
              final picked = await showDatePicker(
                context: context,
                firstDate: firstDate,
                lastDate: lastDate,
                initialDate: value == null || value.isBefore(firstDate) || value.isAfter(lastDate)
                    ? openAt ?? firstDate
                    : value,
                // Datum se bira samo kalendarom, bez prelaza na ručni unos
                initialEntryMode: DatePickerEntryMode.calendarOnly,
                // Zatamnjenje kao svaki dijalog iz dizajna (`TorvinDialog`), a ne Materialov providni crni sloj
                barrierColor: Colors.transparent,
                builder: (_, child) => DialogBackdrop(child: child!),
              );
              if (picked != null) {
                change(picked);
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // "(opciono)" je tanji od labele (1k), kao u `TorvinTextField`
                Text.rich(
                  TextSpan(
                    text: label,
                    children: [
                      if (optional)
                        const TextSpan(text: ' (opciono)', style: TextStyle(fontWeight: FontWeight.w400)),
                    ],
                  ),
                  style: FieldNote.labelStyle(theme),
                ),
                const SizedBox(height: AppConstants.spacingSM),
                InkWell(
                  onTap: enabled ? pick : null,
                  borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                  child: InputDecorator(
                    textAlignVertical: TextAlignVertical.center,
                    isEmpty: value == null,
                    decoration: InputDecoration(
                      enabled: enabled,
                      hintText: hint,
                      // Greška ide u `FieldNote`, pa se ivica bira ovdje, isto kao u `TorvinTextField`
                      enabledBorder: hasError ? inputTheme.errorBorder : null,
                      // Kalendar stoji 16 od ivice, kao strelica `TorvinDropdownField`, bez Materialovog kvadrata 48.
                      // X je dugme 48, da se lako pogodi
                      suffixIcon: optional && value != null && enabled
                          ? IconButton(
                              tooltip: 'Ukloni datum',
                              icon: Icon(LucideIcons.x, size: AppConstants.iconSize, color: iconColor),
                              onPressed: () => change(null),
                            )
                          : Padding(
                              padding: const EdgeInsets.only(right: AppConstants.spacingMD),
                              child: Icon(LucideIcons.calendar, size: AppConstants.iconSize, color: iconColor),
                            ),
                      suffixIconConstraints: optional && value != null && enabled ? null : const BoxConstraints(),
                    ).applyDefaults(inputTheme),
                    child: value == null
                        ? null
                        // Onemogućeno polje ima sekundarni tekst (DS), kao `TorvinTextField`
                        : Text(
                            DateFormatter.date(value),
                            style: enabled
                                ? theme.textTheme.bodyLarge
                                : theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                  ),
                ),
                FieldNote(error: field.errorText, helper: helper),
              ],
            );
          },
        );
}
