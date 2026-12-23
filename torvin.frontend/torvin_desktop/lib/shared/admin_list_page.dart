import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'data_table_card.dart';
import 'master_detail_layout.dart';

/// Tekst praznog stanja: ikona, naslov i objašnjenje.
typedef EmptyText = ({IconData icon, String title, String message});

/// Ekran admina koji samo čita: naslov i broj, tabela s filterima lijevo i detalji odabranog reda desno, isto kao
/// Korisnici (2d) i njihova prazna stanja i greška (2e). `T` je red tabele.
class AdminListPage<T> extends StatelessWidget {
  const AdminListPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.list,
    required this.columns,
    required this.cells,
    required this.filters,
    required this.filtered,
    required this.empty,
    required this.noMatch,
    required this.onClearFilters,
    required this.onRetry,
    required this.onPage,
    required this.isSelected,
    required this.onSelect,
    required this.detail,
  });

  final String title;

  /// `null` dok se broj ne pročita; red ostaje prazan, da se zaglavlje ne pomjeri.
  final String? subtitle;
  final AsyncValue<PagedResult<T>> list;
  final List<TableColumn> columns;
  final List<Widget> Function(T row) cells;
  final Widget filters;

  /// Prazna lista uz filter znači da filter ništa ne nalazi, a bez njega da podataka još nema.
  final bool filtered;
  final EmptyText empty;
  final EmptyText noMatch;
  final VoidCallback onClearFilters;
  final VoidCallback onRetry;
  final ValueChanged<int> onPage;
  final bool Function(T row) isSelected;
  final ValueChanged<T> onSelect;
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final page = list.value;

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.headlineMedium),
          Text(subtitle ?? '', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: AppConstants.adminSectionGap),
          Expanded(
            child: MasterDetailLayout(
              master: DataTableCard<T>(
                columns: columns,
                rows: page?.items ?? const [],
                filters: filters,
                isSelected: isSelected,
                onRowTap: onSelect,
                cells: cells,
                placeholder: switch (list) {
                  AsyncError(:final error) when !list.isLoading => ErrorState.adminScreen(
                    title: 'Lista nije učitana',
                    message: ApiException.messageOf(error),
                    onRetry: onRetry,
                  ),
                  _ when list.isLoading || page == null => const SkeletonList(
                    padding: EdgeInsets.all(AppConstants.spacingMD),
                  ),
                  _ when page.items.isEmpty && !filtered => EmptyState.screen(
                    icon: empty.icon,
                    title: empty.title,
                    message: empty.message,
                    bottomInset: AppConstants.screenStateBottomInset,
                    messageWidth: AppConstants.adminStateMessageWidth,
                  ),
                  _ when page.items.isEmpty => EmptyState.screen(
                    icon: noMatch.icon,
                    title: noMatch.title,
                    message: noMatch.message,
                    actionLabel: 'Ukloni filtere',
                    actionStyle: EmptyStateAction.adminOutlined,
                    onAction: onClearFilters,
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
                        onPage: onPage,
                      ),
              ),
              detail: detail,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tekst ćelije u jednom redu, skraćen kad ne stane.
class CellText extends StatelessWidget {
  const CellText(this.text, {super.key, this.strong = false, this.selected = false});

  final String text;

  /// Glavna kolona reda: 14/20 500, a u odabranom redu 600 (2d).
  final bool strong;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;

    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: strong
          ? style?.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500)
          : style?.copyWith(color: context.torvinColors.neutralChip),
    );
  }
}

/// Iznos desno, 14/600. Velik iznos se u uskoj koloni smanji, a ne skrati.
class CellMoney extends StatelessWidget {
  const CellMoney(this.amount, {super.key, required this.currency});

  final double amount;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: MoneyText(amount, currency: currency, style: Theme.of(context).textTheme.titleSmall),
      ),
    );
  }
}
