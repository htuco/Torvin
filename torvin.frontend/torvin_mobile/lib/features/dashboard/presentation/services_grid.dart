import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../money_requests/data/money_request_providers.dart';
import '../../standing_orders/data/standing_order_providers.dart';
import '../../standing_orders/presentation/active_orders_label.dart';

/// Pločica mreže "Usluge": modul koji nema svoj tab. Podnaslov je tekst ili stanje broja (zahtjevi na čekanju).
typedef _Service = ({String label, Widget subtitle, IconData icon, String route});

/// Mreža "Usluge" 2×2 na dnu Početne (v3 §3). Ima samo module koji rade. "Zahtjevi za novac" i "Trajni nalozi"
/// su prvi i pokazuju broj, redom kao 1b.
class ServicesGrid extends ConsumerWidget {
  const ServicesGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingReceivedCountProvider);
    final activeOrders = ref.watch(activeStandingOrderCountProvider);
    final today = DateTime.now();
    final services = <_Service>[
      (
        label: 'Zahtjevi za novac',
        subtitle: _Count(pending, (count) => '$count na čekanju'),
        icon: LucideIcons.handCoins,
        route: AppRoutes.moneyRequests,
      ),
      (
        label: 'Trajni nalozi',
        subtitle: _Count(activeOrders, activeOrdersLabel),
        icon: LucideIcons.repeat,
        route: AppRoutes.standingOrders,
      ),
      (
        label: 'PDF izvod',
        subtitle: Text(DateFormatter.monthYear(today.year, today.month)),
        icon: LucideIcons.fileText,
        route: AppRoutes.statement,
      ),
      (
        label: 'Omiljeni primaoci',
        subtitle: const Text('Brzo slanje'),
        icon: LucideIcons.star,
        route: AppRoutes.favorites,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Usluge'),
        const SizedBox(height: AppConstants.cardSectionTitleGap),
        for (var i = 0; i < services.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppConstants.spacingRow),
          // Pločice su iste visine i kad se naziv prelomi
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppConstants.spacingRow,
              children: [
                Expanded(child: _ServiceTile(service: services[i])),
                Expanded(child: _ServiceTile(service: services[i + 1])),
              ],
            ),
          ),
        ],
        if (pending.hasError) ...[
          const SizedBox(height: AppConstants.spacingSM),
          InfoNote('Broj zahtjeva na čekanju se nije učitao. ${ApiException.messageOf(pending.error!)}'),
        ],
        if (activeOrders.hasError) ...[
          const SizedBox(height: AppConstants.spacingSM),
          InfoNote('Broj aktivnih naloga se nije učitao. ${ApiException.messageOf(activeOrders.error!)}'),
        ],
      ],
    );
  }
}

/// "2 na čekanju", "3 aktivna" (1b). Dok se broj učitava, kratka linija skeletona u visini teksta; greška je napomena
/// ispod mreže.
class _Count extends StatelessWidget {
  const _Count(this.count, this.label);

  final AsyncValue<int> count;
  final String Function(int count) label;

  @override
  Widget build(BuildContext context) {
    final value = count.value;
    if (value != null) {
      return Text(label(value));
    }
    if (count.hasError) {
      return const Text('Broj nije učitan');
    }
    final style = DefaultTextStyle.of(context).style;
    return SizedBox(
      height: style.fontSize! * (style.height ?? 1),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: AppConstants.skeletonRowWidths.first.$2,
          child: const SkeletonBlock(height: AppConstants.skeletonSubLineHeight),
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service});

  final _Service service;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Sjena kartice iz DS-a (Card iz teme je bez sjene, a dijeli ga i desktop)
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(AppConstants.radiusCard)),
        boxShadow: [AppConstants.cardShadow],
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(service.route),
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.servicePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: AppConstants.serviceIconBox,
                  height: AppConstants.serviceIconBox,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
                  ),
                  child: Icon(service.icon, size: AppConstants.listIconSize, color: scheme.primary),
                ),
                const SizedBox(height: AppConstants.serviceIconGap),
                Text(service.label, style: theme.textTheme.titleSmall),
                DefaultTextStyle.merge(style: FieldNote.captionStyle(theme), child: service.subtitle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
