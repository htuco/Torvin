import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_cancel_dialog.dart';
import '../../../shared/admin_list_page.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/filter_bar.dart';
import '../data/administrator_providers.dart';
import '../data/administrator_response.dart';
import 'administrator_details_panel.dart';
import 'administrator_dialogs.dart';

/// Administratori: lista s pretragom i statusom, dodavanje bez registracije, a desno nova lozinka i deaktivacija. Vidi ga
/// samo administrator sistema.
class AdministratorsScreen extends ConsumerStatefulWidget {
  const AdministratorsScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Administrator', flex: 5),
    TableColumn('Korisničko ime', flex: 4),
    TableColumn('E-mail', flex: 5),
    TableColumn('Posljednja prijava', flex: 4),
    TableColumn('Status', flex: 4),
  ];

  /// Uz otvoren panel za pet kolona nema mjesta, a email i prijava su i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Administrator', flex: 5),
    TableColumn('Korisničko ime', flex: 4),
    TableColumn('Status', flex: 5),
  ];

  @override
  ConsumerState<AdministratorsScreen> createState() => _AdministratorsScreenState();
}

class _AdministratorsScreenState extends ConsumerState<AdministratorsScreen> {
  final _search = TextEditingController();

  AdministratorList get _list => ref.read(administratorListProvider.notifier);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    AdministratorPasswordResponse? created;
    final outcome = await showAddAdministratorDialog(
      context,
      onSave: (draft) async => created = await _list.create(draft),
    );
    if (outcome == DecisionOutcome.decided) {
      _search.clear();
    }
    await _finish(outcome, () => 'Administrator ${created!.administrator.fullName} je dodan.', () => created!);
  }

  Future<void> _resetPassword(AdministratorResponse administrator) async {
    AdministratorPasswordResponse? result;
    final outcome = await showAdministratorConfirmDialog(
      context,
      icon: LucideIcons.keyRound,
      title: 'Postaviti novu lozinku?',
      message:
          'Dosadašnja lozinka (${administrator.fullName}) odmah prestaje važiti, a otvorene prijave se prekidaju. '
          'Nova je privremena i mijenja se pri prvoj prijavi.',
      confirmLabel: 'Postavi novu lozinku',
      errorTitle: 'Lozinka nije postavljena.',
      onConfirm: () async => result = await _list.resetPassword(administrator.id),
    );
    await _finish(outcome, () => 'Nova lozinka je postavljena: ${administrator.fullName}.', () => result!);
  }

  Future<void> _deactivate(AdministratorResponse administrator) async {
    final outcome = await showAdminCancelDialog(
      context,
      title: 'Deaktivirati račun (${administrator.fullName})?',
      message: 'Administrator se odmah odjavljuje i više se ne može prijaviti. Razlog dobija emailom.',
      confirmLabel: 'Deaktiviraj',
      hint: 'npr. Više ne radi u timu',
      errorTitle: 'Deaktivacija nije uspjela.',
      onCancel: (reason) => _list.deactivate(administrator.id, reason),
    );
    await _finish(outcome, () => 'Administrator ${administrator.fullName} je deaktiviran.');
  }

  Future<void> _activate(AdministratorResponse administrator) async {
    final outcome = await showAdministratorConfirmDialog(
      context,
      icon: LucideIcons.userCheck,
      title: 'Aktivirati račun (${administrator.fullName})?',
      message: 'Administrator se ponovo može prijaviti svojom lozinkom.',
      confirmLabel: 'Aktiviraj',
      errorTitle: 'Aktivacija nije uspjela.',
      onConfirm: () => _list.activate(administrator.id),
    );
    await _finish(outcome, () => 'Administrator ${administrator.fullName} je aktiviran.');
  }

  /// Privremena lozinka se pokaže tek kad se prvi dijalog zatvori, a poruka o uspjehu poslije nje, da je ne prekrije.
  Future<void> _finish(
    DecisionOutcome outcome,
    String Function() success, [
    AdministratorPasswordResponse Function()? password,
  ]) async {
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case DecisionOutcome.decided:
        if (password != null) {
          await showTemporaryPasswordDialog(context, password());
        }
        if (mounted) {
          showTorvinSnackBar(context, success());
        }
      case DecisionOutcome.failed:
        _list.reload();
      case DecisionOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(administratorCountProvider).value;
    final filter = ref.watch(administratorFilterProvider);
    final filters = ref.read(administratorFilterProvider.notifier);
    final list = ref.watch(administratorListProvider);
    final select = ref.read(selectedAdministratorProvider.notifier).select;
    final selectedId = ref.watch(selectedAdministratorProvider);
    // Panel prikazuje red tabele, pa se zatvori kad reda više nema na stranici
    final selected = list.value?.items.where((row) => row.id == selectedId).firstOrNull;

    return AdminListPage<AdministratorResponse>(
      title: 'Administratori',
      subtitle: count == null ? null : '${CountFormatter.format(count)} ukupno',
      add: (label: 'Novi administrator', onPressed: _create),
      list: list,
      columns: selected == null ? AdministratorsScreen.columns : AdministratorsScreen.compactColumns,
      cells: (row) => [
        CellText.person(
          row.fullName,
          photoKey: row.photoKey,
          strong: true,
          selected: row.id == selected?.id,
          starred: row.isSystemAdmin,
        ),
        CellText(row.username),
        if (selected == null) ...[
          CellText(row.email),
          CellText(row.lastLoginAt == null ? 'Nikad' : DateFormatter.dateTime(row.lastLoginAt!)),
        ],
        AdministratorStatusChip(row),
      ],
      filters: FilterBar(
        children: [
          Expanded(
            child: FilterSearchField(
              controller: _search,
              hint: 'Ime, korisničko ime ili e-mail',
              onSearch: filters.setSearch,
            ),
          ),
          FilterDropdown<bool?>(
            width: AppConstants.filterStatusWidth,
            value: filter.isActive,
            items: const [
              DropdownMenuItem(child: Text('Svi statusi')),
              DropdownMenuItem(value: true, child: Text('Aktivni')),
              DropdownMenuItem(value: false, child: Text('Deaktivirani')),
            ],
            onChanged: filters.setActive,
          ),
        ],
      ),
      filtered: !filter.isDefault,
      empty: const (
        icon: LucideIcons.shieldCheck,
        title: 'Još nema administratora',
        message: 'Dodajte administratora, pa mu predajte privremenu lozinku.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema administratora za ove filtere',
        message: 'Promijenite pretragu ili status, ili uklonite filtere.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: _list.reload,
      onPage: filters.goToPage,
      isSelected: (row) => row.id == selected?.id,
      onSelect: (row) => select(row.id),
      detail: selected == null
          ? null
          : AdministratorDetailsPanel(
              key: ValueKey(selected.id),
              administrator: selected,
              onClose: () => select(null),
              onResetPassword: () => _resetPassword(selected),
              onDeactivate: () => _deactivate(selected),
              onActivate: () => _activate(selected),
            ),
    );
  }
}
