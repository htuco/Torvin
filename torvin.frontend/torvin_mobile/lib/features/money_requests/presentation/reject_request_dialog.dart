import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Odbijanje zahtjeva uvijek ima razlog (upute §7.2), jer ga podnosilac vidi u notifikaciji i detaljima. Dijalog sam
/// šalje razlog kroz `onReject` i zatvara se tek kad server prihvati, da greška servera stoji ispod polja (upute §4).
/// Vraća `true` kad je zahtjev odbijen, a `false` kad korisnik odustane.
Future<bool> showRejectRequestDialog(
  BuildContext context, {
  required String amount,
  required String requester,
  required Future<void> Function(String reason) onReject,
}) async {
  final rejected = await showTorvinDialog<bool>(
    context,
    builder: (_) => _RejectRequestDialog(amount: amount, requester: requester, onReject: onReject),
  );
  return rejected ?? false;
}

class _RejectRequestDialog extends StatefulWidget {
  const _RejectRequestDialog({required this.amount, required this.requester, required this.onReject});

  final String amount;
  final String requester;
  final Future<void> Function(String reason) onReject;

  @override
  State<_RejectRequestDialog> createState() => _RejectRequestDialogState();
}

class _RejectRequestDialogState extends State<_RejectRequestDialog> with ApiFormState {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() => submit(() async {
    await widget.onReject(_reason.text.trim());
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  });

  @override
  Widget build(BuildContext context) {
    return TorvinDialog(
      icon: LucideIcons.circleX,
      destructive: true,
      title: 'Odbiti zahtjev za ${widget.amount}?',
      message: 'Podnosilac: ${widget.requester}. Razlog vidi u obavijesti i u detaljima zahtjeva.',
      confirmLabel: 'Odbij',
      onConfirm: _confirm,
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorvinTextField(
              controller: _reason,
              label: 'Razlog',
              hint: 'npr. Već sam platio gotovinom',
              helper: 'Od ${Validators.rejectionReasonMinLength} do ${Validators.rejectionReasonMaxLength} znakova.',
              textCapitalization: TextCapitalization.sentences,
              validator: Validators.rejectionReason,
              forceErrorText: serverError('reason'),
              onChanged: clearServerError,
            ),
            if (apiError != null) ...[const SizedBox(height: AppConstants.spacingSM), FormErrorText(apiError?.message)],
          ],
        ),
      ),
    );
  }
}
