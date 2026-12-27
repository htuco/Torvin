import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../data/user_response.dart';

/// Blokiranje uvijek ima razlog (2f), jer ostaje u audit tragu i korisnik ga dobija na emailu. Greška polja stoji
/// ispod polja, a greška servera u kutiji ispod njega.
Future<DecisionOutcome> showBlockUserDialog(
  BuildContext context, {
  required UserResponse user,
  required Future<void> Function(String reason) onBlock,
}) => showDecisionDialog(context, (outcome) => _BlockDialog(user: user, onBlock: onBlock, outcome: outcome));

/// Potvrda aktivacije (upute §6). Kartice blokirane uz račun ostaju blokirane, a vraćaju se pojedinačno.
Future<DecisionOutcome> showActivateUserDialog(
  BuildContext context, {
  required UserResponse user,
  required Future<void> Function() onActivate,
}) => showDecisionDialog(context, (outcome) => _ActivateDialog(user: user, onActivate: onActivate, outcome: outcome));

class _BlockDialog extends StatefulWidget {
  const _BlockDialog({required this.user, required this.onBlock, required this.outcome});

  final UserResponse user;
  final Future<void> Function(String reason) onBlock;
  final DecisionTracker outcome;

  @override
  State<_BlockDialog> createState() => _BlockDialogState();
}

class _BlockDialogState extends State<_BlockDialog> with ApiFormState, DecisionState {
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
    return TorvinDialog(
      icon: LucideIcons.ban,
      destructive: true,
      title: 'Blokirati korisnika ${widget.user.fullName}?',
      message:
          'Blokiraju se aktivne kartice i one koje je korisnik sam blokirao, a trajni nalozi se pauziraju. '
          'Korisnik dobija email s razlogom.',
      confirmLabel: confirmLabel('Blokiraj'),
      confirmIcon: confirmIcon,
      onConfirm: () => decide(() => widget.onBlock(_reason.text.trim())),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorvinTextField(
              controller: _reason,
              label: 'Razlog (obavezno)',
              hint: 'npr. Sumnja na neovlašteni pristup',
              helper: 'Od ${Validators.rejectionReasonMinLength} do ${Validators.rejectionReasonMaxLength} znakova.',
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              validator: Validators.rejectionReason,
              forceErrorText: serverError('reason'),
              onChanged: clearServerError,
            ),
            if (failure case final failure?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              DialogServerError(title: 'Blokiranje nije uspjelo.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActivateDialog extends StatefulWidget {
  const _ActivateDialog({required this.user, required this.onActivate, required this.outcome});

  final UserResponse user;
  final Future<void> Function() onActivate;
  final DecisionTracker outcome;

  @override
  State<_ActivateDialog> createState() => _ActivateDialogState();
}

class _ActivateDialogState extends State<_ActivateDialog> with ApiFormState, DecisionState {
  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  Widget build(BuildContext context) {
    // Aktivacija nema polja, a forma je tu zbog zajedničkog toka slanja; ispod poruke je samo greška servera
    return Form(
      key: formKey,
      child: TorvinDialog(
        icon: LucideIcons.userCheck,
        title: 'Aktivirati korisnika ${widget.user.fullName}?',
        message: 'Korisnik se ponovo može prijaviti. Kartice ostaju blokirane, a vraćaju se pojedinačno.',
        confirmLabel: confirmLabel('Aktiviraj'),
        confirmIcon: confirmIcon,
        onConfirm: () => decide(widget.onActivate),
        busy: busy,
        child: switch (failure) {
          final failure? => DialogServerError(title: 'Aktivacija nije uspjela.', message: failure.message),
          null => null,
        },
      ),
    );
  }
}
