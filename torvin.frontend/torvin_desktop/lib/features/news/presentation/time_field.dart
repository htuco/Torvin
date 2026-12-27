import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Polje vremena kao `DateField`: labela iznad, vrijeme "09:00" u polju s ikonom sata, a ispod greška. Klik otvara sat
/// od 24 sata, pa se vrijeme ne kuca (upute §6).
class TimeField extends FormField<TimeOfDay> {
  TimeField({
    super.key,
    required String label,
    required ValueChanged<TimeOfDay> onChanged,
    super.initialValue,
    super.validator,
    super.autovalidateMode = AutovalidateMode.onUserInteraction,
    super.enabled,
  }) : super(
         builder: (field) {
           final context = field.context;
           final theme = Theme.of(context);
           final inputTheme = theme.inputDecorationTheme;
           final value = field.value;

           Future<void> pick() async {
             final picked = await showTimePicker(
               context: context,
               initialTime: value ?? TimeOfDay.now(),
               initialEntryMode: TimePickerEntryMode.dialOnly,
               // Zatamnjenje kao svaki dijalog iz dizajna, kao `DateField`
               barrierColor: Colors.transparent,
               builder: (context, child) => MediaQuery(
                 data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
                 child: DialogBackdrop(child: child!),
               ),
             );
             if (picked != null) {
               field.didChange(picked);
               onChanged(picked);
             }
           }

           return Column(
             crossAxisAlignment: CrossAxisAlignment.stretch,
             children: [
               Text(label, style: FieldNote.labelStyle(theme)),
               const SizedBox(height: AppConstants.spacingSM),
               InkWell(
                 onTap: field.widget.enabled ? pick : null,
                 borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                 child: InputDecorator(
                   textAlignVertical: TextAlignVertical.center,
                   isEmpty: value == null,
                   decoration: InputDecoration(
                     enabled: field.widget.enabled,
                     hintText: 'Izaberite vrijeme',
                     enabledBorder: field.hasError ? inputTheme.errorBorder : null,
                     suffixIcon: Padding(
                       padding: const EdgeInsets.only(right: AppConstants.spacingMD),
                       child: Icon(
                         LucideIcons.clock,
                         size: AppConstants.iconSize,
                         color: theme.colorScheme.onSurfaceVariant,
                       ),
                     ),
                     suffixIconConstraints: const BoxConstraints(),
                   ).applyDefaults(inputTheme),
                   child: value == null
                       ? null
                       : Text(
                           DateFormatter.time(DateTime(2000, 1, 1, value.hour, value.minute)),
                           // Onemogućeno polje ima sekundarni tekst (DS), kao `DateField`
                           style: field.widget.enabled
                               ? theme.textTheme.bodyLarge
                               : theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                         ),
                 ),
               ),
               FieldNote(error: field.errorText),
             ],
           );
         },
       );
}
