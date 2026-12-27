import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/details_panel.dart';
import 'card_opening.dart';
import 'virtual_card_view.dart';

/// Snop kartica (dizajn v3 §4): prva je cijela na dnu, a svaka iza nje viri 72 iznad nje. U snopu su otvorene
/// kartice, primarna naprijed, a zatvorene, prijavljene i istekle su samo u listi ispod (osim kad drugih nema).
/// Raširen ([expanded]) pokazuje cijele kartice, a povlačenje liste nadolje ([pull]) ih razmiče.
class CardWallet extends StatefulWidget {
  const CardWallet({
    super.key,
    required this.cards,
    required this.onOpen,
    required this.pull,
    this.expanded = false,
    this.openedId,
  });

  static const int maxCards = 5;

  final List<CardResponse> cards;
  final ValueChanged<CardResponse> onOpen;

  /// Koliko je lista povučena ispod svog vrha.
  final ValueListenable<double> pull;
  final bool expanded;

  /// Kartica koja leti na detalje. Ostale skliznu dolje, a njeno mjesto stoji, da se vrati pravo na njega.
  final int? openedId;

  static const _gone = {
    CardStatusCodes.closed,
    CardStatusCodes.lost,
    CardStatusCodes.stolen,
    CardStatusCodes.expired,
  };

  /// Kartice snopa, prednja prva.
  static List<CardResponse> front(List<CardResponse> cards) {
    final open = cards.where((card) => !_gone.contains(card.cardStatusCode)).toList();
    final shown = open.isEmpty ? cards : [...open.where((c) => c.isDefault), ...open.where((c) => !c.isDefault)];
    return shown.take(maxCards).toList();
  }

  static double cardHeight(double maxWidth) =>
      math.min(maxWidth, AppConstants.cardFaceMaxWidth) / TorvinCard.aspectRatio;

  /// Koliko viri kartica snopa dok se ekran otvara: uz isključeno kretanje odmah 72.
  static double openingStep(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? AppConstants.walletStep : AppConstants.walletClosedStep;

  @override
  State<CardWallet> createState() => _CardWalletState();
}

/// Ostaje živ i kad lista skrola daleko, da se pri povratku ne širi ponovo.
class _CardWalletState extends State<CardWallet> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Zadnja u listi se crta prva i najviše
    final stack = CardWallet.front(widget.cards).reversed.toList();
    final faces = [for (final (index, card) in stack.indexed) (card.id, _face(card, covered: index < stack.length - 1))];
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = CardWallet.cardHeight(constraints.maxWidth);
        final spread = height + AppConstants.spacingMD;
        return TweenAnimationBuilder<double>(
          tween: Tween(
            begin: CardWallet.openingStep(context),
            end: widget.expanded ? spread : AppConstants.walletStep,
          ),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppConstants.walletSpreadDuration,
          curve: Curves.easeOutCubic,
          builder: (context, base, _) => ValueListenableBuilder<double>(
            valueListenable: widget.pull,
            builder: (context, pull, _) {
              // Razmak ne pređe raširen snop, koliko god se povuče
              final step = math.max(base, math.min(spread, base + pull * AppConstants.walletPullFactor));
              return SizedBox(
                height: height + step * math.max(0, stack.length - 1),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Uz ključ kartica zadrži svoj let i kad se redoslijed promijeni usred povratka
                    for (final (index, (id, face)) in faces.indexed)
                      Positioned(key: ValueKey(id), top: step * index, left: 0, right: 0, child: face),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _face(CardResponse card, {required bool covered}) => SlideAway(
    active: widget.openedId != null && widget.openedId != card.id,
    child: GestureDetector(
      onTap: () => widget.onOpen(card),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppConstants.cardFaceMaxWidth),
          child: CardHero(
            card: card,
            place: CardPlace.wallet,
            child: DecoratedBox(
              // Sjena prema gore odvaja karticu od one iza nje
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(AppConstants.cardFaceRadius)),
                boxShadow: [AppConstants.walletShadow],
              ),
              child: VirtualCardView.face(card, digitsOnTop: covered && !widget.expanded),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Snop i stanja koji se učitavaju, u obliku dvije kartice.
class CardWalletSkeleton extends StatelessWidget {
  const CardWalletSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(
          height: AppConstants.secondaryActionHeight,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBlock(
              width: AppConstants.walletSummarySkeletonWidth,
              height: AppConstants.skeletonLineHeight,
              radius: AppConstants.radiusGrid,
            ),
          ),
        ),
        const SizedBox(height: AppConstants.spacingSM),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(constraints.maxWidth, AppConstants.cardFaceMaxWidth);
            final height = CardWallet.cardHeight(constraints.maxWidth);
            final step = CardWallet.openingStep(context);
            Widget block({bool weak = false}) =>
                SkeletonBlock(width: width, height: height, radius: AppConstants.cardFaceRadius, weak: weak);
            return SizedBox(
              height: height + step,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [block(weak: true), Positioned(top: step, child: block())],
              ),
            );
          },
        ),
        const SizedBox(height: AppConstants.spacingMD),
        const DetailsPanel.list(children: [_BalanceRowSkeleton(index: 0), _BalanceRowSkeleton(index: 1)]),
      ],
    );
  }
}

class _BalanceRowSkeleton extends StatelessWidget {
  const _BalanceRowSkeleton({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
    child: SizedBox(height: AppConstants.balanceRowHeight, child: SkeletonRow(index: index)),
  );
}

/// Stanja ispod snopa: mala kartica, naziv i broj, status i stanje s valutom ispod.
class CardBalances extends StatelessWidget {
  const CardBalances({super.key, required this.cards, required this.onOpen});

  final List<CardResponse> cards;
  final ValueChanged<CardResponse> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DetailsPanel.list(
      children: [
        for (final card in cards)
          InkWell(
            onTap: () => onOpen(card),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.spacingMD,
                vertical: AppConstants.spacingRow,
              ),
              child: Row(
                spacing: AppConstants.spacingRow,
                children: [
                  TorvinMiniCard(
                    skin: CardAppearance.skin(card.cardTypeId),
                    blocked: CardAppearance.isLocked(card.cardStatusCode),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppConstants.sidebarItemGap,
                      children: [
                        Text(card.label, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
                        StatusChip(label: card.cardStatusName, tone: CardAppearance.tone(card.cardStatusCode)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        MoneyFormatter.centsText((card.balance * 100).round()),
                        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(card.currencyCode, style: FieldNote.captionStyle(theme)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
