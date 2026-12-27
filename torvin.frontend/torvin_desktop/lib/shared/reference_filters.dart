import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'filter_bar.dart';

/// Izbor iz šifarnika: naziv je vidljiv, a vrijednost je ID. Dok se šifarnik učitava, ostaje samo "Svi".
class ReferenceDropdown extends StatelessWidget {
  const ReferenceDropdown({
    super.key,
    required this.width,
    required this.value,
    required this.allLabel,
    required this.items,
    required this.onChanged,
  });

  final double width;
  final int? value;
  final String allLabel;
  final List<(int, String)> items;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return FilterDropdown<int?>(
      width: width,
      value: items.any((item) => item.$1 == value) ? value : null,
      items: [
        DropdownMenuItem(child: Text(allLabel, maxLines: 1, overflow: TextOverflow.ellipsis)),
        for (final (id, name) in items)
          DropdownMenuItem(
            value: id,
            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Statusi ili tipovi filtera koji nisu učitani: poruka servera i ponovni pokušaj.
class ReferenceFilterError extends StatelessWidget {
  const ReferenceFilterError({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppConstants.spacingMD, 0, AppConstants.spacingMD, AppConstants.spacingRow),
      child: Row(
        children: [
          Expanded(
            // FieldNote ima razmak samo iznad, pa isti razmak ispod drži poruku u visini natpisa dugmeta.
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppConstants.spacingSM),
              child: FieldNote(error: 'Statusi ili tipovi nisu učitani. ${ApiException.messageOf(error)}'),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
        ],
      ),
    );
  }
}
