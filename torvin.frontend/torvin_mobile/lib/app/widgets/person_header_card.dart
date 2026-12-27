import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'photo_avatar.dart';

/// Zaglavna kartica detalja zapisa s drugom osobom (zahtjev za novac, trajni nalog), kao u detaljima transakcije
/// (1p): avatar, ime, iznos i status. Iznos je bez predznaka, jer zapis ne pomjera novac sam.
class PersonHeaderCard extends StatelessWidget {
  const PersonHeaderCard({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.photoKey,
    required this.amount,
    required this.currency,
    required this.statusLabel,
    required this.statusTone,
  });

  final String firstName;
  final String lastName;

  /// `null` kad osoba nema sliku.
  final String? photoKey;
  final double amount;
  final String currency;
  final String statusLabel;
  final StatusTone statusTone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const gap = SizedBox(height: AppConstants.spacingSM);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingLG, horizontal: AppConstants.spacingMD),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      child: Column(
        children: [
          PhotoAvatar(
            photoKey: photoKey,
            firstName: firstName,
            lastName: lastName,
            size: AppConstants.transactionAvatarSize,
            initialsSize: AppConstants.transactionInitialsSize,
          ),
          gap,
          Text(
            '$firstName $lastName',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
          gap,
          MoneyText(
            amount,
            currency: currency,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: AppConstants.transactionAmountSize,
              height: AppConstants.transactionAmountLineHeight / AppConstants.transactionAmountSize,
            ),
          ),
          gap,
          StatusChip(label: statusLabel, tone: statusTone),
        ],
      ),
    );
  }
}
