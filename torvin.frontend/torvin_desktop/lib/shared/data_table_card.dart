import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Kolona tabele: naslov u zaglavlju, udio širine (`flex`) i poravnanje (iznosi desno).
class TableColumn {
  const TableColumn(this.label, {this.flex = 1, this.alignEnd = false});

  final String label;
  final int flex;
  final bool alignEnd;
}

/// Tabela admina u kartici (2d): filteri gore, zaglavlje 36, redovi 52 sa zebrom, odabran red u tintu primarne i
/// paginacija servera dolje. Nije Materialov `DataTable`, jer on ima zaglavlje 56 i redove 48 bez odabira reda.
///
/// `placeholder` stoji umjesto redova (učitavanje, prazno stanje, greška), a zaglavlje ostaje, kao u 2e.
class DataTableCard<T> extends StatelessWidget {
  const DataTableCard({
    super.key,
    required this.columns,
    required this.rows,
    required this.cells,
    this.filters,
    this.isSelected,
    this.onRowTap,
    this.pagination,
    this.placeholder,
    this.rowHeight = AppConstants.tableRowHeight,
  });

  final List<TableColumn> columns;
  final List<T> rows;

  /// Ćelije jednog reda, istim redom kao `columns`.
  final List<Widget> Function(T row) cells;
  final Widget? filters;
  final bool Function(T row)? isSelected;
  final ValueChanged<T>? onRowTap;
  final TablePagination? pagination;
  final Widget? placeholder;

  /// Red je 52 (2d), a u Transakcijama 44 (2g).
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = this.placeholder;
    final pagination = this.pagination;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      // Sadržaj je unutar ivice (kao `overflow:hidden` u 2d), pa zaglavlje i redovi ne prekrivaju ivicu kartice
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.borderWidthThin),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard - AppConstants.borderWidthThin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?filters,
              _HeaderRow(columns: columns),
              Expanded(
                child:
                    placeholder ??
                    ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        return _DataRow(
                          columns: columns,
                          cells: cells(row),
                          height: rowHeight,
                          zebra: index.isOdd,
                          selected: isSelected?.call(row) ?? false,
                          onTap: onRowTap == null ? null : () => onRowTap!(row),
                        );
                      },
                    ),
              ),
              if (placeholder == null && pagination != null) pagination,
            ],
          ),
        ),
      ),
    );
  }
}

/// Ćelija s paddingom 16 i udjelom širine kolone.
class _Cell extends StatelessWidget {
  const _Cell({required this.column, required this.child});

  final TableColumn column;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: column.flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.tableCellPadding),
        child: Align(alignment: column.alignEnd ? Alignment.centerRight : Alignment.centerLeft, child: child),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.columns});

  final List<TableColumn> columns;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    // Naslov kolone je 12/16 600 u boji teksta neutralnog chipa (#45556C, tamna #D4D4D4), kao u 2d
    final style = theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600, color: colors.neutralChip);

    return Container(
      height: AppConstants.tableHeaderHeight,
      decoration: BoxDecoration(
        color: colors.tableHeader,
        border: Border.symmetric(horizontal: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Row(
        children: [
          for (final column in columns)
            _Cell(
              column: column,
              child: Text(column.label, style: style),
            ),
        ],
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  const _DataRow({
    required this.columns,
    required this.cells,
    required this.height,
    required this.zebra,
    required this.selected,
    required this.onTap,
  });

  final List<TableColumn> columns;
  final List<Widget> cells;
  final double height;
  final bool zebra;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final background = selected
        ? theme.colorScheme.primaryContainer
        : (zebra ? colors.tableZebra : theme.colorScheme.surfaceContainerLowest);

    return Material(
      color: background,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.tableHeader)),
          ),
          child: DefaultTextStyle.merge(
            style: theme.textTheme.bodyMedium,
            child: Row(
              children: [for (var i = 0; i < columns.length; i++) _Cell(column: columns[i], child: cells[i])],
            ),
          ),
        ),
      ),
    );
  }
}

/// Paginacija servera ispod tabele (2d): "Prikazano x–y od n" lijevo, a desno strelice i brojevi stranica. Uvijek
/// se vide prva i zadnja stranica i one oko trenutne, a preskok je "…".
class TablePagination extends StatelessWidget {
  const TablePagination({
    super.key,
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.onPage,
  });

  final int page;
  final int pageSize;
  final int totalCount;
  final ValueChanged<int> onPage;

  int get pageCount => math.max(1, (totalCount / pageSize).ceil());

  /// Stranice za prikaz; `null` je "…".
  static List<int?> visiblePages(int page, int pageCount) {
    final shown = {1, page - 1, page, page + 1, pageCount}.where((p) => p >= 1 && p <= pageCount).toList()..sort();
    final result = <int?>[];
    for (final p in shown) {
      if (result.isNotEmpty && p - result.last! > 1) {
        result.add(null);
      }
      result.add(p);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = totalCount == 0 ? 0 : (page - 1) * pageSize + 1;
    final last = math.min(page * pageSize, totalCount);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingRow, horizontal: AppConstants.spacingMD),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Prikazano ${CountFormatter.format(first)}–${CountFormatter.format(last)} '
              'od ${CountFormatter.format(totalCount)}',
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          PageButton(
            tooltip: 'Prethodna stranica',
            onPressed: page > 1 ? () => onPage(page - 1) : null,
            child: const Icon(LucideIcons.chevronLeft, size: AppConstants.paginationIconSize),
          ),
          for (final p in visiblePages(page, pageCount)) ...[
            const SizedBox(width: AppConstants.spacingXS),
            if (p == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingXS),
                child: Text('…', style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              )
            else
              PageButton(
                current: p == page,
                // Broj od tri i više cifara ima širu kućicu (40), kao zadnja stranica u 2d
                wide: p >= 100,
                onPressed: p == page ? null : () => onPage(p),
                child: Text(CountFormatter.format(p)),
              ),
          ],
          const SizedBox(width: AppConstants.spacingXS),
          PageButton(
            tooltip: 'Sljedeća stranica',
            onPressed: page < pageCount ? () => onPage(page + 1) : null,
            child: const Icon(LucideIcons.chevronRight, size: AppConstants.paginationIconSize),
          ),
        ],
      ),
    );
  }
}

/// Kućica 32 (zaobljenje 12): trenutna stranica je puna primarna, ostale obrubljene, a onemogućena strelica je
/// prigušena (`subdued`, #90A1B9 u obje teme).
class PageButton extends StatelessWidget {
  const PageButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.current = false,
    this.wide = false,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool current;
  final bool wide;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = current
        ? scheme.onPrimary
        : (onPressed == null ? context.torvinColors.subdued : scheme.onSurface);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
      side: current ? BorderSide.none : BorderSide(color: scheme.outline),
    );

    final button = Material(
      color: current ? scheme.primary : scheme.surfaceContainerLowest,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onPressed,
        child: SizedBox(
          width: wide ? AppConstants.paginationWideButtonWidth : AppConstants.paginationButtonSize,
          height: AppConstants.paginationButtonSize,
          child: Center(
            child: IconTheme.merge(
              data: IconThemeData(color: foreground),
              child: DefaultTextStyle.merge(
                style: theme.textTheme.bodySmall?.copyWith(
                  color: foreground,
                  fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );

    final tooltip = this.tooltip;
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
