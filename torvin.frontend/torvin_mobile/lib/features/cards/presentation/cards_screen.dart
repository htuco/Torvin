import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/dashed_border.dart';
import '../../../app/widgets/filters.dart';
import '../../../app/widgets/header_add_button.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/tab_header.dart';
import '../data/card_providers.dart';
import 'card_wallet.dart';

/// Lista mojih kartica (1f) s filterom po statusu, praznim stanjem (1i) i greškom (1j). Tab nema `AppBar`, nego
/// zaglavlje 28/36 u sadržaju, kao Početna.
class CardsScreen extends ConsumerStatefulWidget {
  const CardsScreen({super.key});

  /// "1 kartica", "3 kartice", "5 kartica" (dizajn v3 §4).
  @visibleForTesting
  static String countLabel(int count) =>
      countText(count, 'kartica', 'kartice', 'kartica');

  @override
  ConsumerState<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends ConsumerState<CardsScreen> {
  CardFilter _filter = noCardFilter;

  void _update(CardFilter filter) => setState(() => _filter = filter);

  void _addCard() => context.push(AppRoutes.newCard);

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(cardListProvider(_filter));
    // Dok broj otvorenih kartica nije poznat, dugme je dostupno, a granicu i dalje čuva server
    final limitReached = (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;
    // Bez ijedne kartice (1i) i kod greške (1j) zaglavlje je samo naslov, kao u dizajnu: "Dodaj" je u samom stanju, a
    // filter nema šta da filtrira. Greška ostaje i dok traje "Pokušaj ponovo", pa i zaglavlje ostaje isto
    final controls = switch (cards) {
      AsyncError() => false,
      AsyncData(:final value) when value.items.isEmpty && _filter == noCardFilter => false,
      _ => true,
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabHeader(
              title: 'Kartice',
              action: controls
                  ? HeaderAddButton(tooltip: 'Nova kartica', onPressed: limitReached ? null : _addCard)
                  : null,
            ),
            if (controls) ...[
              if (limitReached)
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppConstants.spacingLG,
                    0,
                    AppConstants.spacingLG,
                    AppConstants.spacingRow,
                  ),
                  child: InfoNote(tooManyCardsMessage),
                ),
              _CardFilters(filter: _filter, onChanged: _update),
              if (_filter != noCardFilter && cards.value != null)
                TorvinFilterSummary(
                  text: CardsScreen.countLabel(cards.value!.totalCount),
                  onClear: () => _update(noCardFilter),
                ),
              const SizedBox(height: AppConstants.filterSheetGap),
            ],
            Expanded(
              child: cards.when(
                // Sive kartice veličine kartice iz paketa
                loading: () => const SkeletonList(
                  rows: 0,
                  blocks: AppConstants.skeletonCards,
                  blockWidth: AppConstants.carouselCardWidth,
                  blockHeight: AppConstants.cardSkeletonHeight,
                  gap: AppConstants.spacingMD,
                  padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
                ),
                error: (error, _) => _state(
                  ErrorState.screen(
                    title: 'Kartice se nisu učitale',
                    message: ApiException.messageOf(error),
                    onRetry: () => ref.invalidate(cardListProvider(_filter)),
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

  /// Stanje preko ekrana stoji iznad dna sadržaja taba (24), kao lista (1i, 1j).
  static Widget _state(Widget state) => Padding(
    padding: const EdgeInsets.only(bottom: AppConstants.spacingLG),
    child: state,
  );

  Widget _empty() {
    if (_filter != noCardFilter) {
      return EmptyState.screen(
        icon: LucideIcons.searchX,
        title: 'Nema kartica za ove filtere',
        message: 'Uklonite neki filter ili prikažite sve kartice.',
        actionLabel: 'Prikaži sve',
        actionStyle: EmptyStateAction.outlined,
        onAction: () => _update(noCardFilter),
        bottomInset: AppConstants.screenStateBottomInset,
      );
    }

    return _NoCards(onAdd: _addCard);
  }

  void _open(CardResponse card) => context.push(AppRoutes.cardDetails(card.id));

  Widget _list(PagedList<CardResponse> page) {
    return LoadMoreListener(
      onLoadMore: () => ref.read(cardListProvider(_filter).notifier).loadMore(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          0,
          AppConstants.spacingLG,
          AppConstants.spacingLG,
        ).withBottomInset(context),
        children: [
          // Uz uključen filter broj je već u sažetku
          if (_filter == noCardFilter) ...[
            _Summary(page: page),
            const SizedBox(height: AppConstants.spacingMD),
          ],
          CardWallet(cards: page.items, onOpen: _open),
          const SizedBox(height: AppConstants.spacingMD),
          CardBalances(cards: page.items, onOpen: _open),
          PagedListFooter(
            page: page,
            title: 'Ostale kartice se nisu učitale',
            onRetry: () => ref.read(cardListProvider(_filter).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}

/// Nema nijedne kartice (1i): isprekidana kartica 240×148 s ikonom 32, naslov 24 ispod nje, poruka 16 ispod naslova i
/// "Dodaj virtuelnu karticu" s "+".
class _NoCards extends StatelessWidget {
  const _NoCards({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ScreenStateLayout(
      icon: CustomPaint(
        foregroundPainter: DashedBorder(color: context.torvinColors.subdued),
        child: Container(
          width: AppConstants.noCardsWidth,
          height: AppConstants.noCardsHeight,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppConstants.radiusCard),
          ),
          child: Icon(LucideIcons.creditCard, size: AppConstants.noCardsIconSize, color: scheme.primary),
        ),
      ),
      iconGap: AppConstants.noCardsTitleGap,
      title: 'Nemate nijednu karticu',
      messageGap: AppConstants.spacingMD,
      message: 'Otvorite virtuelnu karticu za plaćanja i primanje novca. Možete imati do $maxOpenCards kartica.',
      bottomInset: AppConstants.screenStateBottomInset,
      action: FilledButton.icon(
        onPressed: onAdd,
        icon: const Icon(LucideIcons.plus),
        label: const Text('Dodaj virtuelnu karticu'),
      ),
    );
  }
}

/// "2 kartice · ukupno 1.560,71 BAM + 906,50 EUR". Zbir se piše samo kad su sve kartice učitane, a zatvorene,
/// izgubljene, ukradene i istekle u njega ne ulaze.
class _Summary extends StatelessWidget {
  const _Summary({required this.page});

  static const _gone = {
    CardStatusCodes.closed,
    CardStatusCodes.lost,
    CardStatusCodes.stolen,
    CardStatusCodes.expired,
  };

  final PagedList<CardResponse> page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cents = <String, int>{};
    for (final card in page.items.where((card) => !_gone.contains(card.cardStatusCode))) {
      final balance = (card.balance * 100).round();
      cents.update(card.currencyCode, (sum) => sum + balance, ifAbsent: () => balance);
    }
    final total = [for (final MapEntry(:key, :value) in cents.entries) '${MoneyFormatter.centsText(value)} $key'];

    return Text.rich(
      TextSpan(
        text: CardsScreen.countLabel(page.totalCount),
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
        children: [
          if (page.items.length == page.totalCount && total.isNotEmpty)
            TextSpan(
              text: ' · ukupno ${total.join(' + ')}',
              style: TextStyle(fontWeight: FontWeight.w400, color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

/// Segmenti za najčešće statuse i čipovi za status, valutu i tip. Segment i čip statusa dijele istu vrijednost.
/// Dok šifarnici stižu (ili ako ne stignu) lista radi i bez filtera.
class _CardFilters extends ConsumerWidget {
  const _CardFilters({required this.filter, required this.onChanged});

  final CardFilter filter;
  final ValueChanged<CardFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statuses = ref.watch(cardStatusesProvider);
    final loadedStatuses = statuses.value ?? const <CardStatusResponse>[];
    final typesState = ref.watch(cardTypesProvider);
    final currenciesState = ref.watch(currenciesProvider);
    final types = typesState.value ?? const <CardTypeResponse>[];
    final currencies = currenciesState.value ?? const <CurrencyResponse>[];
    final failed = [statuses, typesState, currenciesState].where((state) => state.hasError).firstOrNull;
    int? idOf(String code) => loadedStatuses.where((s) => s.code == code).firstOrNull?.id;

    Future<void> open({bool status = false, bool currency = false, bool type = false}) async {
      final single = [status, currency, type].where((shown) => shown).length == 1;
      final chosen = await showFilterSheet<CardFilter>(
        context,
        title: !single ? 'Filteri' : (status ? 'Status' : (currency ? 'Valuta' : 'Tip')),
        initial: filter,
        cleared: (
          statusId: status ? null : filter.statusId,
          typeId: type ? null : filter.typeId,
          currencyId: currency ? null : filter.currencyId,
        ),
        builder: (_, value, change) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppConstants.filterSheetGap,
          children: [
            if (status)
              FilterPills<int?>(
                title: single ? null : 'Status',
                options: [('Svi', null), for (final s in loadedStatuses) (s.name, s.id)],
                selected: value.statusId,
                onSelected: (id) => change((statusId: id, typeId: value.typeId, currencyId: value.currencyId)),
              ),
            if (currency)
              FilterPills<int?>(
                title: single ? null : 'Valuta',
                options: [('Sve', null), for (final c in currencies) (c.code, c.id)],
                selected: value.currencyId,
                onSelected: (id) => change((statusId: value.statusId, typeId: value.typeId, currencyId: id)),
              ),
            if (type)
              FilterPills<int?>(
                title: single ? null : 'Tip',
                options: [('Svi', null), for (final t in types) (t.name, t.id)],
                selected: value.typeId,
                onSelected: (id) => change((statusId: value.statusId, typeId: id, currencyId: value.currencyId)),
              ),
          ],
        ),
      );
      if (chosen != null && context.mounted) {
        onChanged(chosen);
      }
    }

    void setStatus(int? id) => onChanged((statusId: id, typeId: filter.typeId, currencyId: filter.currencyId));
    final count = [filter.statusId, filter.typeId, filter.currencyId].nonNulls.length;
    final activeId = idOf(CardStatusCodes.active);
    final blockedId = idOf(CardStatusCodes.blocked);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppConstants.spacingMD,
      children: [
        TorvinSegmented<int?>(
          options: [
            ('Sve', null),
            if (activeId != null) ('Aktivne', activeId),
            if (blockedId != null) ('Blokirane', blockedId),
          ],
          selected: filter.statusId,
          onSelected: setStatus,
        ),
        TorvinFilterRow(
          children: [
            TorvinFilterButton(count: count, onPressed: () => open(status: true, currency: true, type: true)),
            TorvinFilterChip(
              label: 'Status',
              value: loadedStatuses.where((s) => s.id == filter.statusId).firstOrNull?.name,
              icon: LucideIcons.activity,
              onPressed: () => open(status: true),
              onClear: () => setStatus(null),
            ),
            TorvinFilterChip(
              label: 'Valuta',
              value: currencies.where((c) => c.id == filter.currencyId).firstOrNull?.code,
              icon: LucideIcons.coins,
              onPressed: () => open(currency: true),
              onClear: () => onChanged((statusId: filter.statusId, typeId: filter.typeId, currencyId: null)),
            ),
            TorvinFilterChip(
              label: 'Tip',
              value: types.where((t) => t.id == filter.typeId).firstOrNull?.name,
              icon: LucideIcons.creditCard,
              onPressed: () => open(type: true),
              onClear: () => onChanged((statusId: filter.statusId, typeId: null, currencyId: filter.currencyId)),
            ),
          ],
        ),
        // Bez šifarnika filter nema šta ponuditi, pa ekran kaže zašto
        if (failed != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
            child: InfoNote('Filteri se nisu učitali. ${ApiException.messageOf(failed.error!)}'),
          ),
      ],
    );
  }
}
