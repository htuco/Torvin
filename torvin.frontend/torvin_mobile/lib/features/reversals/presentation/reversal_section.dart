import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/details_panel.dart';
import '../data/reversal_providers.dart';
import '../data/reversals_repository.dart';
import 'reversal_request_sheet.dart';

/// Poništenje u detaljima moje poslane transakcije (prenos ili plaćen zahtjev za novac). Bez zahtjeva nudi
/// "Zatraži poništenje" dok traje rok, a postojeći zahtjev pokazuje status i, dok čeka, "Otkaži zahtjev". Pravila
/// zna server (`ReversalRequestService`), a sekcija ih ponavlja samo da onemogući dugme uz razlog (upute §6).
class ReversalSection extends ConsumerStatefulWidget {
  const ReversalSection({super.key, required this.transaction});

  final TransactionResponse transaction;

  /// Isto kao `ReversalRequestService.MaxAgeDays` na backendu.
  static const int maxAgeDays = 30;

  /// Isto kao `ReversalRequestService.TooOld`, `NotReversible` i `AlreadyRequested` na backendu.
  static const String tooOldMessage = 'Poništenje se može tražiti najviše 30 dana od transakcije.';
  static const String notReversibleMessage = 'Poništiti se može samo uspješan prenos ili plaćen zahtjev za novac.';
  static const String alreadyRequestedMessage = 'Za ovu transakciju već postoji zahtjev za poništenje.';

  /// Poništiti se može samo ono što sam poslao drugom korisniku: prenos ili plaćanje zahtjeva za novac.
  static bool appliesTo(TransactionResponse transaction) =>
      transaction.direction == TransactionDirection.sent &&
      (transaction.transactionTypeCode == TransactionTypeCodes.transfer ||
          transaction.transactionTypeCode == TransactionTypeCodes.moneyRequest);

  @override
  ConsumerState<ReversalSection> createState() => _ReversalSectionState();
}

class _ReversalSectionState extends ConsumerState<ReversalSection> {
  bool _busy = false;

  TransactionResponse get _transaction => widget.transaction;

  ReversalsRepository get _repository => ref.read(reversalsRepositoryProvider);

  DateTime get _deadline => _transaction.createdAt.add(const Duration(days: ReversalSection.maxAgeDays));

  /// Poslije slanja ili otkazivanja sekcija se osvježi, i kad server odbije, jer je zahtjev možda već promijenjen.
  void _refresh() => ref.invalidate(reversalForTransactionProvider(_transaction.id));

  Future<void> _request() async {
    final sent = await showReversalRequestSheet(
      context,
      transaction: _transaction,
      onSubmit: (reason) => _repository.create(_transaction.id, reason: reason),
    );
    if (!mounted) {
      return;
    }
    _refresh();
    if (sent) {
      showTorvinSnackBar(context, 'Zahtjev za poništenje je poslan.');
    }
  }

  Future<void> _cancel(ReversalRequestResponse reversal) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.circleX,
      destructive: true,
      title: 'Otkazati zahtjev za poništenje?',
      message: 'Administrator ga više neće razmatrati. Novi zahtjev možete poslati dok traje rok za poništenje.',
      confirmLabel: 'Otkaži zahtjev',
    );
    if (!confirmed || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      await _repository.cancel(reversal.id);
      if (mounted) {
        showTorvinSnackBar(context, 'Zahtjev za poništenje je otkazan.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message);
      }
    } finally {
      if (mounted) {
        _refresh();
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reversal = ref.watch(reversalForTransactionProvider(_transaction.id));
    return reversal.when(
      loading: () => const SkeletonBlock(),
      // Bez stanja zahtjeva se ne zna smije li se tražiti novi, pa se dugme ne nudi
      error: (error, _) =>
          ErrorState(title: 'Poništenje se nije učitalo', message: ApiException.messageOf(error), onRetry: _refresh),
      data: (reversal) =>
          reversal == null || reversal.status == ReversalRequestStatus.cancelled ? _requestAction() : _status(reversal),
    );
  }

  Widget _requestAction() {
    final scheme = Theme.of(context).colorScheme;
    final tooOld = !DateTime.now().toUtc().isBefore(_deadline);
    final reason = !_transaction.isCompleted
        ? ReversalSection.notReversibleMessage
        : (tooOld ? ReversalSection.tooOldMessage : null);
    final button = OutlinedButton.icon(
      // Dostupno dugme je obrubljeno primarnom bojom (1p), a onemogućeno ostaje sivo iz teme
      style: reason == null
          ? OutlinedButton.styleFrom(
              foregroundColor: scheme.primary,
              side: BorderSide(color: scheme.primary),
              overlayColor: Colors.transparent,
            )
          : null,
      onPressed: reason == null ? _request : null,
      icon: const Icon(LucideIcons.rotateCcw, size: AppConstants.iconSize),
      label: const Text('Zatraži poništenje'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: reason == null
          ? [
              InfoNote.plain(
                'Poništenje možete zatražiti do ${DateFormatter.dateTimeComma(_deadline)}. '
                'Zahtjev pregleda administrator.',
                icon: LucideIcons.clock,
              ),
              const SizedBox(height: AppConstants.spacingMD),
              button,
            ]
          : [button, const SizedBox(height: AppConstants.spacingSM), InfoNote(reason)],
    );
  }

  Widget _status(ReversalRequestResponse reversal) {
    final decision = reversal.decisionReason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Zahtjev za poništenje'),
        const SizedBox(height: AppConstants.spacingRow),
        DetailsPanel(
          children: [
            DetailsRow(
              icon: LucideIcons.rotateCcw,
              label: 'Status',
              value: StatusChip(label: reversal.status.label, tone: reversal.status.tone),
            ),
            DetailsRow.text(
              icon: LucideIcons.calendarClock,
              label: 'Poslan',
              text: DateFormatter.dateTimeComma(reversal.createdAt),
            ),
            DetailsRow.text(icon: LucideIcons.messageSquare, label: 'Razlog', text: reversal.reason),
            if (decision != null)
              DetailsRow.text(icon: LucideIcons.circleX, label: 'Obrazloženje odluke', text: decision),
          ],
        ),
        if (reversal.status == ReversalRequestStatus.pending) ...[
          const SizedBox(height: AppConstants.spacingSM),
          // Tekstualno dugme 44 ispod panela, kao "Otkaži zahtjev" zahtjeva za novac
          TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _busy ? null : () => _cancel(reversal),
            icon: const Icon(LucideIcons.x, size: AppConstants.iconSize),
            label: const Text('Otkaži zahtjev'),
          ),
        ],
        // Server ne prima novi zahtjev dok postoji neotkazan, pa i poslije odbijenog (upute §6: zašto akcije nema)
        if (reversal.status == ReversalRequestStatus.rejected) ...[
          const SizedBox(height: AppConstants.spacingSM),
          const InfoNote(ReversalSection.alreadyRequestedMessage),
        ],
      ],
    );
  }
}

/// Naziv i ton statusa zahtjeva za poništenje. API šalje samo kod statusa (enum).
extension on ReversalRequestStatus {
  String get label => switch (this) {
    ReversalRequestStatus.pending => 'Na čekanju',
    ReversalRequestStatus.approved => 'Odobren',
    ReversalRequestStatus.rejected => 'Odbijen',
    ReversalRequestStatus.cancelled => 'Otkazan',
  };

  /// Čeka odluku je upozorenje, odobren (novac vraćen) uspjeh, odbijen greška, a otkazan neutralan.
  StatusTone get tone => switch (this) {
    ReversalRequestStatus.pending => StatusTone.warning,
    ReversalRequestStatus.approved => StatusTone.success,
    ReversalRequestStatus.rejected => StatusTone.error,
    ReversalRequestStatus.cancelled => StatusTone.neutral,
  };
}
