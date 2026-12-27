import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'photo_avatar.dart';

/// Red liste zapisa s drugom osobom (zahtjev za novac, trajni nalog), u mjerama reda historije (1o): avatar,
/// ime, podnaslov sa statusom i iznos bez predznaka, jer zapis ne pomjera novac sam. Dodir otvara detalje.
class PersonListTile extends StatelessWidget {
  const PersonListTile({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.photoKey,
    required this.subtitle,
    required this.statusLabel,
    required this.statusTone,
    required this.amount,
    required this.currency,
    required this.onTap,
  });

  final String firstName;
  final String lastName;

  /// `null` kad osoba nema sliku.
  final String? photoKey;
  final String subtitle;
  final String statusLabel;
  final StatusTone statusTone;
  final double amount;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Naslov i iznos su 15 s visinom reda 20, kao red liste u dizajnu
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
        child: Row(
          children: [
            PhotoAvatar(photoKey: photoKey, firstName: firstName, lastName: lastName),
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$firstName $lastName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500, height: rowHeight),
                  ),
                  // Na uskom ekranu status prelazi u novi red umjesto da izađe preko ivice
                  Wrap(
                    spacing: AppConstants.spacingSM,
                    runSpacing: AppConstants.statusRowGap,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      StatusLabel(label: statusLabel, tone: statusTone),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppConstants.spacingRow),
            MoneyText(
              amount,
              currency: currency,
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, height: rowHeight),
            ),
          ],
        ),
      ),
    );
  }
}
