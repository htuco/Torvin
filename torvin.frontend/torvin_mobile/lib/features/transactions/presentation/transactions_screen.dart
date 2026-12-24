import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filter_chips.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/search_field.dart';
import '../../../app/widgets/tab_header.dart';
import '../../cards/data/card_providers.dart';
import '../data/transaction_providers.dart';
import 'amount_range_dialog.dart';
import 'transaction_tile.dart';

/// Historija mojih transakcija (1o) s pretragom i filterima (smjer, period, kartica, iznos), grupisana po danu. Tab
/// nema `AppBar`, nego zaglavlje 28/36 u sadržaju s dugmetom "+" za slanje.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  /// Najraniji dan koji nudi izbor perioda.
  static final DateTime firstDay = DateTime(2020);

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _search = TextEditingController();
  TransactionFilter _filter = TransactionFilter.none;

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

  Future<void> _choosePeriod() async {
    final period = await showDateRangePicker(
      context: context,
      firstDate: TransactionsScreen.firstDay,
      lastDate: DateTime.now(),
      initialDateRange: _filter.period,
      // Ručni unos datuma otvara mali dijalog s providnom pozadinom, pa je izbor samo kalendarom
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (period != null) {
      _update(_filter.withPeriod(period));
    }
  }

  Future<void> _chooseAmount() async {
    final range = await showAmountRangeDialog(
      context,
      initial: (fromCents: _filter.amountFromCents, toCents: _filter.amountToCents),
    );
    if (range != null) {
      _update(_filter.withAmount(range.fromCents, range.toCents));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Historija i moje kartice (za filter) se traže paralelno
    final history = ref.watch(transactionHistoryProvider(_filter));
    final cardsState = ref.watch(cardListProvider(null));
    final cards = cardsState.value?.items ?? const <CardResponse>[];
    final filter = _filter;
    final scheme = Theme.of(context).colorScheme;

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
                  IconButton.outlined(
                    tooltip: 'PDF izvod',
                    icon: const Icon(LucideIcons.fileText),
                    onPressed: () => context.push(AppRoutes.statement),
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(AppConstants.headerButtonSize),
                      iconSize: AppConstants.headerButtonIconSize,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: scheme.surfaceContainerLowest,
                      foregroundColor: scheme.onSurface,
                      side: BorderSide(color: scheme.outline),
                    ),
                  ),
                  const SizedBox(width: AppConstants.spacingSM),
                  IconButton(
                    tooltip: 'Pošalji novac',
                    icon: const Icon(LucideIcons.plus),
                    onPressed: () => context.push(AppRoutes.newTransaction),
                    // Primarno dugme ikone: pod mišem i pritisnuto je tamnija puna boja, bez providnog sloja (DS)
                    style: ButtonStyle(
                      fixedSize: const WidgetStatePropertyAll(Size.square(AppConstants.headerButtonSize)),
                      iconSize: const WidgetStatePropertyAll(AppConstants.headerButtonIconSize),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                      foregroundColor: WidgetStatePropertyAll(scheme.onPrimary),
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.hovered) || states.contains(WidgetState.pressed)
                            ? AppTheme.primaryPressed(scheme)
                            : scheme.primary,
                      ),
                    ),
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
              child: SearchField(
                controller: _search,
                label: 'Pretraga',
                hint: 'Ime, napomena ili referenca',
                onSearch: (text) => _update(filter.withFts(text.isEmpty ? null : text)),
              ),
            ),
            FilterChips<TransactionDirection?>(
              padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
              options: const [
                ('Sve', null),
                ('Primljeno', TransactionDirection.received),
                ('Poslano', TransactionDirection.sent),
              ],
              selected: filter.direction,
              onSelected: (direction) => _update(filter.withDirection(direction)),
            ),
            const SizedBox(height: AppConstants.spacingSM),
            _MoreFilters(
              filter: filter,
              cards: cards,
              onPeriod: _choosePeriod,
              onAmount: _chooseAmount,
              onChanged: _update,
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
            const SizedBox(height: AppConstants.spacingMD),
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

  /// Redovi po lokalnom danu, najnoviji prvi (redoslijed servera). Zbira dana nema, jer su kartice u više valuta.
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
            if (index > 0) const SizedBox(height: AppConstants.spacingMD),
            // Zaglavlje dana je 13/16, 500, sekundarno, kao labela polja (1o)
            Text(day, style: FieldNote.labelStyle(Theme.of(context))),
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

/// Period, kartica i iznos. Aktivan filter je izabran čip s vrijednošću i X koji ga uklanja.
class _MoreFilters extends StatelessWidget {
  const _MoreFilters({
    required this.filter,
    required this.cards,
    required this.onPeriod,
    required this.onAmount,
    required this.onChanged,
  });

  final TransactionFilter filter;
  final List<CardResponse> cards;
  final VoidCallback onPeriod;
  final VoidCallback onAmount;
  final ValueChanged<TransactionFilter> onChanged;

  static String _amountLabel(int? from, int? to) {
    const text = MoneyFormatter.centsText;
    return switch ((from, to)) {
      (final from?, final to?) => '${text(from)} – ${text(to)}',
      (final from?, null) => 'od ${text(from)}',
      (null, final to?) => 'do ${text(to)}',
      _ => 'Iznos',
    };
  }

  @override
  Widget build(BuildContext context) {
    final period = filter.period;
    final card = cards.where((card) => card.id == filter.cardId).firstOrNull;
    final hasAmount = filter.amountFromCents != null || filter.amountToCents != null;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
      child: Row(
        children: [
          _FilterChip(
            icon: LucideIcons.calendar,
            label: period == null
                ? 'Period'
                : '${DateFormatter.date(period.start)} – ${DateFormatter.date(period.end)}',
            active: period != null,
            onPressed: onPeriod,
            onClear: () => onChanged(filter.withPeriod(null)),
          ),
          MenuAnchor(
            reservedPadding: const EdgeInsets.all(AppConstants.spacingSM).withBottomInset(context),
            menuChildren: [
              MenuItemButton(onPressed: () => onChanged(filter.withCard(null)), child: const Text('Sve kartice')),
              for (final card in cards)
                MenuItemButton(onPressed: () => onChanged(filter.withCard(card.id)), child: Text(card.label)),
            ],
            builder: (context, controller, _) => _FilterChip(
              label: card?.label ?? 'Sve kartice',
              active: card != null,
              onPressed: () => controller.isOpen ? controller.close() : controller.open(),
              onClear: () => onChanged(filter.withCard(null)),
            ),
          ),
          _FilterChip(
            label: _amountLabel(filter.amountFromCents, filter.amountToCents),
            active: hasAmount,
            onPressed: onAmount,
            onClear: () => onChanged(filter.withAmount(null, null)),
          ),
        ],
      ),
    );
  }
}

/// Čip filtera iz 1o: visina 36, padding 12, ikona i strelica 13 s razmakom 6. Neaktivan ima boju kartice, ivicu i
/// strelicu dolje, a aktivan je pun tamni s vrijednošću i X koji uklanja filter, bez ikone ispred (1r). X se dodiruje
/// na cijelom desnom dijelu čipa (razmak, X i padding), jer bi sama ikona 13 bila premala za prst.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.onPressed,
    required this.onClear,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;
  final VoidCallback onClear;

  /// Ikona ispred teksta (kalendar za period).
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = active ? scheme.onInverseSurface : scheme.onSurface;
    final icon = active ? null : this.icon;
    const gap = SizedBox(width: AppConstants.chipGap);
    // Desni dio čipa: razmak 6, X ili strelica 13 i padding 12
    const trailingPadding = EdgeInsets.only(left: AppConstants.chipGap, right: AppConstants.filterChipIconPadding);

    return Padding(
      padding: const EdgeInsets.only(right: AppConstants.spacingSM),
      child: Material(
        color: active ? scheme.inverseSurface : scheme.surfaceContainerLowest,
        shape: StadiumBorder(side: active ? BorderSide.none : BorderSide(color: scheme.outline)),
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          // Svijetli hover iz teme bi preko punog tamnog čipa sakrio tekst, pa aktivan čip nema hover
          hoverColor: active ? Colors.transparent : null,
          child: Container(
            height: AppConstants.filterChipHeight,
            padding: const EdgeInsets.only(left: AppConstants.filterChipIconPadding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: AppConstants.filterChipIconSize, color: foreground), gap],
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: foreground,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (active)
                  Tooltip(
                    message: 'Ukloni filter',
                    child: InkResponse(
                      onTap: onClear,
                      hoverColor: Colors.transparent,
                      child: Container(
                        height: AppConstants.filterChipHeight,
                        padding: trailingPadding,
                        child: Icon(LucideIcons.x, size: AppConstants.filterChipIconSize, color: foreground),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: trailingPadding,
                    child: Icon(LucideIcons.chevronDown, size: AppConstants.filterChipIconSize, color: foreground),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
