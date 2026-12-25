import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/details_panel.dart';
import 'virtual_card_view.dart';

/// Snop kartica (dizajn v3 §4): prva je cijela na dnu, a svaka iza nje viri 72 iznad nje. U snopu su otvorene
/// kartice, primarna naprijed, a zatvorene, prijavljene i istekle su samo u listi ispod (osim kad drugih nema).
class CardWallet extends StatelessWidget {
  const CardWallet({super.key, required this.cards, required this.onOpen});

  static const int maxCards = 5;

  final List<CardResponse> cards;
  final ValueChanged<CardResponse> onOpen;

  static const _gone = {
    CardStatusCodes.closed,
    CardStatusCodes.lost,
    CardStatusCodes.stolen,
    CardStatusCodes.expired,
  };

  List<CardResponse> get _front {
    final open = cards.where((card) => !_gone.contains(card.cardStatusCode)).toList();
    final shown = open.isEmpty ? cards : [...open.where((c) => c.isDefault), ...open.where((c) => !c.isDefault)];
    return shown.take(maxCards).toList();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = math.min(constraints.maxWidth, AppConstants.cardFaceMaxWidth) / TorvinCard.aspectRatio;
        // Zadnja u listi se crta prva i najviše
        final stack = _front.reversed.toList();
        return SizedBox(
          height: height + AppConstants.walletStep * math.max(0, stack.length - 1),
          child: Stack(
            children: [
              for (final (index, card) in stack.indexed)
                Positioned(
                  top: AppConstants.walletStep * index,
                  left: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () => onOpen(card),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppConstants.cardFaceMaxWidth),
                        child: DecoratedBox(
                          // Sjena prema gore odvaja karticu od one iza nje
                          decoration: const BoxDecoration(
                            borderRadius: BorderRadius.all(Radius.circular(AppConstants.cardFaceRadius)),
                            boxShadow: [AppConstants.walletShadow],
                          ),
                          child: VirtualCardView.face(card),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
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
