import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/initials_avatar.dart';
import '../data/money_request_response.dart';
import 'money_request_status.dart';

/// Red liste zahtjeva, u mjerama reda historije (1o): avatar druge strane, ime, poruka ili datum sa statusom i iznos
/// bez predznaka, jer zahtjev ne pomjera novac dok nije plaćen. Dodir otvara detalje.
class MoneyRequestTile extends StatelessWidget {
  const MoneyRequestTile({super.key, required this.request, required this.onTap});

  final MoneyRequestResponse request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Naslov i iznos su 15 s visinom reda 20, kao red liste u dizajnu
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;
    final note = request.note;
    final subtitle = [DateFormatter.recent(request.createdAt), ?note].join(' · ');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
        child: Row(
          children: [
            InitialsAvatar(firstName: request.counterpartyFirstName, lastName: request.counterpartyLastName),
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.counterpartyName,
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
                      StatusLabel(label: request.status.label, tone: request.status.tone),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppConstants.spacingRow),
            MoneyText(
              request.amount,
              currency: request.currencyCode,
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, height: rowHeight),
            ),
          ],
        ),
      ),
    );
  }
}
