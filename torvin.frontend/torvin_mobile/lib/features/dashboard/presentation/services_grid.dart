import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';

/// Pločica mreže "Usluge": modul koji nema svoj tab.
typedef _Service = ({String label, String subtitle, IconData icon, String route});

/// Mreža "Usluge" na dnu Početne (1b), u dvije kolone. Ima samo module koji rade, a zahtjevi za novac, trajni
/// nalozi, AI asistent i PDF izvod dodaju svoju pločicu kad budu radili.
class ServicesGrid extends StatelessWidget {
  const ServicesGrid({super.key});

  static const List<_Service> _services = [
    (
      label: 'Omiljeni primaoci',
      subtitle: 'Brzo slanje sačuvanim kontaktima',
      icon: LucideIcons.star,
      route: AppRoutes.favorites,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Usluge'),
        const SizedBox(height: AppConstants.spacingRow),
        for (var i = 0; i < _services.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppConstants.spacingRow),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _ServiceTile(service: _services[i])),
              const SizedBox(width: AppConstants.spacingRow),
              // Neparan broj pločica: zadnja ostaje u svojoj koloni, a ne preko cijele širine
              Expanded(child: i + 1 < _services.length ? _ServiceTile(service: _services[i + 1]) : const SizedBox()),
            ],
          ),
        ],
      ],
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
            padding: const EdgeInsets.all(AppConstants.spacingMD),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: AppConstants.listIconBox,
                  height: AppConstants.listIconBox,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                  ),
                  child: Icon(service.icon, size: AppConstants.listIconSize, color: scheme.onPrimaryContainer),
                ),
                const SizedBox(height: AppConstants.spacingRow),
                Text(service.label, style: theme.textTheme.titleSmall),
                Text(
                  service.subtitle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w400,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
