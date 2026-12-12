import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../data/reversal_detail_response.dart';
import '../data/reversal_providers.dart';
import 'reversal_decision_dialogs.dart';

/// Detalji odabranog zahtjeva desno od tabele (po uzoru na panel korisnika u 2d): zahtjev i razlog podnosioca,
/// originalna transakcija s obje strane i odluka. O zahtjevu na čekanju se ovdje odlučuje.
class ReversalDetailsPanel extends ConsumerWidget {
  const ReversalDetailsPanel({super.key, required this.id, required this.onClose});

  final int id;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(reversalDetailProvider(id));

    return switch (detail) {
      AsyncData(:final value) => _PanelCard(
        child: SingleChildScrollView(
          child: _Details(detail: value, onClose: onClose),
        ),
      ),
      AsyncError(:final error) => _PanelCard(
        child: ErrorState(
          title: 'Detalji nisu učitani',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(reversalDetailProvider(id)),
        ),
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }
}

/// Kartica panela kao u 2d: zaobljenje 20, ivica i sjena. Sadržaj je unutar ivice i odsječen po zaobljenju (kao
/// `overflow:hidden`), pa skrolovan tekst ne prelazi preko ivice kartice.
class _PanelCard extends StatelessWidget {
  const _PanelCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.borderWidthThin),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard - AppConstants.borderWidthThin),
          child: child,
        ),
      ),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.detail, required this.onClose});

  final ReversalRequestDetailResponse detail;
  final VoidCallback onClose;

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(reversalDetailProvider(detail.request.id).notifier);
    final outcome = await showApproveReversalDialog(context, detail: detail, onApprove: notifier.approve);
    if (context.mounted) {
      _finish(context, notifier, outcome, 'Poništenje $_amount je odobreno. Podnosilac: $_requester.');
    }
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(reversalDetailProvider(detail.request.id).notifier);
    final outcome = await showRejectReversalDialog(context, detail: detail, onReject: notifier.reject);
    if (context.mounted) {
      _finish(context, notifier, outcome, 'Zahtjev za $_amount je odbijen. Podnosilac: $_requester.');
    }
  }

  String get _amount => MoneyFormatter.format(detail.request.amount, currency: detail.request.currencyCode);

  String get _requester => '${detail.request.requestedByFirstName} ${detail.request.requestedByLastName}';

  void _finish(BuildContext context, ReversalDetail notifier, DecisionOutcome outcome, String success) {
    switch (outcome) {
      case DecisionOutcome.decided:
        showTorvinSnackBar(context, success);
      case DecisionOutcome.failed:
        notifier.reload();
      case DecisionOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final request = detail.request;
    final transaction = detail.originalTransaction;
    final pending = request.status == ReversalRequestStatus.pending;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppConstants.detailsPanelPadding),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: AppConstants.detailsPanelIconSize,
                    height: AppConstants.detailsPanelIconSize,
                    decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                    child: Icon(LucideIcons.rotateCcw, size: AppConstants.iconSize, color: scheme.primary),
                  ),
                  const SizedBox(width: AppConstants.detailsPanelIconGap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Zahtjev za poništenje', style: theme.textTheme.titleLarge),
                        const SizedBox(height: AppConstants.spacingXS),
                        StatusChip(label: request.status.label, tone: request.status.tone),
                      ],
                    ),
                  ),
                  _CloseButton(onPressed: onClose),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              _InfoGrid(
                items: [
                  _Info('Podnosilac', '${request.requestedByFirstName} ${request.requestedByLastName}'),
                  _Info('Podnesen', DateFormatter.dateTimeComma(request.createdAt)),
                  _Info('Iznos', MoneyFormatter.format(request.amount, currency: request.currencyCode), strong: true),
                  _Info('Referenca', request.transactionReferenceNumber),
                  _Info('Razlog korisnika', request.reason, wide: true),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              // Odlučen ili otkazan zahtjev ima onemogućene akcije s objašnjenjem (upute §6)
              _ActionsNote(
                message: switch (request.status) {
                  ReversalRequestStatus.pending => null,
                  ReversalRequestStatus.cancelled => 'Podnosilac je otkazao zahtjev.',
                  _ => 'O zahtjevu je već odlučeno.',
                },
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: pending ? () => _approve(context, ref) : null,
                        icon: const Icon(LucideIcons.check, size: AppConstants.detailsActionIconSize),
                        label: const Text('Odobri'),
                      ),
                    ),
                    const SizedBox(width: AppConstants.spacingSM),
                    Expanded(
                      child: OutlinedButton.icon(
                        // Obrub i tekst u boji greške ("Blokiraj" u 2d), bez providnog sloja kao sva dugmad teme
                        style: OutlinedButton.styleFrom(foregroundColor: scheme.error, overlayColor: Colors.transparent)
                            .copyWith(
                              side: WidgetStateProperty.resolveWith(
                                (states) => BorderSide(
                                  color: states.contains(WidgetState.disabled) ? scheme.outline : scheme.error,
                                ),
                              ),
                            ),
                        onPressed: pending ? () => _reject(context, ref) : null,
                        icon: const Icon(LucideIcons.x, size: AppConstants.detailsActionIconSize),
                        label: const Text('Odbij'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _Section(
          title: 'Originalna transakcija',
          items: [
            _Info('Pošiljalac', transaction.sender),
            _Info('Primalac', transaction.receiver),
            _Info('Vrsta', transaction.transactionTypeName),
            _Info('Status', transaction.transactionStatusName),
            _Info('Datum', DateFormatter.dateTimeComma(transaction.createdAt)),
            _Info('Iznos', MoneyFormatter.format(transaction.amount, currency: transaction.currencyCode)),
            if (transaction.note case final note?) _Info('Napomena', note, wide: true),
          ],
        ),
        if (!pending) _DecisionSection(detail: detail),
      ],
    );
  }
}

/// Objašnjenje onemogućenih akcija u tooltipu; bez njega akcije su dostupne.
class _ActionsNote extends StatelessWidget {
  const _ActionsNote({required this.message, required this.child});

  final String? message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return message == null ? child : Tooltip(message: message, child: child);
  }
}

/// Odluka administratora ili otkazivanje podnosioca, ispod originalne transakcije.
class _DecisionSection extends StatelessWidget {
  const _DecisionSection({required this.detail});

  final ReversalRequestDetailResponse detail;

  @override
  Widget build(BuildContext context) {
    final request = detail.request;
    final decidedAt = request.decidedAt;

    return _Section(
      // Uvijek slijedi sekciju originalne transakcije
      first: false,
      title: request.status == ReversalRequestStatus.cancelled ? 'Otkazivanje' : 'Odluka',
      items: [
        _Info(
          request.status == ReversalRequestStatus.cancelled ? 'Otkazao' : 'Odlučio',
          detail.decidedBy ?? 'Podnosilac',
        ),
        if (decidedAt != null) _Info('Datum', DateFormatter.dateTimeComma(decidedAt)),
        if (detail.correctiveTransactionReferenceNumber case final reference?)
          _Info('Korektivna transakcija', reference, wide: true),
        if (request.decisionReason case final reason?) _Info('Obrazloženje', reason, wide: true),
      ],
    );
  }
}

/// Sekcija ispod zaglavlja panela: naslov 13/16 600 kao "Posljednje transakcije" u 2d, 8 do mreže podataka.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.items, this.first = true});

  final String title;
  final List<_Info> items;

  /// Prva sekcija je 16 od zaglavlja. Sljedeća nema gornji padding: prethodna završava s 12 + 4, pa je između
  /// njih 16, kao u 2d.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.detailsPanelPadding,
        first ? AppConstants.spacingMD : 0,
        AppConstants.detailsPanelPadding,
        AppConstants.spacingXS,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              height: AppConstants.detailsSectionTitleLineHeight / theme.textTheme.bodySmall!.fontSize!,
            ),
          ),
          const SizedBox(height: AppConstants.spacingSM),
          _InfoGrid(items: items),
          const SizedBox(height: AppConstants.spacingRow),
        ],
      ),
    );
  }
}

class _Info {
  const _Info(this.label, this.value, {this.wide = false, this.strong = false});

  final String label;
  final String value;

  /// Preko obje kolone (razlog, napomena).
  final bool wide;

  /// Iznos: 14/600 kao "Ukupan balans" u 2d.
  final bool strong;
}

/// Mreža dvije kolone iz 2d: labela 13/18 sekundarna iznad vrijednosti 13/18 500, razmak 12 između redova i 16
/// između kolona. Široka stavka zauzima cijeli red.
class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.items});

  final List<_Info> items;

  @override
  Widget build(BuildContext context) {
    final rows = <List<_Info>>[];
    for (final item in items) {
      if (item.wide || rows.isEmpty || rows.last.length == 2 || rows.last.first.wide) {
        rows.add([item]);
      } else {
        rows.last.add(item);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const SizedBox(height: AppConstants.spacingRow),
          if (row.first.wide)
            _InfoCell(info: row.first)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _InfoCell(info: row.first)),
                const SizedBox(width: AppConstants.detailsGridColumnGap),
                Expanded(child: row.length == 2 ? _InfoCell(info: row.last) : const SizedBox.shrink()),
              ],
            ),
        ],
      ],
    );
  }
}

class _InfoCell extends StatelessWidget {
  const _InfoCell({required this.info});

  final _Info info;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodySmall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(info.label, style: text?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text(info.value, style: info.strong ? theme.textTheme.titleSmall : text?.copyWith(fontWeight: FontWeight.w500)),
      ],
    );
  }
}

/// X zatvara panel: kućica 36 s ivicom i zaobljenjem 12, ikona 18 (2d).
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return IconButton(
      tooltip: 'Zatvori detalje',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppConstants.detailsPanelCloseSize),
        minimumSize: const Size.square(AppConstants.detailsPanelCloseSize),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
          side: BorderSide(color: scheme.outline),
        ),
      ),
      icon: Icon(LucideIcons.x, size: AppConstants.iconSize, color: scheme.onSurface),
    );
  }
}
