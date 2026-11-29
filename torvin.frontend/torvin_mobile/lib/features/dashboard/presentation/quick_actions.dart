import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../cards/data/card_providers.dart';

const String noActiveCardMessage = 'Slanje i QR za primanje traže aktivnu karticu.';

/// Brze akcije Početne (1b). Nedostupna akcija je siva, a razlog stoji ispod reda, kao pločice detalja kartice.
/// "Zatraži" dolazi sa zahtjevima za novac.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.cards});

  /// Otvorene kartice, podrazumijevana prva (redoslijed sa servera).
  final List<CardResponse> cards;

  @override
  Widget build(BuildContext context) {
    // Prva aktivna je podrazumijevana kad je aktivna, jer je server stavlja prvu. Bez nje nema ni slanja ni QR-a
    final activeCard = cards.where((card) => card.cardStatusCode == CardStatusCodes.active).firstOrNull;
    final canAddCard = cards.length < maxOpenCards;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _QuickAction(
                icon: LucideIcons.send,
                label: 'Pošalji',
                onTap: activeCard == null ? null : () => context.push(AppRoutes.newTransaction),
              ),
            ),
            Expanded(
              child: _QuickAction(
                icon: LucideIcons.creditCard,
                label: 'Dodaj karticu',
                onTap: canAddCard ? () => context.push(AppRoutes.newCard) : null,
              ),
            ),
            Expanded(
              child: _QuickAction(
                icon: LucideIcons.qrCode,
                label: 'QR',
                onTap: activeCard == null ? null : () => context.push(AppRoutes.receiveCode(activeCard.id)),
              ),
            ),
          ],
        ),
        if (!canAddCard) ...[const SizedBox(height: AppConstants.spacingSM), const InfoNote(tooManyCardsMessage)],
        if (activeCard == null) ...[
          const SizedBox(height: AppConstants.spacingSM),
          const InfoNote(noActiveCardMessage),
        ],
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = onTap != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppConstants.radiusCard),
      child: Column(
        children: [
          Container(
            width: AppConstants.quickActionSize,
            height: AppConstants.quickActionSize,
            decoration: BoxDecoration(
              color: enabled ? scheme.surfaceContainerLowest : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppConstants.radiusCard),
              border: Border.all(color: scheme.outline),
            ),
            child: Icon(
              icon,
              size: AppConstants.actionTileIconSize,
              color: enabled ? scheme.primary : context.torvinColors.subdued,
            ),
          ),
          const SizedBox(height: AppConstants.spacingSM),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(color: enabled ? scheme.onSurface : scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
