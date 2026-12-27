import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/master_detail_layout.dart';
import '../../../shared/report_summary_response.dart';
import '../../../shared/user_avatar.dart';
import '../../anomalies/data/anomaly_response.dart';
import '../data/transaction_providers.dart';
import 'active_filters_card.dart';
import 'transaction_details_panel.dart';
import 'transaction_filter_card.dart';
import 'transaction_report_dialog.dart';

/// Transakcije (2g–2i): filteri u svojoj kartici, zbir za filter, tabela i PDF za prikazani skup. Klik na red otvara
/// detalje desno.
class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Referenca', flex: 17),
    TableColumn('Datum i vrijeme', flex: 15),
    TableColumn('Pošiljalac', flex: 13),
    TableColumn('Primalac', flex: 13),
    TableColumn('Tip', flex: 14),
    TableColumn('Iznos', flex: 13, alignEnd: true),
    TableColumn('Status', flex: 15),
  ];

  /// Uz otvoren panel tabela na prozoru 1280 ima ~520 px: datum pređe ispod reference, a primalac i tip su u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Referenca', flex: 16),
    TableColumn('Pošiljalac', flex: 12),
    TableColumn('Iznos', flex: 12, alignEnd: true),
    TableColumn('Status', flex: 13),
  ];

  /// "1 transakcija", "2 transakcije", "12 transakcija". Oblik zavisi od zadnje cifre, a 12–14 su uvijek "transakcija".
  @visibleForTesting
  static String countWord(int count) => switch (count % 10) {
    2 || 3 || 4 when count % 100 < 12 || count % 100 > 14 => 'transakcije',
    _ => 'transakcija',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final view = ref.watch(transactionViewProvider);
    final views = ref.read(transactionViewProvider.notifier);
    final list = ref.watch(transactionListProvider);
    final count = ref.watch(transactionCountProvider).value;
    final selected = ref.watch(selectedTransactionProvider);
    final page = list.value;
    final failed = list.hasError && !list.isLoading;
    // Vrijedi i dok novi pokušaj ili uži filter čeka odgovor, da raspored ne skoči
    final withoutRows = list.hasError || (page?.items.isEmpty ?? false);
    final empty = !list.isLoading && !failed && (page?.items.isEmpty ?? false);

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Transakcije', style: theme.textTheme.headlineMedium),
                    // Prazan red dok se broj ne pročita, da se zaglavlje ne pomjeri
                    Text(
                      count == null ? '' : '${CountFormatter.format(count)} ukupno',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              _ReportButton(available: !failed && !empty),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMD),
          if (withoutRows && !view.filter.isEmpty)
            ActiveFiltersCard(filter: view.filter)
          else
            const TransactionFilterCard(),
          const SizedBox(height: AppConstants.spacingMD),
          Expanded(
            child: MasterDetailLayout(
              master: DataTableCard<AdminTransactionResponse>(
                columns: selected == null ? columns : compactColumns,
                rows: page?.items ?? const [],
                rowHeight: AppConstants.recentTableRowHeight,
                filters: withoutRows ? null : const _SummaryRow(),
                isSelected: (row) => row.id == selected,
                onRowTap: (row) => ref.read(selectedTransactionProvider.notifier).select(row.id),
                cells: (row) =>
                    selected == null ? _cells(context, row) : _compactCells(context, row, selected: row.id == selected),
                placeholder: switch (list) {
                  AsyncError(:final error) when failed => ErrorState.adminScreen(
                    title: 'Stranica ${view.page} nije učitana',
                    message: ApiException.messageOf(error),
                    onRetry: () {
                      ref.invalidate(transactionListProvider);
                      ref.invalidate(transactionCountProvider);
                    },
                    secondaryLabel: view.page > 1 ? 'Nazad na stranicu 1' : null,
                    onSecondary: () => views.goToPage(1),
                  ),
                  _ when list.isLoading || page == null => const SkeletonList(
                    padding: EdgeInsets.all(AppConstants.spacingMD),
                  ),
                  _ when empty && view.filter.isEmpty => const EmptyState.screen(
                    icon: LucideIcons.arrowLeftRight,
                    title: 'Još nema transakcija',
                    message: 'Transakcije se pojavljuju ovdje čim korisnici pošalju prvi novac.',
                    bottomInset: AppConstants.screenStateBottomInset,
                    messageWidth: AppConstants.adminStateMessageWidth,
                  ),
                  _ when empty => EmptyState.screen(
                    icon: LucideIcons.searchX,
                    title: 'Nema transakcija za ove filtere',
                    message: 'Proširite period ili uklonite neki filter.',
                    actionLabel: 'Ukloni sve filtere',
                    actionStyle: EmptyStateAction.adminOutlined,
                    onAction: views.clear,
                    bottomInset: AppConstants.screenStateBottomInset,
                    messageWidth: AppConstants.adminWideStateMessageWidth,
                  ),
                  _ => null,
                },
                pagination: page == null
                    ? null
                    : TablePagination(
                        page: page.page,
                        pageSize: page.pageSize,
                        totalCount: page.totalCount,
                        onPage: views.goToPage,
                      ),
              ),
              detail: selected == null
                  ? null
                  : TransactionDetailsPanel(
                      key: ValueKey(selected),
                      id: selected,
                      onClose: () => ref.read(selectedTransactionProvider.notifier).select(null),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  static String _dateTime(AdminTransactionResponse row) =>
      '${DateFormatter.date(row.createdAt)} ${DateFormatter.time(row.createdAt)}';

  static Widget _line(String text, {TextStyle? style}) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

  /// Velik iznos se u uskoj koloni smanji, a ne prelomi ni odsiječe.
  static Widget _amount(ThemeData theme, AdminTransactionResponse row) => FittedBox(
    fit: BoxFit.scaleDown,
    child: MoneyText(row.amount, currency: row.currencyCode, style: theme.textTheme.titleSmall),
  );

  static Widget _status(AdminTransactionResponse row) => StatusChip(
    label: row.transactionStatusName,
    tone: TransactionAppearance.tone(row.transactionStatusCode),
    compact: true,
  );

  List<Widget> _cells(BuildContext context, AdminTransactionResponse row) {
    final theme = Theme.of(context);

    return [
      _Reference(row: row),
      _line(_dateTime(row)),
      TransactionPerson(transaction: row, sender: true, child: _line(row.sender)),
      TransactionPerson(transaction: row, sender: false, child: _line(row.receiver)),
      _line(
        row.transactionTypeName,
        style: theme.textTheme.bodyMedium?.copyWith(color: context.torvinColors.neutralChip),
      ),
      _amount(theme, row),
      Row(
        children: [
          _status(row),
          const Spacer(),
          Icon(LucideIcons.chevronRight, size: AppConstants.iconSize, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    ];
  }

  List<Widget> _compactCells(BuildContext context, AdminTransactionResponse row, {required bool selected}) {
    final theme = Theme.of(context);

    return [
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Reference(row: row),
          _line(
            _dateTime(row),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w400,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      TransactionPerson(transaction: row, sender: true, selected: selected, child: _line(row.sender)),
      _amount(theme, row),
      _status(row),
    ];
  }
}

/// Broj reference (13/500), a uz označenu transakciju i znak anomalije.
class _Reference extends StatelessWidget {
  const _Reference({required this.row});

  final AdminTransactionResponse row;

  @override
  Widget build(BuildContext context) {
    final colors = context.torvinColors;

    return Row(
      children: [
        Flexible(
          child: Text(
            row.referenceNumber,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w500, color: colors.neutralChip),
          ),
        ),
        if (row.anomalyScore case final score?) ...[
          const SizedBox(width: AppConstants.spacingXS),
          Tooltip(
            message: 'Označena kao anomalija, skor ${AnomalyResponse.percent(score)}',
            child: Icon(LucideIcons.triangleAlert, size: AppConstants.filterTrailingIconSize, color: colors.errorText),
          ),
        ],
      ],
    );
  }
}

/// Red iznad tabele (2g): "1.248 transakcija za filter · zbir 96.412,70 BAM" i poredak koji daje server.
class _SummaryRow extends ConsumerWidget {
  const _SummaryRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = ref.watch(transactionSummaryProvider);
    final secondary = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final strong = TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingRow, horizontal: AppConstants.spacingMD),
      child: Row(
        children: [
          Expanded(
            child: switch (summary) {
              // Dok se računa zbir novog filtera, stari se ne prikazuje, jer ne pripada redovima ispod
              _ when summary.isLoading => Text('', style: secondary),
              AsyncError(:final error) => Text(
                'Zbir nije učitan. ${ApiException.messageOf(error)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: secondary?.copyWith(color: scheme.error),
              ),
              AsyncData(:final value) => Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: CountFormatter.format(value.count), style: strong),
                    TextSpan(text: ' ${TransactionsScreen.countWord(value.count)} za filter · zbir '),
                    TextSpan(text: value.totalLabel, style: strong),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: secondary,
              ),
              _ => const SizedBox.shrink(),
            },
          ),
          const SizedBox(width: AppConstants.spacingMD),
          Text('Sortirano: Datum', style: secondary),
          const SizedBox(width: AppConstants.filterLabelGap),
          Icon(LucideIcons.arrowDown, size: AppConstants.paginationIconSize, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

/// "PDF izvještaj" (2g) za primijenjene filtere. Kad izvještaj nije moguć, dugme je onemogućeno s razlogom u tooltipu.
class _ReportButton extends ConsumerWidget {
  const _ReportButton({required this.available});

  /// Lista je učitana i nije prazna (2h i 2i crtaju neaktivno dugme).
  final bool available;

  static String? _unavailableReason(AsyncValue<ReportSummaryResponse> summary) {
    final value = summary.value;
    if (summary.isLoading) {
      return 'Zbir za izvještaj se učitava.';
    }
    if (summary.hasError || value == null) {
      return 'Zbir nije učitan, pa izvještaj nije dostupan. Za novi pokušaj pritisnite "Primijeni".';
    }
    return value.unavailableReason(empty: 'Nema transakcija za izvještaj.');
  }

  Future<void> _open(BuildContext context, WidgetRef ref, ReportSummaryResponse summary) async {
    final name = await showTransactionReportDialog(
      context,
      filter: ref.read(transactionViewProvider).filter,
      summary: summary,
    );
    if (name != null && context.mounted) {
      showTorvinSnackBar(context, 'Izvještaj $name je sačuvan.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(transactionSummaryProvider);
    final reason = available ? _unavailableReason(summary) : 'Nema učitanih transakcija za izvještaj.';
    final button = FilledButton.icon(
      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppConstants.adminActionPadding)),
      onPressed: reason == null ? () => _open(context, ref, summary.requireValue) : null,
      icon: const Icon(LucideIcons.fileDown, size: AppConstants.iconSize),
      label: const Text('PDF izvještaj'),
    );
    return reason == null ? button : Tooltip(message: reason, child: button);
  }
}
