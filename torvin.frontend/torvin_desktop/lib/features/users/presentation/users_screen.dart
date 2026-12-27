import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/data_table_card.dart';
import '../../../shared/filter_bar.dart';
import '../../../shared/master_detail_layout.dart';
import '../../../shared/user_avatar.dart';
import '../data/user_providers.dart';
import '../data/user_response.dart';
import 'user_details_panel.dart';

/// Korisnici (2d): tabela s pretragom i statusom lijevo, a profil odabranog korisnika desno, gdje se blokira ili
/// aktivira. Admin ostaje u kontekstu liste dok pregleda više korisnika.
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  /// Omjer 4/2/3/5: s otvorenim panelom na najužem prozoru (1280) tabela ima ~520 px, a chip "Neverifikovan" treba
  /// najmanje ~130.
  static const List<TableColumn> columns = [
    TableColumn('Korisnik', flex: 4),
    TableColumn('Kartice', flex: 2, alignEnd: true),
    TableColumn('Registrovan', flex: 3),
    TableColumn('Status', flex: 5),
  ];

  /// Zaglavlje 2d: "3.482 registrovana · 3.341 aktivan". Oblik riječi zavisi od zadnje cifre, a 11–14 su uvijek
  /// "registrovanih" i "aktivnih" (kao broj kartica na mobilnoj).
  @visibleForTesting
  static String countLabel(int total, int active) =>
      '${CountFormatter.format(total)} ${_form(total, 'registrovan', 'registrovana', 'registrovanih')} · '
      '${CountFormatter.format(active)} ${_form(active, 'aktivan', 'aktivna', 'aktivnih')}';

  static String _form(int count, String one, String few, String many) {
    final lastTwo = count % 100;
    final last = count % 10;
    return switch (last) {
      _ when lastTwo >= 11 && lastTwo <= 14 => many,
      1 => one,
      2 || 3 || 4 => few,
      _ => many,
    };
  }

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Pretraga ostaje u filteru i kad se ekran ponovo otvori, pa je polje prikaže
    _search.text = ref.read(userFilterProvider).fts;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _search.clear();
    ref.read(userFilterProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = ref.watch(userCountsProvider).value;
    final filter = ref.watch(userFilterProvider);
    final filters = ref.read(userFilterProvider.notifier);
    final list = ref.watch(userListProvider);
    final selected = ref.watch(selectedUserProvider);
    final page = list.value;

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Korisnici', style: theme.textTheme.headlineMedium),
          // Prazan red dok se brojevi ne pročitaju, da se zaglavlje ne pomjeri
          Text(
            counts == null ? '' : UsersScreen.countLabel(counts.total, counts.active),
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppConstants.adminSectionGap),
          Expanded(
            child: MasterDetailLayout(
              master: DataTableCard<UserResponse>(
                columns: UsersScreen.columns,
                rows: page?.items ?? const [],
                filters: FilterBar(
                  children: [
                    Expanded(
                      child: FilterSearchField(
                        controller: _search,
                        hint: 'Ime ili e-mail',
                        onSearch: filters.setSearch,
                      ),
                    ),
                    FilterDropdown<UserStatus?>(
                      width: AppConstants.filterStatusWidth,
                      value: filter.status,
                      items: [
                        const DropdownMenuItem(child: Text('Svi statusi')),
                        for (final status in UserStatus.values)
                          DropdownMenuItem(value: status, child: Text(status.filterLabel)),
                      ],
                      onChanged: filters.setStatus,
                    ),
                  ],
                ),
                isSelected: (row) => row.id == selected,
                onRowTap: (row) => ref.read(selectedUserProvider.notifier).select(row.id),
                cells: (row) => [
                  _UserCell(row: row, selected: row.id == selected),
                  Text(CountFormatter.format(row.cardCount), textAlign: TextAlign.end),
                  Text(
                    DateFormatter.date(row.createdAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: context.torvinColors.neutralChip),
                  ),
                  StatusChip(label: row.status.label, tone: row.status.tone, compact: true),
                ],
                placeholder: switch (list) {
                  AsyncError(:final error) when !list.isLoading => ErrorState.screen(
                    title: 'Lista nije učitana',
                    message: ApiException.messageOf(error),
                    onRetry: () {
                      ref.invalidate(userListProvider);
                      ref.invalidate(userCountsProvider);
                    },
                  ),
                  _ when list.isLoading || page == null => const SkeletonList(
                    padding: EdgeInsets.all(AppConstants.spacingMD),
                  ),
                  _ when page.items.isEmpty && filter.isDefault => const EmptyState.screen(
                    icon: LucideIcons.users,
                    title: 'Još nema korisnika',
                    message: 'Korisnici se pojavljuju ovdje čim se registruju u mobilnoj aplikaciji.',
                    bottomInset: AppConstants.screenStateBottomInset,
                    messageWidth: AppConstants.adminStateMessageWidth,
                  ),
                  _ when page.items.isEmpty => EmptyState.screen(
                    icon: LucideIcons.userSearch,
                    title: 'Nema korisnika za ovu pretragu',
                    message: 'Provjerite ime ili e-mail, ili uklonite filtere.',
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
                  : UserDetailsPanel(
                      key: ValueKey(selected),
                      id: selected,
                      onClose: () => ref.read(selectedUserProvider.notifier).select(null),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar 32, ime (14/20 500, a odabran red 600) i email ispod (12/16 sekundarno), kao u 2d.
class _UserCell extends StatelessWidget {
  const _UserCell({required this.row, required this.selected});

  final UserResponse row;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        UserAvatar(firstName: row.firstName, lastName: row.lastName, photoKey: row.photoKey, selected: selected),
        const SizedBox(width: AppConstants.userAvatarGap),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
              ),
              Text(
                row.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w400,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
