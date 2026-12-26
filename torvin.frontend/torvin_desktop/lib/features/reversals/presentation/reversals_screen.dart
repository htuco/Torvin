import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/data_table_card.dart';
import '../../../shared/filter_bar.dart';
import '../../../shared/master_detail_layout.dart';
import '../../../shared/user_avatar.dart';
import '../data/reversal_providers.dart';
import 'reversal_details_panel.dart';

/// Zahtjevi za poništenje svih korisnika: tabela s filterima lijevo i detalji odabranog zahtjeva desno, gdje se
/// odobrava ili odbija. Ekran nema svoj crtež u dizajnu, pa je složen iz 2d (master-details), 2e (prazno stanje),
/// 2f (dijalog s greškom) i 2i (greška liste).
class ReversalsScreen extends ConsumerStatefulWidget {
  const ReversalsScreen({super.key});

  /// Omjer 4/3/3/4: s otvorenim panelom na najužem prozoru (1280) tabela ima ~520 px, a chip "Na čekanju" treba
  /// najmanje ~110.
  static const List<TableColumn> columns = [
    TableColumn('Podnosilac', flex: 4),
    TableColumn('Iznos', flex: 3, alignEnd: true),
    TableColumn('Podnesen', flex: 3),
    TableColumn('Status', flex: 4),
  ];

  @override
  ConsumerState<ReversalsScreen> createState() => _ReversalsScreenState();
}

class _ReversalsScreenState extends ConsumerState<ReversalsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _search.clear();
    ref.read(reversalFilterProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pendingCount = ref.watch(pendingReversalsPollerProvider);
    // Novi zahtjev (broj na čekanju poraste) ponovo učita tabelu, da broj u zaglavlju i redovi ne odstupaju. Odluka
    // broj smanjuje, a odlučen red ostaje vidljiv do sljedećeg učitavanja.
    ref.listen(pendingReversalsPollerProvider, (previous, next) {
      if (previous != null && next != null && next > previous) {
        ref.invalidate(reversalListProvider);
      }
    });
    final filter = ref.watch(reversalFilterProvider);
    final filters = ref.read(reversalFilterProvider.notifier);
    final list = ref.watch(reversalListProvider);
    final selected = ref.watch(selectedReversalProvider);
    final page = list.value;

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Poništenja', style: theme.textTheme.headlineMedium),
          // Prazan red dok se broj prvi put ne pročita, da se zaglavlje ne pomjeri
          Text(
            pendingCount == null ? '' : '${CountFormatter.format(pendingCount)} na čekanju',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppConstants.adminSectionGap),
          Expanded(
            child: MasterDetailLayout(
              master: DataTableCard<ReversalRequestResponse>(
                columns: ReversalsScreen.columns,
                rows: page?.items ?? const [],
                filters: FilterBar(
                  children: [
                    Expanded(
                      child: FilterSearchField(
                        controller: _search,
                        hint: 'Podnosilac, referenca ili razlog',
                        onSearch: filters.setSearch,
                      ),
                    ),
                    FilterDropdown<ReversalRequestStatus?>(
                      width: AppConstants.filterStatusWidth,
                      value: filter.status,
                      items: [
                        const DropdownMenuItem(child: Text('Svi statusi')),
                        for (final status in ReversalRequestStatus.values)
                          DropdownMenuItem(value: status, child: Text(status.label)),
                      ],
                      onChanged: filters.setStatus,
                    ),
                    FilterPeriodField(
                      width: AppConstants.filterPeriodWidth,
                      period: filter.period,
                      onChanged: filters.setPeriod,
                    ),
                  ],
                ),
                isSelected: (row) => row.id == selected,
                onRowTap: (row) => ref.read(selectedReversalProvider.notifier).select(row.id),
                cells: (row) => [
                  _RequesterCell(row: row, selected: row.id == selected),
                  // Veliki iznos se u uskoj koloni smanji, a ne prelama ni skraćuje
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: MoneyText(
                      row.amount,
                      currency: row.currencyCode,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  // Sat podnošenja je u detaljima
                  Text(DateFormatter.date(row.createdAt), maxLines: 1, overflow: TextOverflow.ellipsis),
                  StatusChip(label: row.status.label, tone: row.status.tone, compact: true),
                ],
                placeholder: switch (list) {
                  AsyncError(:final error) when !list.isLoading => ErrorState.screen(
                    title: 'Lista nije učitana',
                    message: ApiException.messageOf(error),
                    onRetry: () => ref.invalidate(reversalListProvider),
                  ),
                  _ when list.isLoading || page == null => const SkeletonList(
                    padding: EdgeInsets.all(AppConstants.spacingMD),
                  ),
                  _ when page.items.isEmpty && filter.isDefault => const EmptyState.screen(
                    icon: LucideIcons.circleCheck,
                    title: 'Nema zahtjeva na čekanju',
                    message: 'Novi zahtjevi korisnika pojavljuju se ovdje.',
                    bottomInset: AppConstants.screenStateBottomInset,
                    messageWidth: AppConstants.adminStateMessageWidth,
                  ),
                  _ when page.items.isEmpty => EmptyState.screen(
                    icon: LucideIcons.searchX,
                    title: 'Nema zahtjeva za ove filtere',
                    message: 'Promijenite pretragu, status ili period, ili uklonite filtere.',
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
                  : ReversalDetailsPanel(
                      key: ValueKey(selected),
                      id: selected,
                      onClose: () => ref.read(selectedReversalProvider.notifier).select(null),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ime podnosioca (14/20 500) i broj reference transakcije ispod (12/16 sekundarno), kao korisnik i email u 2d.
class _RequesterCell extends StatelessWidget {
  const _RequesterCell({required this.row, required this.selected});

  final ReversalRequestResponse row;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        UserAvatar(
          firstName: row.requestedByFirstName,
          lastName: row.requestedByLastName,
          photoKey: row.requestedByPhotoKey,
          selected: selected,
        ),
        const SizedBox(width: AppConstants.userAvatarGap),
        Expanded(child: _text(theme)),
      ],
    );
  }

  Widget _text(ThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${row.requestedByFirstName} ${row.requestedByLastName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
        ),
        Text(
          row.transactionReferenceNumber,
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
