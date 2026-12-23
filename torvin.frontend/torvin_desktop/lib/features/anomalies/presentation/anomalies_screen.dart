import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/admin_list_page.dart';
import '../../../shared/anomaly_signals.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/filter_bar.dart';
import '../../transactions/data/transaction_providers.dart';
import '../../users/data/user_providers.dart';
import '../data/anomaly_providers.dart';
import '../data/anomaly_response.dart';

/// Transakcije koje je detekcija ocijenila, od najvećeg skora: podrazumijevano samo označene. Desno su doprinosi
/// signala i veze na transakciju i pošiljaoca.
class AnomaliesScreen extends ConsumerStatefulWidget {
  const AnomaliesScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Referenca', flex: 5),
    TableColumn('Pošiljalac', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Vrijeme', flex: 4),
    TableColumn('Skor', flex: 3),
  ];

  /// Uz otvoren panel za pet kolona nema mjesta, a pošiljalac i vrijeme su i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Referenca', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Skor', flex: 3),
  ];

  @override
  ConsumerState<AnomaliesScreen> createState() => _AnomaliesScreenState();
}

class _AnomaliesScreenState extends ConsumerState<AnomaliesScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(flaggedAnomalyCountProvider).value;
    final filter = ref.watch(anomalyFilterProvider);
    final filters = ref.read(anomalyFilterProvider.notifier);
    final selected = ref.watch(selectedAnomalyProvider);
    final select = ref.read(selectedAnomalyProvider.notifier).select;

    return AdminListPage<AnomalyResponse>(
      title: 'Anomalije',
      subtitle: count == null ? null : '${CountFormatter.format(count)} označeno',
      list: ref.watch(anomalyListProvider),
      columns: selected == null ? AnomaliesScreen.columns : AnomaliesScreen.compactColumns,
      cells: (row) => [
        CellText(row.referenceNumber, strong: true, selected: row.transactionId == selected?.transactionId),
        if (selected == null) CellText(row.sender),
        CellMoney(row.amount, currency: row.currencyCode),
        if (selected == null) CellText(DateFormatter.dateTimeComma(row.transactionCreatedAt)),
        _Score(anomaly: row),
      ],
      filters: FilterBar(
        children: [
          Expanded(
            child: FilterSearchField(
              controller: _search,
              hint: 'Pošiljalac ili referenca',
              onSearch: filters.setSearch,
            ),
          ),
          FilterDropdown<bool>(
            width: AppConstants.filterStatusWidth,
            value: filter.onlyFlagged,
            items: const [
              DropdownMenuItem(value: true, child: Text('Označene')),
              DropdownMenuItem(value: false, child: Text('Sve provjerene')),
            ],
            onChanged: filters.setOnlyFlagged,
          ),
          FilterPeriodField(width: AppConstants.filterPeriodWidth, period: filter.period, onChanged: filters.setPeriod),
        ],
      ),
      filtered: !filter.isDefault,
      empty: const (
        icon: LucideIcons.circleCheck,
        title: 'Nema označenih transakcija',
        message: 'Transakcije koje odstupaju od navika pošiljaoca pojavljuju se ovdje.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema transakcija za ove filtere',
        message: 'Promijenite pretragu ili period, ili uklonite filtere.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: () {
        ref.invalidate(anomalyListProvider);
        ref.invalidate(flaggedAnomalyCountProvider);
      },
      onPage: filters.goToPage,
      isSelected: (row) => row.transactionId == selected?.transactionId,
      onSelect: select,
      detail: selected == null ? null : _AnomalyPanel(anomaly: selected, onClose: () => select(null)),
    );
  }
}

/// Skor, a uz označenu transakciju i isti znak kao u tabeli Transakcija.
class _Score extends StatelessWidget {
  const _Score({required this.anomaly});

  final AnomalyResponse anomaly;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(AnomalyResponse.percent(anomaly.score), style: Theme.of(context).textTheme.titleSmall),
      if (anomaly.isAnomaly) ...[
        const SizedBox(width: AppConstants.spacingXS),
        Tooltip(
          message: 'Označena kao anomalija',
          child: Icon(
            LucideIcons.triangleAlert,
            size: AppConstants.filterTrailingIconSize,
            color: context.torvinColors.errorText,
          ),
        ),
      ],
    ],
  );
}

class _AnomalyPanel extends ConsumerWidget {
  const _AnomalyPanel({required this.anomaly, required this.onClose});

  final AnomalyResponse anomaly;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PanelCard(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeader(
              icon: LucideIcons.triangleAlert,
              title: MoneyFormatter.format(anomaly.amount, currency: anomaly.currencyCode),
              status: StatusChip(
                label: anomaly.isAnomaly ? 'Označena' : 'Ispod praga',
                tone: anomaly.isAnomaly ? StatusTone.error : StatusTone.neutral,
                compact: true,
              ),
              onClose: onClose,
            ),
            PanelSection(
              title: 'Transakcija',
              items: [
                InfoItem('Pošiljalac', anomaly.sender),
                InfoItem('Primalac', anomaly.receiver),
                InfoItem('Referenca', anomaly.referenceNumber),
                InfoItem('Vrijeme', DateFormatter.dateTimeComma(anomaly.transactionCreatedAt)),
              ],
            ),
            AnomalySignals(anomaly: anomaly),
            PanelLinks(
              children: [
                OutlinedButton.icon(
                  style: PanelLinks.pairStyle,
                  onPressed: () {
                    ref.read(selectedTransactionProvider.notifier).select(anomaly.transactionId);
                    context.go(AppRoutes.transactions);
                  },
                  icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.detailsActionIconSize),
                  label: const Text('Otvori transakciju'),
                ),
                OutlinedButton.icon(
                  style: PanelLinks.pairStyle,
                  onPressed: () {
                    ref.read(selectedUserProvider.notifier).select(anomaly.senderUserId);
                    context.go(AppRoutes.users);
                  },
                  icon: const Icon(LucideIcons.user, size: AppConstants.detailsActionIconSize),
                  label: const Text('Otvori korisnika'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
