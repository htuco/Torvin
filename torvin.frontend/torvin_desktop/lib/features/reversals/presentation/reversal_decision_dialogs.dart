import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../data/reversal_detail_response.dart';

/// Kako je završio dijalog odluke.
enum DecisionOutcome {
  /// Server je prihvatio odluku.
  decided,

  /// Administrator je odustao prije slanja.
  cancelled,

  /// Administrator je odustao poslije greške servera (npr. drugi administrator je već odlučio), pa podatke na ekranu
  /// treba ponovo učitati.
  failed,
}

/// Potvrda odobravanja (upute §6): sažetak korektivne transakcije, koja vraća iznos s kartice primaoca originala na
/// karticu podnosioca. Greška servera (npr. primalac nema dovoljno sredstava) stoji u dijalogu, kao u 2f.
Future<DecisionOutcome> showApproveReversalDialog(
  BuildContext context, {
  required ReversalRequestDetailResponse detail,
  required Future<void> Function() onApprove,
}) => _showDecisionDialog(context, (outcome) => _ApproveDialog(detail: detail, onApprove: onApprove, outcome: outcome));

/// Odbijanje uvijek ima obrazloženje (upute §7.2), jer ga podnosilac dobija u obavijesti i na emailu. Greška
/// klijenta i servera stoji ispod polja.
Future<DecisionOutcome> showRejectReversalDialog(
  BuildContext context, {
  required ReversalRequestDetailResponse detail,
  required Future<void> Function(String reason) onReject,
}) => _showDecisionDialog(context, (outcome) => _RejectDialog(detail: detail, onReject: onReject, outcome: outcome));

/// Dijalog upiše u `outcome` je li server odbio odluku, jer X i "Odustani" zatvaraju dijalog bez vrijednosti.
Future<DecisionOutcome> _showDecisionDialog(BuildContext context, Widget Function(_Outcome outcome) dialog) async {
  final outcome = _Outcome();
  final decided = await showTorvinDialog<bool>(context, builder: (_) => dialog(outcome));
  if (decided ?? false) {
    return DecisionOutcome.decided;
  }
  return outcome.failed ? DecisionOutcome.failed : DecisionOutcome.cancelled;
}

class _Outcome {
  bool failed = false;
}

String _amount(ReversalRequestDetailResponse detail) =>
    MoneyFormatter.format(detail.request.amount, currency: detail.request.currencyCode);

/// Zajednički tok oba dijaloga: slanje kroz `ApiFormState`, zatvaranje tek kad server prihvati odluku.
mixin _DecisionState<T extends StatefulWidget> on State<T>, ApiFormState<T> {
  _Outcome get outcome;

  /// Greška servera koja nije greška polja: stoji u kutiji (2f), a potvrda postaje "Pokušaj ponovo".
  ApiException? get failure {
    final error = apiError;
    return error == null || error.fieldErrors.isNotEmpty ? null : error;
  }

  String confirmLabel(String label) => failure == null ? label : 'Pokušaj ponovo';

  IconData? get confirmIcon => failure == null ? null : LucideIcons.rotateCcw;

  void decide(Future<void> Function() action) => submit(() async {
    try {
      await action();
    } on ApiException {
      outcome.failed = true;
      rethrow;
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  });
}

class _ApproveDialog extends StatefulWidget {
  const _ApproveDialog({required this.detail, required this.onApprove, required this.outcome});

  final ReversalRequestDetailResponse detail;
  final Future<void> Function() onApprove;
  final _Outcome outcome;

  @override
  State<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends State<_ApproveDialog> with ApiFormState, _DecisionState {
  @override
  _Outcome get outcome => widget.outcome;

  @override
  Widget build(BuildContext context) {
    final transaction = widget.detail.originalTransaction;
    final amount = _amount(widget.detail);

    // Odobravanje nema polja, a forma je tu zbog zajedničkog toka slanja; ispod poruke je samo greška servera
    return Form(
      key: formKey,
      child: TorvinDialog(
        icon: LucideIcons.rotateCcw,
        title: 'Odobriti poništenje $amount?',
        message:
            'Korektivna transakcija vraća $amount: ${transaction.receiver} → ${transaction.sender}. '
            'Originalna transakcija postaje poništena.',
        confirmLabel: confirmLabel('Odobri'),
        confirmIcon: confirmIcon,
        onConfirm: () => decide(widget.onApprove),
        busy: busy,
        child: switch (failure) {
          final failure? => _ServerError(title: 'Odobravanje nije uspjelo.', message: failure.message),
          null => null,
        },
      ),
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog({required this.detail, required this.onReject, required this.outcome});

  final ReversalRequestDetailResponse detail;
  final Future<void> Function(String reason) onReject;
  final _Outcome outcome;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> with ApiFormState, _DecisionState {
  final _reason = TextEditingController();

  @override
  _Outcome get outcome => widget.outcome;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.detail.request;

    return TorvinDialog(
      icon: LucideIcons.circleX,
      destructive: true,
      title: 'Odbiti zahtjev za ${_amount(widget.detail)}?',
      message:
          'Podnosilac: ${request.requestedByFirstName} ${request.requestedByLastName}. '
          'Obrazloženje dobija u obavijesti i na emailu.',
      confirmLabel: confirmLabel('Odbij'),
      confirmIcon: confirmIcon,
      onConfirm: () => decide(() => widget.onReject(_reason.text.trim())),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorvinTextField(
              controller: _reason,
              label: 'Obrazloženje',
              hint: 'npr. Primalac je potvrdio da je usluga isporučena',
              helper:
                  'Od ${Validators.reversalDecisionReasonMinLength} do '
                  '${Validators.reversalDecisionReasonMaxLength} znakova.',
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              validator: Validators.reversalDecisionReason,
              forceErrorText: serverError('reason'),
              onChanged: clearServerError,
            ),
            if (failure case final failure?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              _ServerError(title: 'Odbijanje nije uspjelo.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}

/// Greška servera u dijalogu kao u 2f: kutija u tintu greške s ivicom, ikona `circle-alert` 18 i tekst 13/18 s
/// podebljanim uvodom. Greška polja (npr. obrazloženje) stoji ispod polja, a ne ovdje.
class _ServerError extends StatelessWidget {
  const _ServerError({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;

    return Container(
      padding: AppConstants.dialogErrorPadding,
      decoration: BoxDecoration(
        color: colors.errorTint,
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        border: Border.all(color: colors.errorBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.circleAlert, size: AppConstants.iconSize, color: colors.errorText),
          const SizedBox(width: AppConstants.dialogErrorIconGap),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: message),
                ],
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
