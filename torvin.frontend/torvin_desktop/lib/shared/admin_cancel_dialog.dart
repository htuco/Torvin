import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'decision_dialog.dart';
import 'details_panel.dart';

/// Otkazivanje tuđeg zapisa (zahtjev za novac, trajni nalog) i deaktivacija administratora uvijek imaju razlog, koji vide
/// oni kojih se tiče. Isti oblik kao blokiranje korisnika (2f): greška polja stoji ispod polja, a greška servera u kutiji ispod njega.
Future<DecisionOutcome> showAdminCancelDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Future<void> Function(String reason) onCancel,
  String hint = 'npr. Prijava prevare',
  String errorTitle = 'Otkazivanje nije uspjelo.',
}) => showDecisionDialog(
  context,
  (outcome) => _AdminCancelDialog(
    title: title,
    message: message,
    label: confirmLabel,
    onCancel: onCancel,
    hint: hint,
    errorTitle: errorTitle,
    outcome: outcome,
  ),
);

class _AdminCancelDialog extends StatefulWidget {
  const _AdminCancelDialog({
    required this.title,
    required this.message,
    required this.label,
    required this.onCancel,
    required this.hint,
    required this.errorTitle,
    required this.outcome,
  });

  final String title;
  final String message;
  final String label;
  final Future<void> Function(String reason) onCancel;
  final String hint;
  final String errorTitle;
  final DecisionTracker outcome;

  @override
  State<_AdminCancelDialog> createState() => _AdminCancelDialogState();
}

class _AdminCancelDialogState extends State<_AdminCancelDialog> with ApiFormState, DecisionState {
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
      title: widget.title,
      message: widget.message,
      confirmLabel: confirmLabel(widget.label),
      confirmIcon: confirmIcon,
      onConfirm: () => decide(() => widget.onCancel(_reason.text.trim())),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorvinTextField(
              controller: _reason,
              label: 'Razlog (obavezno)',
              hint: widget.hint,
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
              DialogServerError(title: widget.errorTitle, message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dugme za otkazivanje na dnu panela: obrub i tekst u boji greške, kao "Blokiraj" u 2d. Kad otkazivanje nije moguće,
/// onemogućeno je, a `disabledReason` stoji u tooltipu.
class AdminCancelButton extends StatelessWidget {
  const AdminCancelButton({super.key, required this.label, required this.onPressed, this.disabledReason});

  final String label;
  final VoidCallback onPressed;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reason = disabledReason;
    final button = OutlinedButton.icon(
      style: reason == null
          ? PanelLinks.pairStyle.merge(
              OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                overlayColor: Colors.transparent,
                side: BorderSide(color: scheme.error),
              ),
            )
          : PanelLinks.pairStyle,
      onPressed: reason == null ? onPressed : null,
      icon: const Icon(LucideIcons.ban, size: AppConstants.detailsActionIconSize),
      label: Text(label),
    );
    return reason == null ? button : Tooltip(message: reason, child: button);
  }
}
