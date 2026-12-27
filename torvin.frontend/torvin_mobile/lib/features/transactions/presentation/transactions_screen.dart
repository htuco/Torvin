import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filters.dart';
import '../../../app/widgets/header_action_button.dart';
import '../../../app/widgets/header_add_button.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/search_field.dart';
import '../../../app/widgets/tab_header.dart';
import '../../cards/data/card_providers.dart';
import '../data/transaction_providers.dart';
import 'transaction_filter_sheet.dart';
import 'transaction_tile.dart';

/// Historija mojih transakcija (1o) s pretragom i filterima (smjer, period, kartica, iznos), grupisana po danu. Tab
/// nema `AppBar`, nego zaglavlje 28/36 u sadržaju s dugmetom "+" za slanje.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _search = TextEditingController();
  TransactionFilter _filter = TransactionFilter.none;

  @override
  void initState() {
    super.initState();
    // Tab se prvi put gradi tek kad se otvori, pa zahtjev za filter može već čekati
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyRequestedCard());
  }

  void _applyRequestedCard() {
    final cardId = mounted ? ref.read(requestedCardFilterProvider) : null;
    if (cardId != null) {
      ref.read(requestedCardFilterProvider.notifier).clear();
      _search.clear();
      _update(TransactionFilter(cardId: cardId));
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _update(TransactionFilter filter) => setState(() => _filter = filter);

  void _clearFilters() {
    _search.clear();
    _update(TransactionFilter.none);
  }

  Future<void> _openFilters(Set<TransactionFilterSection> sections) async {
    final filter = await showTransactionFilterSheet(context, initial: _filter, sections: sections);
    if (filter != null && mounted) {
      _update(filter);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Historija i moje kartice (za filter) se traže paralelno
    final history = ref.watch(transactionHistoryProvider(_filter));
    final cardsState = ref.watch(cardListProvider(noCardFilter));
    final cards = cardsState.value?.items ?? const <CardResponse>[];
    ref.listen(requestedCardFilterProvider, (_, _) => _applyRequestedCard());
    final filter = _filter;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabHeader(
              title: 'Transakcije',
              action: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HeaderActionButton(
                    tooltip: 'PDF izvod',
                    icon: LucideIcons.fileText,
                    onPressed: () => context.push(AppRoutes.statement),
                  ),
                  const SizedBox(width: AppConstants.spacingSM),
                  HeaderAddButton(
                    tooltip: 'Pošalji novac',
                    onPressed: () => context.push(AppRoutes.newTransaction),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.spacingLG,
                0,
                AppConstants.spacingLG,
                AppConstants.spacingMD,
              ),
              child: SearchField.list(
                controller: _search,
                hint: 'Ime, napomena ili referenca',
                onSearch: (text) => _update(filter.withFts(text.isEmpty ? null : text)),
              ),
            ),
            TorvinSegmented<TransactionDirection?>(
              options: const [
                ('Sve', null),
                ('Primljeno', TransactionDirection.received),
                ('Poslano', TransactionDirection.sent),
              ],
              selected: filter.direction,
              onSelected: (direction) => _update(filter.withDirection(direction)),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            TorvinFilterRow(
              children: [
                TorvinFilterButton(
                  count: filter.sheetCount,
                  onPressed: () => _openFilters(TransactionFilterSection.values.toSet()),
                ),
                TorvinFilterChip(
                  label: 'Period',
                  value: filter.period == null ? null : periodLabel(filter.period!),
                  icon: LucideIcons.calendar,
                  onPressed: () => _openFilters({TransactionFilterSection.period}),
                  onClear: () => _update(filter.withPeriod(null)),
                ),
                TorvinFilterChip(
                  label: 'Sve kartice',
                  clearTooltip: 'Kartica',
                  value: cards.where((card) => card.id == filter.cardId).firstOrNull?.label,
                  icon: LucideIcons.creditCard,
                  onPressed: () => _openFilters({TransactionFilterSection.card}),
                  onClear: () => _update(filter.withCard(null)),
                ),
                TorvinFilterChip(
                  label: 'Iznos',
                  value: amountLabel(filter.amountFromCents, filter.amountToCents),
                  icon: LucideIcons.coins,
                  onPressed: () => _openFilters({TransactionFilterSection.amount}),
                  onClear: () => _update(filter.withAmount(null, null)),
                ),
              ],
            ),
            if (filter.sheetCount > 0 && history.value != null)
              TorvinFilterSummary(
                text: countText(history.value!.totalCount, 'transakcija', 'transakcije', 'transakcija'),
                onClear: _clearFilters,
              ),
            // Bez kartica filter nudi samo "Sve kartice", pa ekran kaže zašto
            if (cardsState.hasError)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppConstants.spacingLG,
                  AppConstants.spacingSM,
                  AppConstants.spacingLG,
                  0,
                ),
                child: InfoNote('Kartice za filter se nisu učitale. ${ApiException.messageOf(cardsState.error!)}'),
              ),
            const SizedBox(height: AppConstants.filterSheetGap),
            Expanded(
              child: history.when(
                loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
                error: (error, _) => _state(
                  ErrorState.screen(
                    title: 'Transakcije se nisu učitale',
                    message: ApiException.messageOf(error),
                    onRetry: () => ref.invalidate(transactionHistoryProvider(filter)),
                  ),
                ),
                data: (page) => page.items.isEmpty ? _state(_empty()) : _list(page),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Stanje preko ekrana stoji iznad dna sadržaja taba (16), kao lista (1r).
  static Widget _state(Widget state) => Padding(
    padding: const EdgeInsets.only(bottom: AppConstants.spacingMD),
    child: state,
  );

  Widget _empty() {
    if (!_filter.isEmpty) {
      return EmptyState.screen(
        icon: LucideIcons.searchX,
        title: 'Nema rezultata',
        message: 'Pokušajte s drugim periodom ili uklonite filtere.',
        actionLabel: 'Ukloni filtere',
        onAction: _clearFilters,
        actionStyle: EmptyStateAction.outlined,
      );
    }

    return EmptyState.screen(
      icon: LucideIcons.inbox,
      title: 'Još nema transakcija',
      message: 'Kada pošaljete ili primite novac, pojaviće se ovdje.',
      actionLabel: 'Pošalji novac',
      onAction: () => context.push(AppRoutes.newTransaction),
      actionStyle: EmptyStateAction.compact,
    );
  }

  /// Redovi po lokalnom danu, najnoviji prvi (redoslijed servera).
  Widget _list(PagedList<TransactionResponse> page) {
    final days = <String, List<TransactionResponse>>{};
    for (final transaction in page.items) {
      days.putIfAbsent(DateFormatter.dayHeader(transaction.createdAt), () => []).add(transaction);
    }

    return LoadMoreListener(
      onLoadMore: () => ref.read(transactionHistoryProvider(_filter).notifier).loadMore(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          0,
          AppConstants.spacingLG,
          AppConstants.spacingMD,
        ).withBottomInset(context),
        children: [
          for (final (index, MapEntry(key: day, value: transactions)) in days.entries.indexed) ...[
            if (index > 0) const SizedBox(height: AppConstants.filterSheetGap),
            // Zbir zadnjeg dana se ne piše dok ima još stranica, jer dan možda nije cijeli učitan
            _DayHeader(day: day, transactions: transactions, complete: index < days.length - 1 || !page.hasMore),
            const SizedBox(height: AppConstants.spacingSM),
            DetailsPanel.list(
              children: [
                for (final transaction in transactions)
                  TransactionTile(
                    transaction: transaction,
                    date: TransactionTileDate.time,
                    onTap: () => context.push(AppRoutes.transactionDetails(transaction.id)),
                  ),
              ],
            ),
          ],
          PagedListFooter(
            page: page,
            title: 'Starije transakcije se nisu učitale',
            onRetry: () => ref.read(transactionHistoryProvider(_filter).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}

/// Zaglavlje dana (v3 §1): "JUČER · 23.12." lijevo, a desno zbir dana. Kad dan ima više valuta, umjesto zbira stoji
/// broj transakcija. U zbir ulaze transakcije s drugima kod kojih je novac prošao: i poništena, jer njenu korekciju
/// knjiži posebna transakcija suprotnog smjera.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day, required this.transactions, required this.complete});

  final String day;
  final List<TransactionResponse> transactions;
  final bool complete;

  String? _total() {
    if (!complete) {
      return null;
    }
    final counted = transactions
        .where(
          (t) =>
              !t.isOwnCardTransfer && (t.isCompleted || t.transactionStatusCode == TransactionStatusCodes.reversed),
        )
        .toList();
    final currencies = {for (final t in counted) t.currencyCode};
    if (currencies.isEmpty) {
      return null;
    }
    if (currencies.length > 1) {
      return countText(transactions.length, 'transakcija', 'transakcije', 'transakcija');
    }
    final cents = counted.fold<int>(0, (sum, t) => sum + (t.signedAmount * 100).round());
    return MoneyFormatter.format(MoneyFormatter.fromCents(cents), currency: currencies.single, signed: true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.onSurfaceVariant,
    );
    final total = _total();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingXS),
      child: Row(
        children: [
          Expanded(child: Text(day.toUpperCase(), style: style)),
          if (total != null) Text(total, style: style?.copyWith(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
