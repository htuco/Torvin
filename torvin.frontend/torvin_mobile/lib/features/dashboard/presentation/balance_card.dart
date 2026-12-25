import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../data/dashboard_providers.dart';

/// Kartica ukupnog balansa (1b): zbir po valuti, a prvi red je valuta podrazumijevane kartice. Oko sakriva iznose
/// na cijeloj Početnoj. Bez ijedne kartice pokazuje 0,00 i poziv da se doda kartica (1d).
class BalanceCard extends ConsumerWidget {
  const BalanceCard({super.key, required this.balances});

  final List<CurrencyBalanceResponse> balances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gradient = context.torvinColors.balanceGradient;
    final darkPage = Theme.of(context).brightness == Brightness.dark;
    // Tooltip oka je u bojama stranice (kao svaki tooltip), a ne tamne teme kartice
    final pageTooltip = TooltipTheme.of(context);
    final hidden = ref.watch(amountsHiddenProvider);

    // Kartica je tamna u obje teme, pa tekst na njoj ide kroz tamnu temu (iste boje kao 1b)
    return Theme(
      data: AppTheme.darkTheme,
      child: Builder(builder: (context) {
        final theme = Theme.of(context);
        final secondary = theme.colorScheme.onSurfaceVariant;
        return AspectRatio(
          aspectRatio: AppConstants.homeSlideRatio,
          child: Container(
            padding: const EdgeInsets.all(AppConstants.spacingLG),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppConstants.radiusCard),
              // Svjetlija boja gore lijevo, tamnija dolje desno, kao 1b
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: gradient.reversed.toList(),
                stops: const [0, AppConstants.balanceGradientEndStop],
                transform: const GradientRotation(AppConstants.balanceGradientAngle),
              ),
              // Na tamnoj pozadini kartica dobija ivicu, da se odvoji od stranice (1b tamna)
              border: darkPage ? Border.all(color: theme.colorScheme.outline) : null,
            ),
            // Uz više valuta ili veliki font sadržaj se smanji, a kartica ne raste preko omjera
            child: LayoutBuilder(
              builder: (context, constraints) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Ukupan balans',
                              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, color: secondary),
                            ),
                          ),
                          // Oko je veliko kao u 1b (18), bez Materialove dodirne površine 48 koja bi povisila karticu
                          if (balances.isNotEmpty)
                            TooltipTheme(
                              data: pageTooltip,
                              child: IconButton(
                                tooltip: hidden ? 'Prikaži iznose' : 'Sakrij iznose',
                                onPressed: () => ref.read(amountsHiddenProvider.notifier).toggle(),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                                icon: Icon(
                                  hidden ? LucideIcons.eyeOff : LucideIcons.eye,
                                  size: AppConstants.iconSize,
                                  color: secondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppConstants.spacingXS),
                      if (balances.isEmpty) ...[
                        MoneyText(0, style: theme.textTheme.displaySmall, currencySize: AppConstants.balanceCurrencySize),
                        const SizedBox(height: AppConstants.spacingXS),
                        Text('Dodajte karticu da biste primali i slali novac.', style: theme.textTheme.bodySmall),
                      ] else ...[
                        MoneyText(
                          balances.first.total,
                          currency: balances.first.currencyCode,
                          hidden: hidden,
                          style: theme.textTheme.displaySmall,
                          currencySize: AppConstants.balanceCurrencySize,
                        ),
                        for (final balance in balances.skip(1)) ...[
                          const SizedBox(height: AppConstants.spacingXS),
                          MoneyText(balance.total, currency: balance.currencyCode, hidden: hidden),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
