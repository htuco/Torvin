import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../data/cards_repository.dart';
import 'receive_code_qr.dart';

/// Panel s kodom: traženi iznos, QR, a iza razdjelnika koliko još važi i "Novi kod". Bez [code] na mjestu koda stoji
/// skeleton, greška ili uputa da se ispravi iznos, pa se nikad ne vidi kod koji ne važi ili nosi drugi iznos.
class ReceiveCodePanel extends StatelessWidget {
  const ReceiveCodePanel({
    super.key,
    required this.code,
    required this.amount,
    required this.remaining,
    required this.refreshing,
    required this.invalidAmount,
    required this.error,
    required this.onRefresh,
    required this.onRetry,
  });

  final ReceiveCode? code;

  /// Iznos s valutom, ako ga ima.
  final String? amount;
  final ValueListenable<Duration> remaining;
  final bool refreshing;
  final bool invalidAmount;
  final String? error;
  final VoidCallback onRefresh;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final code = this.code;
    final error = this.error;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      padding: const EdgeInsets.only(top: AppConstants.spacingSM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (amount case final amount?) Center(child: _AmountBadge(amount: amount)),
          Center(
            child: switch (code) {
              final code? => _QrBox(
                child: Semantics(
                  image: true,
                  label: 'QR kod za primanje novca',
                  child: _Code(code.code),
                ),
              ),
              null when invalidAmount => const _QrMessage(
                child: EmptyState(
                  icon: LucideIcons.qrCode,
                  title: 'Kod čeka iznos',
                  message: 'Ispravite iznos ili ga obrišite.',
                ),
              ),
              null when error != null => _QrMessage(
                child: ErrorState(title: 'Kod se nije napravio', message: error, onRetry: onRetry),
              ),
              null => const _QrBox(
                child: SkeletonList(rows: 0, top: SkeletonBlock(height: AppConstants.qrSize)),
              ),
            },
          ),
          const SizedBox(height: AppConstants.spacingXS),
          Divider(color: scheme.surfaceContainerHigh),
          Padding(
            // Dugme uz 40 ima i dodirnu površinu 48, pa je vidljivo 12 iznad i ispod njega
            padding: const EdgeInsets.fromLTRB(
              AppConstants.qrPanelPadding,
              AppConstants.spacingSM,
              AppConstants.spacingRow,
              AppConstants.spacingSM,
            ),
            child: Row(
              spacing: AppConstants.spacingMD,
              children: [
                Expanded(
                  child: switch (code) {
                    final code? => _Countdown(remaining: remaining, validUntil: DateFormatter.time(code.expiresAt)),
                    null when invalidAmount || error != null => const SizedBox.shrink(),
                    null => const _CountdownSkeleton(),
                  },
                ),
                _NewCodeButton(onPressed: code == null || refreshing ? null : onRefresh),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Raspored modula se računa jednom po kodu, a ne u svakom kadru dok se tastatura otvara.
class _Code extends StatefulWidget {
  const _Code(this.code);

  final String code;

  @override
  State<_Code> createState() => _CodeState();
}

class _CodeState extends State<_Code> {
  late ReceiveCodePainter _painter = ReceiveCodePainter(widget.code);

  @override
  void didUpdateWidget(_Code oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code) {
      _painter = ReceiveCodePainter(widget.code);
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(AppConstants.qrSize), painter: _painter);
}

/// Bijela podloga koda i u tamnoj temi, jer skener čita tamne module na svijetlom. Rub je širok oko četiri modula.
class _QrBox extends StatelessWidget {
  const _QrBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: AppConstants.qrFrameSize,
    height: AppConstants.qrFrameSize,
    padding: const EdgeInsets.all(AppConstants.spacingMD),
    decoration: BoxDecoration(
      color: child is SkeletonList ? null : AppTheme.lightScheme().surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppConstants.radiusCard),
    ),
    child: child,
  );
}

/// Poruka na mjestu koda, bar iste visine, da se sadržaj ispod ne pomjera.
class _QrMessage extends StatelessWidget {
  const _QrMessage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: AppConstants.qrFrameSize),
    child: Center(heightFactor: 1, child: child),
  );
}

class _AmountBadge extends StatelessWidget {
  const _AmountBadge({required this.amount});

  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppConstants.spacingMD,
        AppConstants.spacingRow,
        AppConstants.spacingMD,
        AppConstants.spacingXS,
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingRow, vertical: AppConstants.receiveBadgePadding),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppConstants.radiusFull),
      ),
      child: Text.rich(
        TextSpan(
          text: 'Traži se ',
          style: TextStyle(color: scheme.onPrimaryContainer),
          children: [
            TextSpan(
              text: amount,
              style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSurface),
            ),
          ],
        ),
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }
}

/// "Važi još 14:32" i traka koja se skraćuje, u boji upozorenja zadnjeg minuta. Čitač ekrana čuje samo do kada kod
/// važi, a ne svaku sekundu.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.remaining, required this.validUntil});

  final ValueListenable<Duration> remaining;
  final String validUntil;

  static String _text(Duration left) {
    final seconds = (left.inMilliseconds / Duration.millisecondsPerSecond).ceil().clamp(0, receiveCodeLifetime.inSeconds);
    return '${'${seconds ~/ 60}'.padLeft(2, '0')}:${'${seconds % 60}'.padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      label: 'Kod važi do $validUntil',
      excludeSemantics: true,
      child: ValueListenableBuilder<Duration>(
        valueListenable: remaining,
        builder: (context, left, _) {
          final ending = left <= AppConstants.receiveCodeWarning;
          final share = (left.inMilliseconds / receiveCodeLifetime.inMilliseconds).clamp(0.0, 1.0);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppConstants.spacingSM,
            children: [
              Row(
                spacing: AppConstants.countdownIconGap,
                children: [
                  Icon(LucideIcons.clock, size: AppConstants.countdownIconSize, color: scheme.onSurfaceVariant),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: 'Važi još ',
                        style: TextStyle(color: context.torvinColors.neutralChip),
                        children: [
                          TextSpan(
                            text: _text(left),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ending ? context.torvinColors.warningText : scheme.onSurface,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              Container(
                height: AppConstants.countdownBarHeight,
                alignment: AlignmentDirectional.centerStart,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                ),
                child: FractionallySizedBox(
                  widthFactor: share,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: ending ? context.torvinColors.warningDot : scheme.primary,
                      borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                    ),
                    child: const SizedBox(height: AppConstants.countdownBarHeight),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CountdownSkeleton extends StatelessWidget {
  const _CountdownSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppConstants.spacingSM,
    children: [
      SkeletonBlock(
        width: AppConstants.countdownSkeletonWidth,
        height: AppConstants.skeletonLineHeight,
        radius: AppConstants.radiusGrid,
      ),
      SkeletonBlock(height: AppConstants.countdownBarHeight, radius: AppConstants.radiusGrid),
    ],
  );
}

class _NewCodeButton extends StatelessWidget {
  const _NewCodeButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, AppConstants.compactButtonHeight),
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingRow),
        backgroundColor: scheme.surfaceContainerHigh,
        disabledBackgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.onSurface,
        disabledForegroundColor: scheme.onSurfaceVariant,
        overlayColor: Colors.transparent,
        textStyle: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      onPressed: onPressed,
      icon: const Icon(LucideIcons.rotateCcw, size: AppConstants.countdownIconSize),
      label: const Text('Novi kod'),
    );
  }
}

/// Kartica na koju uplate stižu, s "Promijeni" kad ih ima više.
class ReceiveCardRow extends StatelessWidget {
  const ReceiveCardRow({super.key, required this.card, required this.onChange});

  final CardResponse? card;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final card = this.card;
    return Container(
      constraints: const BoxConstraints(minHeight: AppConstants.receiveCardRowHeight),
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingRow,
        AppConstants.spacingRow,
        AppConstants.spacingSM,
        AppConstants.spacingRow,
      ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
      ),
      child: card == null
          ? const SkeletonRow()
          : Row(
              spacing: AppConstants.spacingRow,
              children: [
                TorvinMiniCard(
                  skin: CardAppearance.skin(card.cardTypeId),
                  blocked: CardAppearance.isLocked(card.cardStatusCode),
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        // Na uskom ekranu se prelomi iza naziva, a tačke i cifre ostanu zajedno
                        card.label.replaceAll('•••• ', '••••\u00A0'),
                        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${card.cardTypeName} · uplate stižu u ${card.currencyCode}',
                        style: FieldNote.captionStyle(theme),
                      ),
                    ],
                  ),
                ),
                if (onChange != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppConstants.secondaryActionHeight),
                      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingSM),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: scheme.onPrimaryContainer,
                      overlayColor: Colors.transparent,
                      textStyle: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    onPressed: onChange,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppConstants.spacingXS,
                      children: [
                        Text('Promijeni'),
                        Icon(LucideIcons.chevronDown, size: AppConstants.countdownIconSize),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Izbor druge aktivne kartice. Vraća njen ID.
class ReceiveCardSheet extends StatelessWidget {
  const ReceiveCardSheet({super.key, required this.cards, required this.selectedId});

  final List<CardResponse> cards;
  final int selectedId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Kartica za primanje', style: theme.textTheme.titleLarge)),
            TorvinCloseButton(onPressed: () => Navigator.of(context).pop()),
          ],
        ),
        const SizedBox(height: AppConstants.spacingSM),
        for (final card in cards)
          Semantics(
            selected: card.id == selectedId,
            button: true,
            child: InkWell(
              onTap: () => Navigator.of(context).pop(card.id),
              borderRadius: BorderRadius.circular(AppConstants.radiusControl),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingRow),
                child: Row(
                  spacing: AppConstants.spacingRow,
                  children: [
                    TorvinMiniCard(skin: CardAppearance.skin(card.cardTypeId)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(card.label, style: theme.textTheme.titleSmall),
                          Text('${card.cardTypeName} · ${card.currencyCode}', style: FieldNote.captionStyle(theme)),
                        ],
                      ),
                    ),
                    if (card.id == selectedId)
                      Icon(LucideIcons.check, size: AppConstants.iconSize, color: theme.colorScheme.primary),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Brza suma ispod iznosa: četiri jednake pločice, izabrana je svijetlocrvena.
class QuickAmountTile extends StatelessWidget {
  const QuickAmountTile({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppConstants.radiusControl);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          height: AppConstants.filterChipHeight,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingXS),
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : scheme.surfaceContainerLowest,
            borderRadius: radius,
            border: Border.all(color: selected ? context.torvinColors.errorBorder : scheme.outline),
          ),
          // Uz veliki font se tekst smanji, da "100 BAM" ostane u jednom redu
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
