import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_list_page.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/filter_bar.dart';
import '../../../shared/segmented_toggle.dart';
import '../data/reference_data_providers.dart';
import '../data/reference_item.dart';
import '../data/reference_kind.dart';
import 'reference_dialogs.dart';

/// Referentni podaci: šest šifarnika u tabovima, s pretragom, dodavanjem, izmjenom i brisanjem. Red već prikazuje sva
/// polja, pa nema panela detalja, a akcije su u redu.
class ReferenceDataScreen extends ConsumerStatefulWidget {
  const ReferenceDataScreen({super.key});

  @override
  ConsumerState<ReferenceDataScreen> createState() => _ReferenceDataScreenState();
}

class _ReferenceDataScreenState extends ConsumerState<ReferenceDataScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static List<TableColumn> _columns(ReferenceKind kind) => [
    const TableColumn('Naziv', flex: 4),
    if (kind.hasCode) const TableColumn('Kod', flex: 4),
    if (kind.hasSymbol) const TableColumn('Simbol', flex: 2),
    if (kind.hasDescription) const TableColumn('Opis', flex: 6),
    const TableColumn('Akcije', flex: 2, alignEnd: true),
  ];

  Future<void> _add(ReferenceKind kind) async {
    ReferenceItem? added;
    final outcome = await showReferenceFormDialog(
      context,
      kind: kind,
      item: null,
      onSave: (draft) async => added = await ref.read(referenceListProvider.notifier).add(kind, draft),
    );
    if (outcome == DecisionOutcome.decided) {
      _search.clear();
    }
    _finish(outcome, () => '${kind.singular} ${added!.titleIn(kind)} je ${kind.feminine ? 'dodana' : 'dodan'}.');
  }

  Future<void> _edit(ReferenceKind kind, ReferenceItem item) async {
    ReferenceItem? saved;
    final outcome = await showReferenceFormDialog(
      context,
      kind: kind,
      item: item,
      onSave: (draft) async => saved = await ref.read(referenceListProvider.notifier).edit(kind, item.id, draft),
    );
    _finish(outcome, () => 'Izmjene su sačuvane: ${saved!.titleIn(kind)}.');
  }

  Future<void> _delete(ReferenceKind kind, ReferenceItem item) async {
    final outcome = await showDeleteReferenceDialog(
      context,
      kind: kind,
      item: item,
      onDelete: () => ref.read(referenceListProvider.notifier).remove(kind, item.id),
    );
    _finish(outcome, () => '${kind.singular} ${item.titleIn(kind)} je ${kind.feminine ? 'obrisana' : 'obrisan'}.');
  }

  /// Poslije greške servera se lista ponovo učita, jer je zapis možda promijenio drugi administrator.
  void _finish(DecisionOutcome outcome, String Function() success) {
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case DecisionOutcome.decided:
        showTorvinSnackBar(context, success());
      case DecisionOutcome.failed:
        ref.read(referenceListProvider.notifier).reload();
      case DecisionOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(referenceFilterProvider);
    final filters = ref.read(referenceFilterProvider.notifier);
    final kind = filter.kind;

    // Obrisan zadnji red stranice ostavi praznu stranicu, pa se lista vrati na zadnju koja postoji
    ref.listen(referenceListProvider, (_, next) {
      final page = next.value;
      if (page != null && !next.isLoading && page.items.isEmpty && page.page > 1) {
        filters.goToPage(math.max(1, (page.totalCount / page.pageSize).ceil()));
      }
    });

    return AdminListPage<ReferenceItem>(
      title: 'Referentni podaci',
      subtitle: 'Šifarnici koje koriste kartice i transakcije',
      add: (label: 'Dodaj ${kind.accusative}', onPressed: () => _add(kind)),
      toolbar: SegmentedToggle<ReferenceKind>(
        values: ReferenceKind.values,
        label: (value) => value.label,
        selected: kind,
        onSelected: (value) {
          _search.clear();
          filters.show(value);
        },
      ),
      list: ref.watch(referenceListProvider),
      columns: _columns(kind),
      cells: (row) => [
        CellText(row.name, strong: true),
        if (kind.hasCode) CellText(row.code!),
        if (kind.hasSymbol) CellText(row.symbol!),
        if (kind.hasDescription) CellText(row.description ?? '—'),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _RowAction(tooltip: 'Uredi', icon: LucideIcons.pencil, onPressed: () => _edit(kind, row)),
            const SizedBox(width: AppConstants.spacingXS),
            // Sistemski zapis server nikad ne briše, a zapis u upotrebi odbije tek na pokušaj, jer ga klijent ne poznaje
            _RowAction(
              tooltip: kind.systemCodes.contains(row.code) ? 'Sistemski zapis se ne može obrisati.' : 'Obriši',
              icon: LucideIcons.trash2,
              color: context.torvinColors.errorText,
              onPressed: kind.systemCodes.contains(row.code) ? null : () => _delete(kind, row),
            ),
          ],
        ),
      ],
      filters: FilterBar(
        children: [
          Expanded(
            // Novo polje po šifarniku, da pretraga koja još čeka ne ode na drugi tab
            child: FilterSearchField(
              key: ValueKey(kind),
              controller: _search,
              hint: kind.hasCode ? 'Naziv ili kod' : 'Naziv',
              onSearch: filters.setSearch,
            ),
          ),
        ],
      ),
      filtered: filter.fts.isNotEmpty,
      empty: (
        icon: LucideIcons.database,
        title: 'Šifarnik je prazan',
        message: 'Dodajte prvi zapis da bi se mogao birati u aplikaciji.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema zapisa za ovu pretragu',
        message: 'Provjerite pretragu ili je uklonite.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: ref.read(referenceListProvider.notifier).reload,
      onPage: filters.goToPage,
    );
  }
}

/// Akcija u redu: ikona 16 u kvadratu 36, da stane u red visine 52.
class _RowAction extends StatelessWidget {
  const _RowAction({required this.tooltip, required this.icon, required this.onPressed, this.color});

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppConstants.detailsPanelCloseSize),
        minimumSize: const Size.square(AppConstants.detailsPanelCloseSize),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.radiusIcon)),
      ),
      icon: Icon(
        icon,
        size: AppConstants.detailsActionIconSize,
        color: onPressed == null ? context.torvinColors.subdued : color,
      ),
    );
  }
}
