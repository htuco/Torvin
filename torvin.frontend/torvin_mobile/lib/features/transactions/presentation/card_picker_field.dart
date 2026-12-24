import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';

/// Izbor kartice s koje se šalje (1k): labela iznad, red 60 s minijaturom kartice u njenoj boji, nazivom, dostupnim
/// balansom i strelicom. Dodir otvara meni s karticama, kao čip kartice u historiji. Kartica je uvijek izabrana, pa
/// je jedina greška ona sa servera (`forceErrorText`), ispod reda, a ivica je tada 2 u boji greške.
class CardPickerField extends FormField<int> {
  CardPickerField({
    super.key,
    required String label,
    required List<CardResponse> cards,
    required int initialValue,
    required ValueChanged<int> onChanged,
    super.forceErrorText,
  }) : super(
          initialValue: initialValue,
          builder: (field) {
            final theme = Theme.of(field.context);
            final scheme = theme.colorScheme;
            final hasError = field.errorText != null;
            final card = cards.firstWhere((card) => card.id == field.value);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(label, style: FieldNote.labelStyle(theme)),
                const SizedBox(height: AppConstants.spacingSM),
                MenuAnchor(
                  // Meni ne zalazi pod dock (nalog u tabu); 8 je podrazumijevani razmak menija
                  reservedPadding: const EdgeInsets.all(AppConstants.spacingSM).withBottomInset(field.context),
                  menuChildren: [
                    for (final card in cards)
                      MenuItemButton(
                        onPressed: () {
                          field.didChange(card.id);
                          onChanged(card.id);
                        },
                        child: Text(card.label),
                      ),
                  ],
                  builder: (context, controller, _) => Material(
                    color: scheme.surfaceContainerLowest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                      side: BorderSide(
                        color: hasError ? scheme.error : scheme.outline,
                        width: hasError ? AppConstants.borderWidthMedium : AppConstants.borderWidthThin,
                      ),
                    ),
                    child: InkWell(
                      onTap: () => controller.isOpen ? controller.close() : controller.open(),
                      borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                      child: Container(
                        // Najmanja visina, da uz veliki font naziv i balans ne budu odsječeni
                        constraints: const BoxConstraints(minHeight: AppConstants.cardPickerHeight),
                        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD),
                        child: Row(
                          children: [
                            // Minijatura je u boji kartice iz liste, ista u obje teme (DS)
                            Container(
                              width: AppConstants.cardThumbnailWidth,
                              height: AppConstants.cardThumbnailHeight,
                              decoration: BoxDecoration(
                                color: CardAppearance.color(context.torvinColors, card.cardTypeId),
                                borderRadius: BorderRadius.circular(AppConstants.radiusGrid),
                              ),
                            ),
                            const SizedBox(width: AppConstants.spacingRow),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    card.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    'Dostupno ${MoneyFormatter.format(card.balance, currency: card.currencyCode)}',
                                    style: FieldNote.captionStyle(theme),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppConstants.spacingRow),
                            Icon(
                              LucideIcons.chevronDown,
                              size: AppConstants.pickerChevronSize,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                FieldNote(error: field.errorText),
              ],
            );
          },
        );
}
