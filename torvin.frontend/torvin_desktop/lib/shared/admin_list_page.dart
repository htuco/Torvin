import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'data_table_card.dart';
import 'master_detail_layout.dart';
import 'system_admin.dart';
import 'user_avatar.dart';

/// Tekst praznog stanja: ikona, naslov i objašnjenje.
typedef EmptyText = ({IconData icon, String title, String message});

/// Dodavanje zapisa: dugme desno u zaglavlju, a u praznoj listi i ispod poruke.
typedef AddAction = ({String label, VoidCallback onPressed});

/// Zadnja stranica koja postoji, kad je tražena ostala prazna (obrisan joj je zadnji red); inače `null`.
int? lastPageWhenEmpty<T>(AsyncValue<PagedResult<T>> list) {
  final page = list.value;
  return page == null || list.isLoading || page.items.isNotEmpty || page.page == 1
      ? null
      : math.max(1, (page.totalCount / page.pageSize).ceil());
}

/// Ekran liste admina: naslov i broj, tabela s filterima lijevo i detalji odabranog reda desno, isto kao Korisnici (2d)
/// i njihova prazna stanja i greška (2e). Šifarnici nemaju detalje, a imaju dodavanje i tabove. `T` je red tabele.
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
    this.isSelected,
    this.onSelect,
    this.detail,
    this.add,
    this.toolbar,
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
  final bool Function(T row)? isSelected;
  final ValueChanged<T>? onSelect;
  final Widget? detail;
  final AddAction? add;

  /// Tabovi između zaglavlja i tabele.
  final Widget? toolbar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final page = list.value;
    final add = this.add;
    final toolbar = this.toolbar;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.headlineMedium),
        Text(subtitle ?? '', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (add == null)
            heading
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: heading),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: AppConstants.adminActionPadding),
                  ),
                  onPressed: add.onPressed,
                  icon: const Icon(LucideIcons.plus, size: AppConstants.iconSize),
                  label: Text(add.label),
                ),
              ],
            ),
          const SizedBox(height: AppConstants.adminSectionGap),
          if (toolbar != null) ...[
            // Na prozoru užem od 1280 tabovi se skrolaju umjesto da pređu ivicu
            Align(
              alignment: Alignment.centerLeft,
              child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: toolbar),
            ),
            const SizedBox(height: AppConstants.spacingMD),
          ],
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
                    actionLabel: add?.label,
                    actionStyle: EmptyStateAction.adminPrimary,
                    actionIcon: LucideIcons.plus,
                    onAction: add?.onPressed,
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
  const CellText(this.text, {super.key, this.strong = false, this.selected = false})
    : isPerson = false,
      photoKey = null,
      starred = false;

  /// Ime osobe s njenom slikom.
  const CellText.person(
    this.text, {
    super.key,
    required this.photoKey,
    this.strong = false,
    this.selected = false,
    this.starred = false,
  }) : isPerson = true;

  final String text;

  /// Glavna kolona reda: 14/20 500, a u odabranom redu 600 (2d).
  final bool strong;
  final bool selected;

  final bool isPerson;
  final String? photoKey;

  /// Tekst je ime administratora sistema.
  final bool starred;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;

    final cell = StarredName(
      starred: starred,
      name: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: strong
            ? style?.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500)
            : style?.copyWith(color: context.torvinColors.neutralChip),
      ),
    );
    return isPerson ? PersonName(name: text, photoKey: photoKey, selected: selected, child: cell) : cell;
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
