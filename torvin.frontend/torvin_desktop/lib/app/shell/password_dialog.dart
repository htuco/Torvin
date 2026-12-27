import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../shared/decision_dialog.dart';

/// Promjena vlastite lozinke admina. Server vrati novi token, pa admin ostaje prijavljen, a stare prijave prestaju važiti.
Future<void> showPasswordDialog(BuildContext context) async {
  final outcome = await showDecisionDialog(context, (outcome) => _PasswordDialog(outcome: outcome));
  if (outcome == DecisionOutcome.decided && context.mounted) {
    showTorvinSnackBar(context, 'Lozinka je promijenjena.');
  }
}

class _PasswordDialog extends ConsumerStatefulWidget {
  const _PasswordDialog({required this.outcome});

  final DecisionTracker outcome;

  @override
  ConsumerState<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends ConsumerState<_PasswordDialog> with ApiFormState, DecisionState {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TorvinDialog(
      icon: LucideIcons.keyRound,
      title: 'Promjena lozinke',
      message: 'Ovdje ostajete prijavljeni, a na svim ostalim uređajima se morate ponovo prijaviti.',
      confirmLabel: confirmLabel('Promijeni lozinku'),
      confirmIcon: confirmIcon,
      onConfirm: () => decide(
        () => ref
            .read(authControllerProvider.notifier)
            .changePassword(currentPassword: _current.text, newPassword: _next.text, confirmPassword: _confirm.text),
      ),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PasswordChangeFields(
              current: _current,
              next: _next,
              confirm: _confirm,
              serverError: serverError,
              onChanged: clearServerError,
            ),
            if (failure case final failure?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              DialogServerError(title: 'Lozinka nije promijenjena.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}
