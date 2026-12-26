import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../data/reversal_detail_response.dart';

/// Potvrda odobravanja (upute §6): sažetak korektivne transakcije, koja vraća iznos s kartice primaoca originala na
/// karticu podnosioca. Greška servera (npr. primalac nema dovoljno sredstava) stoji u dijalogu, kao u 2f.
Future<DecisionOutcome> showApproveReversalDialog(
  BuildContext context, {
  required ReversalRequestDetailResponse detail,
  required Future<void> Function() onApprove,
}) => showDecisionDialog(context, (outcome) => _ApproveDialog(detail: detail, onApprove: onApprove, outcome: outcome));

/// Odbijanje uvijek ima obrazloženje (upute §7.2), jer ga podnosilac dobija u obavijesti i na emailu. Greška
/// klijenta i servera stoji ispod polja.
Future<DecisionOutcome> showRejectReversalDialog(
  BuildContext context, {
  required ReversalRequestDetailResponse detail,
  required Future<void> Function(String reason) onReject,
}) => showDecisionDialog(context, (outcome) => _RejectDialog(detail: detail, onReject: onReject, outcome: outcome));

String _amount(ReversalRequestDetailResponse detail) =>
    MoneyFormatter.format(detail.request.amount, currency: detail.request.currencyCode);

class _ApproveDialog extends StatefulWidget {
  const _ApproveDialog({required this.detail, required this.onApprove, required this.outcome});

  final ReversalRequestDetailResponse detail;
  final Future<void> Function() onApprove;
  final DecisionTracker outcome;

  @override
  State<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends State<_ApproveDialog> with ApiFormState, DecisionState {
  @override
  DecisionTracker get outcome => widget.outcome;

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
          final failure? => DialogServerError(title: 'Odobravanje nije uspjelo.', message: failure.message),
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
  final DecisionTracker outcome;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> with ApiFormState, DecisionState {
  final _reason = TextEditingController();

  @override
  DecisionTracker get outcome => widget.outcome;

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
              DialogServerError(title: 'Odbijanje nije uspjelo.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}
