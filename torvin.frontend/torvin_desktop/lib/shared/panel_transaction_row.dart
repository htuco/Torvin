import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_transaction_response.dart';
import 'user_avatar.dart';

/// Transakcija u panelu korisnika ili kartice (2d): druga strana i datum lijevo, a iznos desno (primljeno zeleno s
/// plusom, poslano crveno s minusom). Neuspjela transakcija nije pomjerila novac, pa je iznos bez predznaka i boje, uz
/// status ispred iznosa.
class PanelTransactionRow extends StatelessWidget {
  const PanelTransactionRow({super.key, required this.transaction, required this.sent});

  final AdminTransactionResponse transaction;

  /// Korisnik ili kartica iz panela je pošiljalac, pa je iznos trošak.
  final bool sent;

  /// Admin može produžiti naziv statusa, pa se smanji umjesto da istisne ime i iznos.
  static const double _statusMaxWidth = 120;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final text = theme.textTheme.bodySmall;
    final failed = transaction.transactionStatusCode == TransactionStatusCodes.failed;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSM),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.colorScheme.surfaceContainerHigh)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TransactionPerson(
              transaction: transaction,
              sender: !sent,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: sent ? transaction.receiver : transaction.sender,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    TextSpan(
                      text: ' · ${DateFormatter.date(transaction.createdAt)}',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text,
              ),
            ),
          ),
          const SizedBox(width: AppConstants.spacingSM),
          if (failed) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _statusMaxWidth),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: StatusLabel(
                  label: transaction.transactionStatusName,
                  tone: TransactionAppearance.tone(transaction.transactionStatusCode),
                  gap: AppConstants.cardStatusDotGap,
                ),
              ),
            ),
            const SizedBox(width: AppConstants.spacingSM),
          ],
          Text(
            MoneyFormatter.format(
              sent && !failed ? -transaction.amount : transaction.amount,
              currency: transaction.currencyCode,
              signed: !failed,
            ),
            style: text?.copyWith(
              fontWeight: FontWeight.w600,
              color: switch (failed) {
                true => theme.colorScheme.onSurfaceVariant,
                false => sent ? colors.errorText : colors.successText,
              },
            ),
          ),
        ],
      ),
    );
  }
}
