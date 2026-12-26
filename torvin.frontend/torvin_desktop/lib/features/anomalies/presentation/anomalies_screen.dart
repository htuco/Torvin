import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/admin_list_page.dart';
import '../../../shared/anomaly_signals.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/filter_bar.dart';
import '../../cards/data/card_providers.dart';
import '../../transactions/data/transaction_providers.dart';
import '../../users/data/user_providers.dart';
import '../data/admin_anomalies_repository.dart';
import '../data/anomaly_providers.dart';
import '../data/anomaly_response.dart';
import 'anomaly_review_dialog.dart';

/// Transakcije koje je detekcija ocijenila, od najvećeg skora: podrazumijevano one koje čekaju
/// pregled. Desno su doprinosi signala, pregled i veze na transakciju, pošiljaoca i karticu.
class AnomaliesScreen extends ConsumerStatefulWidget {
  const AnomaliesScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Referenca', flex: 5),
    TableColumn('Pošiljalac', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Vrijeme', flex: 4),
    TableColumn('Skor', flex: 3),
    TableColumn('Pregled', flex: 4),
  ];

  /// Uz otvoren panel za sve kolone nema mjesta, a pošiljalac, vrijeme i pregled su i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Referenca', flex: 5),
    TableColumn('Iznos', flex: 4, alignEnd: true),
    TableColumn('Skor', flex: 3),
  ];

  @override
  ConsumerState<AnomaliesScreen> createState() => _AnomaliesScreenState();
}

class _AnomaliesScreenState extends ConsumerState<AnomaliesScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(waitingAnomalyCountProvider).value;
    final filter = ref.watch(anomalyFilterProvider);
    final filters = ref.read(anomalyFilterProvider.notifier);
    final selected = ref.watch(selectedAnomalyProvider);
    final select = ref.read(selectedAnomalyProvider.notifier).select;
    // Pregledana transakcija ispadne iz filtera "Čeka pregled", pa zadnja stranica može ostati prazna
    ref.listen(anomalyListProvider, (_, next) {
      if (lastPageWhenEmpty(next) case final page?) {
        filters.goToPage(page);
      }
    });

    return AdminListPage<AnomalyResponse>(
      title: 'Anomalije',
      subtitle: count == null ? null : 'Čeka pregled: ${CountFormatter.format(count)}',
      list: ref.watch(anomalyListProvider),
      columns: selected == null ? AnomaliesScreen.columns : AnomaliesScreen.compactColumns,
      cells: (row) => [
        CellText(row.referenceNumber, strong: true, selected: row.transactionId == selected?.transactionId),
        if (selected == null) CellText.person(row.sender, photoKey: row.senderPhotoKey),
        CellMoney(row.amount, currency: row.currencyCode),
        if (selected == null) CellText(DateFormatter.dateTimeComma(row.transactionCreatedAt)),
        _Score(anomaly: row),
        if (selected == null) _ReviewChip(anomaly: row),
      ],
      filters: FilterBar(
        children: [
          Expanded(
            child: FilterSearchField(
              controller: _search,
              hint: 'Pošiljalac ili referenca',
              onSearch: filters.setSearch,
            ),
          ),
          FilterDropdown<AnomalyView>(
            width: AppConstants.filterStatusWidth,
            value: filter.view,
            items: [for (final view in AnomalyView.values) DropdownMenuItem(value: view, child: Text(view.label))],
            onChanged: filters.setView,
          ),
          FilterPeriodField(width: AppConstants.filterPeriodWidth, period: filter.period, onChanged: filters.setPeriod),
        ],
      ),
      filtered: !filter.isDefault,
      empty: const (
        icon: LucideIcons.circleCheck,
        title: 'Ništa ne čeka pregled',
        message: 'Transakcije koje odstupaju od navika pošiljaoca pojavljuju se ovdje. Pregledane su u filteru.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema transakcija za ove filtere',
        message: 'Promijenite pretragu ili period, ili uklonite filtere.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: () {
        ref.invalidate(anomalyListProvider);
        ref.invalidate(waitingAnomalyCountProvider);
      },
      onPage: filters.goToPage,
      isSelected: (row) => row.transactionId == selected?.transactionId,
      onSelect: select,
      detail: selected == null ? null : _AnomalyPanel(anomaly: selected, onClose: () => select(null)),
    );
  }
}

/// Skor, a uz označenu transakciju i isti znak kao u tabeli Transakcija.
class _Score extends StatelessWidget {
  const _Score({required this.anomaly});

  final AnomalyResponse anomaly;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(AnomalyResponse.percent(anomaly.score), style: Theme.of(context).textTheme.titleSmall),
      if (anomaly.isAnomaly) ...[
        const SizedBox(width: AppConstants.spacingXS),
        Tooltip(
          message: 'Označena kao anomalija',
          child: Icon(
            LucideIcons.triangleAlert,
            size: AppConstants.filterTrailingIconSize,
            color: context.torvinColors.errorText,
          ),
        ),
      ],
    ],
  );
}

class _ReviewChip extends StatelessWidget {
  const _ReviewChip({required this.anomaly});

  final AnomalyResponse anomaly;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = anomaly.review;
    return Align(
      alignment: Alignment.centerLeft,
      child: StatusChip(label: label, tone: tone, compact: true),
    );
  }
}

class _AnomalyPanel extends ConsumerWidget {
  const _AnomalyPanel({required this.anomaly, required this.onClose});

  final AnomalyResponse anomaly;
  final VoidCallback onClose;

  /// Poslije ishoda ili neuspjeha (npr. drugi admin je bio brži) lista, broj i panel pokazuju stanje sa servera.
  Future<void> _review(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(adminAnomaliesRepositoryProvider);
    final select = ref.read(selectedAnomalyProvider.notifier).select;
    final outcome = await showAnomalyReviewDialog(
      context,
      onReview: (outcome, note) async => select(await repository.review(anomaly.id, outcome: outcome, note: note)),
    );
    if (outcome == DecisionOutcome.cancelled || !context.mounted) {
      return;
    }
    ref.invalidate(anomalyListProvider);
    ref.invalidate(waitingAnomalyCountProvider);
    if (outcome == DecisionOutcome.decided) {
      showTorvinSnackBar(context, 'Ishod pregleda je sačuvan.');
      return;
    }
    try {
      final fresh = await repository.forTransaction(
        transactionId: anomaly.transactionId,
        referenceNumber: anomaly.referenceNumber,
      );
      // Admin je u međuvremenu možda otvorio drugi red
      if (context.mounted && fresh != null && ref.read(selectedAnomalyProvider)?.id == anomaly.id) {
        select(fresh);
      }
    } on ApiException {
      // Panel ostaje sa starim podacima, a grešku već pokazuje lista
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardId = anomaly.senderCardId;
    return PanelCard(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeader(
              icon: LucideIcons.triangleAlert,
              title: MoneyFormatter.format(anomaly.amount, currency: anomaly.currencyCode),
              status: _ReviewChip(anomaly: anomaly),
              onClose: onClose,
            ),
            PanelSection(
              title: 'Transakcija',
              items: [
                InfoItem.person('Pošiljalac', anomaly.sender, photoKey: anomaly.senderPhotoKey),
                InfoItem.person('Primalac', anomaly.receiver, photoKey: anomaly.receiverPhotoKey),
                InfoItem('Referenca', anomaly.referenceNumber),
                InfoItem('Vrijeme', DateFormatter.dateTimeComma(anomaly.transactionCreatedAt)),
              ],
            ),
            AnomalySignals(anomaly: anomaly),
            if (anomaly.outcome != null)
              PanelSection(
                title: 'Pregled',
                first: false,
                items: [
                  InfoItem.person(
                    'Pregledao',
                    anomaly.reviewedBy ?? '—',
                    photoKey: anomaly.reviewedByPhotoKey,
                    starred: anomaly.isReviewerSystemAdmin,
                  ),
                  InfoItem('Vrijeme', DateFormatter.dateTimeComma(anomaly.reviewedAt!)),
                  InfoItem('Napomena', anomaly.reviewNote ?? '—', wide: true),
                ],
              )
            else if (anomaly.isAnomaly)
              PanelLinks(
                last: false,
                children: [
                  FilledButton.icon(
                    onPressed: () => _review(context, ref),
                    icon: const Icon(LucideIcons.clipboardCheck, size: AppConstants.detailsActionIconSize),
                    label: const Text('Upiši ishod pregleda'),
                  ),
                ],
              ),
            // Sumnjiva transakcija ne blokira karticu sama, nego vodi admina na nju
            if (anomaly.outcome == AnomalyOutcome.suspicious && cardId != null)
              PanelLinks(
                last: false,
                children: [
                  OutlinedButton.icon(
                    style: PanelLinks.pairStyle,
                    onPressed: () {
                      ref.read(selectedCardProvider.notifier).select(cardId);
                      context.push(AppRoutes.cards);
                    },
                    icon: const Icon(LucideIcons.creditCard, size: AppConstants.detailsActionIconSize),
                    label: const Text('Otvori karticu pošiljaoca'),
                  ),
                ],
              ),
            PanelLinks(
              children: [
                OutlinedButton.icon(
                  style: PanelLinks.pairStyle,
                  onPressed: () {
                    ref.read(selectedTransactionProvider.notifier).select(anomaly.transactionId);
                    context.push(AppRoutes.transactions);
                  },
                  icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.detailsActionIconSize),
                  label: const Text('Otvori transakciju'),
                ),
                OutlinedButton.icon(
                  style: PanelLinks.pairStyle,
                  onPressed: () {
                    ref.read(selectedUserProvider.notifier).select(anomaly.senderUserId);
                    context.push(AppRoutes.users);
                  },
                  icon: const Icon(LucideIcons.user, size: AppConstants.detailsActionIconSize),
                  label: const Text('Otvori korisnika'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
