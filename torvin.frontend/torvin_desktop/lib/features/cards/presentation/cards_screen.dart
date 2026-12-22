import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/data_table_card.dart';
import '../../../shared/filter_bar.dart';
import '../../../shared/master_detail_layout.dart';
import '../data/admin_cards_repository.dart';
import '../data/card_providers.dart';
import 'card_details_panel.dart';

/// Kartice svih korisnika, po uzoru na Korisnike (2d): tabela s pretragom, statusom i tipom lijevo, a detalji s
/// promjenom statusa desno.
class CardsScreen extends ConsumerStatefulWidget {
  const CardsScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Kartica', flex: 5),
    TableColumn('Tip', flex: 3),
    TableColumn('Balans', flex: 4, alignEnd: true),
    TableColumn('Status', flex: 4),
  ];

  /// Uz otvoren panel na najužem prozoru (1280) za četiri kolone nema mjesta, a tip je i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Kartica', flex: 5),
    TableColumn('Balans', flex: 4, alignEnd: true),
    TableColumn('Status', flex: 4),
  ];

  @override
  ConsumerState<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends ConsumerState<CardsScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Pretraga ostaje u filteru i kad se ekran ponovo otvori, pa je polje prikaže
    _search.text = ref.read(cardFilterProvider).fts;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _search.clear();
    ref.read(cardFilterProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = ref.watch(cardCountProvider).value;
    final statusesValue = ref.watch(cardStatusesProvider);
    final typesValue = ref.watch(cardTypesProvider);
    final statuses = statusesValue.value ?? const [];
    final types = typesValue.value ?? const [];
    final referenceError = statusesValue.error ?? typesValue.error;
    final filter = ref.watch(cardFilterProvider);
    final filters = ref.read(cardFilterProvider.notifier);
    final list = ref.watch(cardListProvider);
    final selected = ref.watch(selectedCardProvider);
    final page = list.value;
    final statusKnown = filter.status.statusId == null || statuses.any((status) => status.id == filter.status.statusId);
    final typeKnown = filter.typeId == null || types.any((type) => type.id == filter.typeId);

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Kartice', style: theme.textTheme.headlineMedium),
          // Prazan red dok se broj ne pročita, da se zaglavlje ne pomjeri
          Text(
            count == null ? '' : '${CountFormatter.format(count)} ukupno',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppConstants.adminSectionGap),
          Expanded(
            child: MasterDetailLayout(
              master: DataTableCard<CardResponse>(
                columns: selected == null ? CardsScreen.columns : CardsScreen.compactColumns,
                rows: page?.items ?? const [],
                filters: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilterBar(
                      children: [
                        Expanded(
                          child: FilterSearchField(
                            controller: _search,
                            hint: 'Vlasnik ili broj',
                            onSearch: filters.setSearch,
                          ),
                        ),
                        FilterDropdown<CardStatusChoice>(
                          width: AppConstants.filterStatusWidth,
                          value: filter.status,
                          items: [
                            const DropdownMenuItem(value: CardFilter.allStatuses, child: Text('Svi statusi')),
                            // Izgubljene i ukradene zajedno, isti broj kao "Prijavljene kartice" na dashboardu
                            const DropdownMenuItem(value: CardFilter.reported, child: Text('Prijavljene')),
                            // Filter ostaje izabran i dok se šifarnik čita ponovo, pa polje ne smije reći "Svi statusi"
                            if (!statusKnown)
                              DropdownMenuItem(value: filter.status, child: const _Option('Izabrani status')),
                            for (final status in statuses)
                              DropdownMenuItem(
                                value: (statusId: status.id, reported: false),
                                child: _Option(status.name),
                              ),
                          ],
                          onChanged: filters.setStatus,
                        ),
                        FilterDropdown<int?>(
                          width: AppConstants.filterCardTypeWidth,
                          value: filter.typeId,
                          items: [
                            const DropdownMenuItem(child: Text('Svi tipovi')),
                            if (!typeKnown)
                              DropdownMenuItem(value: filter.typeId, child: const _Option('Izabrani tip')),
                            for (final type in types) DropdownMenuItem(value: type.id, child: _Option(type.name)),
                          ],
                          onChanged: filters.setType,
                        ),
                      ],
                    ),
                    if (referenceError != null)
                      _ReferenceError(
                        error: referenceError,
                        onRetry: () {
                          ref.invalidate(cardStatusesProvider);
                          ref.invalidate(cardTypesProvider);
                        },
                      ),
                  ],
                ),
                isSelected: (row) => row.id == selected,
                onRowTap: (row) => ref.read(selectedCardProvider.notifier).select(row.id),
                cells: (row) => [
                  _CardCell(card: row, selected: row.id == selected),
                  if (selected == null)
                    Text(
                      row.cardTypeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: context.torvinColors.neutralChip),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    // Velik iznos se u uskoj koloni smanji, a ne skrati
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: MoneyText(row.balance, currency: row.currencyCode, style: theme.textTheme.titleSmall),
                    ),
                  ),
                  StatusChip(label: row.cardStatusName, tone: CardAppearance.tone(row.cardStatusCode), compact: true),
                ],
                placeholder: switch (list) {
                  AsyncError(:final error) when !list.isLoading => ErrorState.adminScreen(
                    title: 'Lista nije učitana',
                    message: ApiException.messageOf(error),
                    onRetry: () {
                      ref.invalidate(cardListProvider);
                      ref.invalidate(cardCountProvider);
                    },
                  ),
                  _ when list.isLoading || page == null => const SkeletonList(
                    padding: EdgeInsets.all(AppConstants.spacingMD),
                  ),
                  _ when page.items.isEmpty && filter.isDefault => const EmptyState.screen(
                    icon: LucideIcons.creditCard,
                    title: 'Još nema kartica',
                    message: 'Kartice se pojavljuju ovdje čim ih korisnici dodaju u mobilnoj aplikaciji.',
                    bottomInset: AppConstants.screenStateBottomInset,
                    messageWidth: AppConstants.adminStateMessageWidth,
                  ),
                  _ when page.items.isEmpty => EmptyState.screen(
                    icon: LucideIcons.searchX,
                    title: 'Nema kartica za ove filtere',
                    message: 'Provjerite ime vlasnika ili zadnje 4 cifre, ili uklonite filtere.',
                    actionLabel: 'Ukloni filtere',
                    actionStyle: EmptyStateAction.adminOutlined,
                    onAction: _clearFilters,
                    bottomInset: AppConstants.screenStateBottomInset,
                    messageWidth: AppConstants.adminStateMessageWidth,
                  ),
                  _ => null,
                },
                pagination: page == null
                    ? null
                    : TablePagination(
                        page: page.page,
                        pageSize: page.pageSize,
                        totalCount: page.totalCount,
                        onPage: filters.goToPage,
                      ),
              ),
              detail: selected == null
                  ? null
                  : CardDetailsPanel(
                      key: ValueKey(selected),
                      id: selected,
                      onClose: () => ref.read(selectedCardProvider.notifier).select(null),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Statusi ili tipovi filtera koji nisu učitani: poruka servera i ponovni pokušaj.
class _ReferenceError extends StatelessWidget {
  const _ReferenceError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppConstants.spacingMD, 0, AppConstants.spacingMD, AppConstants.spacingRow),
      child: Row(
        children: [
          Expanded(
            // FieldNote ima razmak samo iznad, pa isti razmak ispod drži poruku u visini natpisa dugmeta.
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppConstants.spacingSM),
              child: FieldNote(error: 'Statusi ili tipovi nisu učitani. ${ApiException.messageOf(error)}'),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
        ],
      ),
    );
  }
}

/// Naziv iz šifarnika u padajućoj listi; admin ga može produžiti, pa se skrati umjesto da prelije polje.
class _Option extends StatelessWidget {
  const _Option(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Text(name, maxLines: 1, overflow: TextOverflow.ellipsis);
}

/// Vlasnik (14/20 500, a odabran red 600) i kartica ispod (12/16 sekundarno), kao ćelija korisnika u 2d.
class _CardCell extends StatelessWidget {
  const _CardCell({required this.card, required this.selected});

  final CardResponse card;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          card.holderName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
        ),
        Text(
          card.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w400,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
