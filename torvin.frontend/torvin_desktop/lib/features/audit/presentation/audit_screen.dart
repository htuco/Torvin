import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_list_page.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/filter_bar.dart';
import '../data/audit_labels.dart';
import '../data/audit_log_response.dart';
import '../data/audit_providers.dart';
import 'audit_details_panel.dart';

/// Audit trag: ko je šta i kada promijenio, a desno stare i nove vrijednosti. Samo čitanje.
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Vrijeme', flex: 4),
    TableColumn('Akter', flex: 4),
    TableColumn('Akcija', flex: 4),
    TableColumn('Zapis', flex: 4),
    TableColumn('Opis', flex: 6),
  ];

  /// Uz otvoren panel za pet kolona nema mjesta, a zapis i opis su i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Vrijeme', flex: 4),
    TableColumn('Akter', flex: 3),
    TableColumn('Akcija', flex: 4),
  ];

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(auditCountProvider).value;
    final filter = ref.watch(auditFilterProvider);
    final filters = ref.read(auditFilterProvider.notifier);
    final selected = ref.watch(selectedAuditLogProvider);
    final select = ref.read(selectedAuditLogProvider.notifier).select;

    return AdminListPage<AuditLogResponse>(
      title: 'Audit trag',
      subtitle: count == null ? null : '${CountFormatter.format(count)} ukupno',
      list: ref.watch(auditListProvider),
      columns: selected == null ? AuditScreen.columns : AuditScreen.compactColumns,
      cells: (row) => [
        CellText(DateFormatter.dateTimeComma(row.createdAt)),
        if (row.isSystem)
          CellText(row.actor, strong: true, selected: row.id == selected?.id)
        else
          CellText.person(
            row.actor,
            photoKey: row.actorPhotoKey,
            strong: true,
            selected: row.id == selected?.id,
            starred: row.isActorSystemAdmin,
          ),
        CellText(AuditLabels.action(row.action)),
        if (selected == null) ...[
          CellText(AuditLabels.entityType(row.entityType)),
          CellText(row.description ?? AuditLabels.none),
        ],
      ],
      filters: _Filters(search: _search, filter: filter, filters: filters),
      filtered: !filter.isDefault,
      empty: const (
        icon: LucideIcons.scrollText,
        title: 'Audit trag je prazan',
        message: 'Ovdje se bilježe promjene kartica, naloga, zahtjeva, računa, obavijesti i šifarnika.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema zapisa za ove filtere',
        message: 'Promijenite pretragu, akciju, vrstu zapisa ili period, ili uklonite filtere.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: () {
        ref.invalidate(auditListProvider);
        ref.invalidate(auditCountProvider);
      },
      onPage: filters.goToPage,
      isSelected: (row) => row.id == selected?.id,
      onSelect: select,
      detail: selected == null
          ? null
          : AuditDetailsPanel(key: ValueKey(selected.id), log: selected, onClose: () => select(null)),
    );
  }
}

/// Četiri filtera u jednom redu. Uz otvoren panel su u dva reda, da nazivi akcija ostanu čitljivi.
class _Filters extends StatelessWidget {
  const _Filters({required this.search, required this.filter, required this.filters});

  final TextEditingController search;
  final AuditFilter filter;
  final AuditFilterNotifier filters;

  @override
  Widget build(BuildContext context) {
    final searchField = FilterSearchField(controller: search, hint: 'Akter ili opis', onSearch: filters.setSearch);
    final action = _CodeDropdown(
      all: 'Sve akcije',
      names: AuditLabels.actions,
      value: filter.action,
      onChanged: filters.setAction,
    );
    final entityType = _CodeDropdown(
      all: 'Svi zapisi',
      names: AuditLabels.entityTypes,
      value: filter.entityType,
      onChanged: filters.setEntityType,
    );
    final period = FilterPeriodField(
      width: AppConstants.filterPeriodWidth,
      period: filter.period,
      onChanged: filters.setPeriod,
    );
    const gap = SizedBox(width: AppConstants.spacingRow);

    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= AppConstants.filterAuditBreakpoint
          ? FilterBar(
              children: [
                Expanded(child: searchField),
                action,
                entityType,
                period,
              ],
            )
          : Padding(
              padding: const EdgeInsets.all(AppConstants.spacingMD),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: searchField),
                      gap,
                      period,
                    ],
                  ),
                  const SizedBox(height: AppConstants.spacingRow),
                  Row(
                    children: [
                      Expanded(child: action),
                      gap,
                      Expanded(child: entityType),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

class _CodeDropdown extends StatelessWidget {
  const _CodeDropdown({required this.all, required this.names, required this.value, required this.onChanged});

  final String all;

  /// Naziv po kodu, redom kojim se nudi.
  final Map<String, String> names;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return FilterDropdown<String?>(
      width: AppConstants.filterAuditWidth,
      value: value,
      items: [
        DropdownMenuItem(child: Text(all)),
        for (final MapEntry(key: code, value: name) in names.entries)
          DropdownMenuItem(
            value: code,
            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
