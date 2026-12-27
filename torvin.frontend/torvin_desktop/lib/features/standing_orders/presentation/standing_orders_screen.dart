import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_list_page.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/filter_bar.dart';
import '../data/admin_standing_orders_repository.dart';
import '../data/standing_order_providers.dart';
import 'standing_order_details_panel.dart';

/// Nadzor trajnih naloga: svi nalozi s pretragom, statusom i učestalošću, a desno detalji s pokušajima izvršenja.
/// Nalog se može samo otkazati.
class StandingOrdersScreen extends ConsumerStatefulWidget {
  const StandingOrdersScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Vlasnik', flex: 5),
    TableColumn('Primalac', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Učestalost', flex: 3),
    TableColumn('Sljedeće izvršenje', flex: 4),
    TableColumn('Status', flex: 3),
  ];

  /// Uz otvoren panel za šest kolona nema mjesta, a ostalo je i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Vlasnik', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Status', flex: 4),
  ];

  @override
  ConsumerState<StandingOrdersScreen> createState() => _StandingOrdersScreenState();
}

class _StandingOrdersScreenState extends ConsumerState<StandingOrdersScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(standingOrderCountProvider).value;
    final filter = ref.watch(standingOrderFilterProvider);
    final filters = ref.read(standingOrderFilterProvider.notifier);
    final selected = ref.watch(selectedStandingOrderProvider);
    final select = ref.read(selectedStandingOrderProvider.notifier).select;

    // Otkazan zapis ispadne iz filtera, pa zadnja stranica može ostati prazna
    ref.listen(standingOrderListProvider, (_, next) {
      if (lastPageWhenEmpty(next) case final page?) {
        filters.goToPage(page);
      }
    });

    return AdminListPage<AdminStandingOrderResponse>(
      title: 'Trajni nalozi',
      subtitle: count == null ? null : '${CountFormatter.format(count)} ukupno',
      list: ref.watch(standingOrderListProvider),
      columns: selected == null ? StandingOrdersScreen.columns : StandingOrdersScreen.compactColumns,
      cells: (row) {
        final order = row.order;
        return [
          CellText.person(row.owner, photoKey: row.ownerPhotoKey, strong: true, selected: order.id == selected),
          if (selected == null) CellText.person(order.recipientName, photoKey: order.recipientPhotoKey),
          CellMoney(order.amount, currency: order.currencyCode),
          if (selected == null) ...[
            CellText(order.frequency.label),
            CellText(switch (order.nextExecutionAt) {
              final next? => DateFormatter.date(next),
              null => '—',
            }),
          ],
          StatusChip(label: order.status.label, tone: order.status.tone, compact: true),
        ];
      },
      filters: FilterBar(
        children: [
          Expanded(
            child: FilterSearchField(controller: _search, hint: 'Ime ili napomena', onSearch: filters.setSearch),
          ),
          FilterDropdown<StandingOrderStatus?>(
            width: AppConstants.filterStatusWidth,
            value: filter.status,
            items: [
              const DropdownMenuItem(child: Text('Svi statusi')),
              for (final status in StandingOrderStatus.values)
                DropdownMenuItem(value: status, child: Text(status.label)),
            ],
            onChanged: filters.setStatus,
          ),
          FilterDropdown<StandingOrderFrequency?>(
            width: AppConstants.filterStatusWidth,
            value: filter.frequency,
            items: [
              const DropdownMenuItem(child: Text('Sve učestalosti')),
              for (final frequency in StandingOrderFrequency.values)
                DropdownMenuItem(value: frequency, child: Text(frequency.label)),
            ],
            onChanged: filters.setFrequency,
          ),
        ],
      ),
      filtered: !filter.isDefault,
      empty: const (
        icon: LucideIcons.repeat,
        title: 'Još nema trajnih naloga',
        message: 'Nalozi se pojavljuju ovdje čim ih korisnici zadaju u mobilnoj aplikaciji.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema naloga za ove filtere',
        message: 'Promijenite pretragu, status ili učestalost, ili uklonite filtere.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: () {
        ref.invalidate(standingOrderListProvider);
        ref.invalidate(standingOrderCountProvider);
      },
      onPage: filters.goToPage,
      isSelected: (row) => row.order.id == selected,
      onSelect: (row) => select(row.order.id),
      detail: selected == null
          ? null
          : StandingOrderDetailsPanel(key: ValueKey(selected), id: selected, onClose: () => select(null)),
    );
  }
}
