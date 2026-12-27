import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_list_page.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/filter_bar.dart';
import '../data/admin_money_request_response.dart';
import '../data/money_request_providers.dart';
import 'money_request_details_panel.dart';

/// Nadzor zahtjeva za novac: svi zahtjevi s pretragom, statusom i periodom, a desno detalji. Zahtjev se može samo otkazati.
class MoneyRequestsScreen extends ConsumerStatefulWidget {
  const MoneyRequestsScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Podnosilac', flex: 5),
    TableColumn('Platilac', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Podnesen', flex: 3),
    TableColumn('Status', flex: 4),
  ];

  /// Uz otvoren panel za pet kolona nema mjesta, a platilac i datum su i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Podnosilac', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Status', flex: 4),
  ];

  @override
  ConsumerState<MoneyRequestsScreen> createState() => _MoneyRequestsScreenState();
}

class _MoneyRequestsScreenState extends ConsumerState<MoneyRequestsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(moneyRequestCountProvider).value;
    final filter = ref.watch(moneyRequestFilterProvider);
    final filters = ref.read(moneyRequestFilterProvider.notifier);
    final selected = ref.watch(selectedMoneyRequestProvider);
    final select = ref.read(selectedMoneyRequestProvider.notifier).select;

    // Otkazan zapis ispadne iz filtera, pa zadnja stranica može ostati prazna
    ref.listen(moneyRequestListProvider, (_, next) {
      if (lastPageWhenEmpty(next) case final page?) {
        filters.goToPage(page);
      }
    });

    return AdminListPage<AdminMoneyRequestResponse>(
      title: 'Zahtjevi za novac',
      subtitle: count == null ? null : '${CountFormatter.format(count)} ukupno',
      list: ref.watch(moneyRequestListProvider),
      columns: selected == null ? MoneyRequestsScreen.columns : MoneyRequestsScreen.compactColumns,
      cells: (row) => [
        CellText.person(
          row.requester,
          photoKey: row.requesterPhotoKey,
          strong: true,
          selected: row.id == selected,
        ),
        if (selected == null) CellText.person(row.payer, photoKey: row.payerPhotoKey),
        CellMoney(row.amount, currency: row.currencyCode),
        if (selected == null) CellText(DateFormatter.date(row.createdAt)),
        StatusChip(label: row.status.label, tone: row.status.tone, compact: true),
      ],
      filters: FilterBar(
        children: [
          Expanded(
            child: FilterSearchField(controller: _search, hint: 'Ime ili napomena', onSearch: filters.setSearch),
          ),
          FilterDropdown<MoneyRequestStatus?>(
            width: AppConstants.filterStatusWidth,
            value: filter.status,
            items: [
              const DropdownMenuItem(child: Text('Svi statusi')),
              for (final status in MoneyRequestStatus.values)
                DropdownMenuItem(value: status, child: Text(status.label)),
            ],
            onChanged: filters.setStatus,
          ),
          FilterPeriodField(width: AppConstants.filterPeriodWidth, period: filter.period, onChanged: filters.setPeriod),
        ],
      ),
      filtered: !filter.isDefault,
      empty: const (
        icon: LucideIcons.handCoins,
        title: 'Još nema zahtjeva za novac',
        message: 'Zahtjevi se pojavljuju ovdje čim ih korisnici pošalju u mobilnoj aplikaciji.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema zahtjeva za ove filtere',
        message: 'Promijenite pretragu, status ili period, ili uklonite filtere.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: () {
        ref.invalidate(moneyRequestListProvider);
        ref.invalidate(moneyRequestCountProvider);
      },
      onPage: filters.goToPage,
      isSelected: (row) => row.id == selected,
      onSelect: (row) => select(row.id),
      detail: selected == null
          ? null
          : MoneyRequestDetailsPanel(key: ValueKey(selected), id: selected, onClose: () => select(null)),
    );
  }
}
