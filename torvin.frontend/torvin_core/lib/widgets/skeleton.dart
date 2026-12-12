import 'package:flutter/material.dart';

import '../theme/app_constants.dart';

/// Labela za čitač ekrana dok se sadržaj učitava.
const String _loadingLabel = 'Učitavanje';

/// Skeleton učitavanja (DS "Učitavanje", 1s): sive površine u obliku sadržaja koji stiže, u punim bojama, bez
/// animacije i providnosti. Jača nijansa je ivica teme (`outline`), a slabija muted (`surfaceContainerHigh`), u obje
/// teme kao u dizajnu.
class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.radius, this.width, this.weak = false});

  final double height;
  final double radius;
  final double? width;
  final bool weak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: weak ? scheme.surfaceContainerHigh : scheme.outline,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Blok sadržaja koji se učitava (npr. balans ili kartica): visina 88 iz DS-a ili visina tog sadržaja.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, this.height = AppConstants.skeletonBlockHeight, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) => _Bar(height: height, width: width, radius: AppConstants.radiusCard);
}

/// Red liste koji se učitava: kvadrat ikone, dvije linije teksta i iznos desno. `index` smjenjuje širine iz DS-a, da
/// redovi ne izgledaju isto.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key, this.index = 0});

  final int index;

  @override
  Widget build(BuildContext context) {
    const widths = AppConstants.skeletonRowWidths;
    final (title, subtitle, amount) = widths[index % widths.length];

    return Row(
      children: [
        const _Bar(width: AppConstants.listIconBox, height: AppConstants.listIconBox, radius: AppConstants.radiusControl),
        const SizedBox(width: AppConstants.spacingRow),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: title,
                child: const _Bar(height: AppConstants.skeletonLineHeight, radius: AppConstants.radiusGrid),
              ),
              const SizedBox(height: AppConstants.skeletonLineGap),
              FractionallySizedBox(
                widthFactor: subtitle,
                child: const _Bar(
                  height: AppConstants.skeletonSubLineHeight,
                  radius: AppConstants.skeletonSubLineRadius,
                  weak: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppConstants.spacingRow),
        _Bar(width: amount, height: AppConstants.skeletonLineHeight, radius: AppConstants.radiusGrid),
      ],
    );
  }
}

/// Lista koja se učitava: blokovi iznad (npr. balans ili kartice) i redovi, s razmakom 12. Ne skrola, pa se na niskom
/// ekranu odreže, a ne prelije. Čitač ekrana čuje "Učitavanje".
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.rows = AppConstants.skeletonListRows,
    this.blocks = 0,
    this.blockHeight = AppConstants.skeletonBlockHeight,
    this.blockWidth,
    this.gap = AppConstants.spacingRow,
    this.padding = EdgeInsets.zero,
  });

  final int rows;
  final int blocks;
  final double blockHeight;

  /// Širina bloka (npr. kartica 300), a bez nje blok ide preko cijele širine.
  final double? blockWidth;

  /// Razmak između blokova i redova: 12 (DS), a između kartica 16 (1f).
  final double gap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _loadingLabel,
      container: true,
      child: ExcludeSemantics(
        child: ListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          children: [
            for (var i = 0; i < blocks + rows; i++) ...[
              if (i > 0) SizedBox(height: gap),
              if (i < blocks)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SkeletonBlock(height: blockHeight, width: blockWidth),
                )
              else
                SkeletonRow(index: i - blocks),
            ],
          ],
        ),
      ),
    );
  }
}

/// Sljedeća stranica liste koja se učitava (1s): kartica sa sjenom i dva reda.
class SkeletonPanel extends StatelessWidget {
  const SkeletonPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: _loadingLabel,
      container: true,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppConstants.radiusCard),
            border: Border.all(color: scheme.outline),
            boxShadow: const [AppConstants.cardShadow],
          ),
          child: const Column(
            children: [SkeletonRow(), SizedBox(height: AppConstants.spacingRow), SkeletonRow(index: 1)],
          ),
        ),
      ),
    );
  }
}
