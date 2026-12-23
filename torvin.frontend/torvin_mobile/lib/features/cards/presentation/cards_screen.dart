import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/dashed_border.dart';
import '../../../app/widgets/filter_chips.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/tab_header.dart';
import '../data/card_providers.dart';
import 'virtual_card_view.dart';

/// Lista mojih kartica (1f) s filterom po statusu, praznim stanjem (1i) i greškom (1j). Tab nema `AppBar`, nego
/// zaglavlje 28/36 u sadržaju, kao Početna.
class CardsScreen extends ConsumerStatefulWidget {
  const CardsScreen({super.key});

  /// "1 virtuelna kartica", "3 virtuelne kartice", "5 virtuelnih kartica" (i 11–14 virtuelnih kartica), kao 1f.
  @visibleForTesting
  static String countLabel(int count) {
    final lastTwo = count % 100;
    final last = count % 10;
    if (last == 1 && lastTwo != 11) {
      return '$count virtuelna kartica';
    }
    final few = last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14);
    return '$count ${few ? 'virtuelne kartice' : 'virtuelnih kartica'}';
  }

  @override
  ConsumerState<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends ConsumerState<CardsScreen> {
  /// ID statusa iz filtera, a `null` je "Sve".
  int? _statusId;

  void _addCard() => context.push(AppRoutes.newCard);

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(cardListProvider(_statusId));
    // Dok broj otvorenih kartica nije poznat, dugme je dostupno, a granicu i dalje čuva server
    final limitReached = (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;
    // Bez ijedne kartice (1i) i kod greške (1j) zaglavlje je samo naslov, kao u dizajnu: "Dodaj" je u samom stanju, a
    // filter nema šta da filtrira. Greška ostaje i dok traje "Pokušaj ponovo", pa i zaglavlje ostaje isto
    final controls = switch (cards) {
      AsyncError() => false,
      AsyncData(:final value) when value.items.isEmpty && _statusId == null => false,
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
              action: controls ? _NewCardButton(onPressed: limitReached ? null : _addCard) : null,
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
              _StatusFilter(selected: _statusId, onSelected: (id) => setState(() => _statusId = id)),
              const SizedBox(height: AppConstants.spacingMD),
            ],
            Expanded(
              child: cards.when(
                // Sive kartice veličine kartice iz paketa
                loading: () => const SkeletonList(
                  rows: 0,
                  blocks: AppConstants.skeletonCards,
                  blockWidth: AppConstants.carouselCardWidth,
                  blockHeight: AppConstants.packageCardHeight,
                  gap: AppConstants.spacingMD,
                  padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
                ),
                error: (error, _) => _state(
                  ErrorState.screen(
                    title: 'Kartice se nisu učitale',
                    message: ApiException.messageOf(error),
                    onRetry: () => ref.invalidate(cardListProvider(_statusId)),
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
    if (_statusId != null) {
      return EmptyState.screen(
        icon: LucideIcons.searchX,
        title: 'Nema kartica s ovim statusom',
        message: 'Izaberite drugi status ili prikažite sve kartice.',
        actionLabel: 'Prikaži sve',
        actionStyle: EmptyStateAction.outlined,
        onAction: () => setState(() => _statusId = null),
        bottomInset: AppConstants.screenStateBottomInset,
      );
    }

    return _NoCards(onAdd: _addCard);
  }

  Widget _list(PagedList<CardResponse> page) {
    final theme = Theme.of(context);

    return LoadMoreListener(
      onLoadMore: () => ref.read(cardListProvider(_statusId).notifier).loadMore(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          0,
          AppConstants.spacingLG,
          AppConstants.spacingLG,
        ).withBottomInset(context),
        children: [
          Text(
            CardsScreen.countLabel(page.totalCount),
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          for (final card in page.items) ...[
            const SizedBox(height: AppConstants.spacingMD),
            InkWell(
              onTap: () => context.push(AppRoutes.cardDetails(card.id)),
              borderRadius: BorderRadius.circular(AppConstants.radiusCard),
              child: VirtualCardView(card: card, showName: true),
            ),
          ],
          PagedListFooter(
            page: page,
            title: 'Ostale kartice se nisu učitale',
            onRetry: () => ref.read(cardListProvider(_statusId).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}

/// "Nova" (1f): visina 40, padding 14, plus 18 i razmak 6, tint primarne. Kad je granica kartica dostignuta, dugme je
/// onemogućeno (muted s ivicom), a razlog stoji ispod zaglavlja.
class _NewCardButton extends StatelessWidget {
  const _NewCardButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, AppConstants.compactButtonHeight)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: AppConstants.compactButtonPadding)),
        // Bez dodirne površine 48, da zaglavlje bude visoko koliko dugme (40), kao u 1f
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        // Dugme 40 ima tekst 14 (1f), a tema daje 15 samo dugmetu 48
        textStyle: WidgetStatePropertyAll(theme.textTheme.labelLarge),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? scheme.surfaceContainerHigh : scheme.primaryContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? scheme.onSurfaceVariant : scheme.onPrimaryContainer,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? BorderSide(color: scheme.outline) : BorderSide.none,
        ),
      ),
      // Razmak ikone je 6 (1f), a dugme s ikonom iz Fluttera ima 8
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.plus, size: AppConstants.buttonIconSize),
          SizedBox(width: AppConstants.chipGap),
          Text('Nova'),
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

/// Čipovi "Sve" i statusi iz baze. Dok statusi stižu (ili ako ne stignu) stoji samo "Sve", a lista radi i
/// bez filtera.
class _StatusFilter extends ConsumerWidget {
  const _StatusFilter({required this.selected, required this.onSelected});

  final int? selected;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statuses = ref.watch(cardStatusesProvider);
    final loaded = statuses.value ?? const <CardStatusResponse>[];
    final chips = FilterChips<int?>(
      options: [('Sve', null), for (final status in loaded) (status.name, status.id)],
      selected: selected,
      onSelected: onSelected,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
    );
    if (!statuses.hasError) {
      return chips;
    }

    // Bez statusa filter nudi samo "Sve", pa ekran kaže zašto
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chips,
        Padding(
          padding: const EdgeInsets.fromLTRB(AppConstants.spacingLG, AppConstants.spacingSM, AppConstants.spacingLG, 0),
          child: InfoNote('Statusi za filter se nisu učitali. ${ApiException.messageOf(statuses.error!)}'),
        ),
      ],
    );
  }
}
