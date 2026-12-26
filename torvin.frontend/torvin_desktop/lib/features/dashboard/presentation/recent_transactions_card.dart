import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/user_avatar.dart';

/// "Posljednje transakcije" (v3 §5): kartica s naslovom i tabelom od 6 kolona, red 44 s razdjelnikom, a prva i zadnja
/// ćelija 24 od ivice. "Sve transakcije ›" vodi na ekran Transakcije, gdje se otvaraju detalji.
class RecentTransactionsCard extends StatelessWidget {
  const RecentTransactionsCard({super.key, required this.transactions, required this.onShowAll});

  final List<AdminTransactionResponse> transactions;
  final VoidCallback onShowAll;

  /// Udio širine kolona: datum, pošiljalac, primalac, tip, iznos, status.
  static const List<int> _flex = [3, 3, 3, 2, 2, 3];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final scheme = theme.colorScheme;
    final header = theme.textTheme.labelMedium?.copyWith(color: colors.subdued);

    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.recentTableEdgePadding,
              vertical: AppConstants.spacingMD,
            ),
            child: Row(
              children: [
                Expanded(child: Text('Posljednje transakcije', style: theme.textTheme.titleSmall)),
                InkWell(
                  onTap: onShowAll,
                  borderRadius: BorderRadius.circular(AppConstants.radiusGrid),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Sve transakcije', style: theme.textTheme.bodySmall?.copyWith(color: colors.sidebarText)),
                      const SizedBox(width: AppConstants.spacingXS),
                      Icon(LucideIcons.arrowRight, size: AppConstants.filterTrailingIconSize, color: colors.sidebarText),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: AppConstants.tableHeaderHeight,
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outline))),
            child: _Row(
              children: [
                Text('Datum i vrijeme', style: header),
                Text('Pošiljalac', style: header),
                Text('Primalac', style: header),
                Text('Tip', style: header),
                Text('Iznos', style: header, textAlign: TextAlign.end),
                Text('Status', style: header),
              ],
            ),
          ),
          for (final (index, transaction) in transactions.indexed)
            Container(
              height: AppConstants.recentTableRowHeight,
              decoration: BoxDecoration(
                border: index == transactions.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: colors.tableHeader)),
              ),
              child: DefaultTextStyle.merge(
                style: theme.textTheme.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: _Row(
                  children: [
                    // "05.05.2026 14:22" kao u 2a, bez tačke između datuma i vremena
                    Text(
                      '${DateFormatter.date(transaction.createdAt)} ${DateFormatter.time(transaction.createdAt)}',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    TransactionPerson(transaction: transaction, sender: true, child: Text(transaction.sender)),
                    TransactionPerson(transaction: transaction, sender: false, child: Text(transaction.receiver)),
                    Text(transaction.transactionTypeName, style: TextStyle(color: scheme.onSurfaceVariant)),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MoneyText(
                          transaction.amount,
                          currency: transaction.currencyCode,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatusLabel(
                        label: transaction.transactionStatusName,
                        tone: TransactionAppearance.tone(transaction.transactionStatusCode),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Red tabele (2a): prva ćelija ima padding 24 s obje strane, srednje 16, a zadnja 16 lijevo i 24 do ivice kartice.
class _Row extends StatelessWidget {
  const _Row({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final last = children.length - 1;

    return Row(
      children: [
        for (final (index, child) in children.indexed)
          Expanded(
            flex: RecentTransactionsCard._flex[index],
            child: Padding(
              padding: EdgeInsets.only(
                left: index == 0 ? AppConstants.recentTableEdgePadding : AppConstants.tableCellPadding,
                right: index == 0 || index == last ? AppConstants.recentTableEdgePadding : AppConstants.tableCellPadding,
              ),
              child: child,
            ),
          ),
      ],
    );
  }
}
