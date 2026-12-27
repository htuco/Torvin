import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Prenos iznosa s aktivne kartice na moju drugu karticu, u istom obliku kao uplata na cilj štednje: iznos, izbor
/// kartice i potvrda u jednom dijalogu. Sam šalje kroz `onTransfer` i zatvara se tek kad server prihvati, pa greška
/// iznosa ili kartice stoji ispod svog polja. Vraća poruku uspjeha, a `null` kad korisnik odustane.
Future<String?> showOwnTransferDialog(
  BuildContext context, {
  required CardResponse card,
  required List<CardResponse> targets,
  required Future<void> Function(int toCardId, int amountCents) onTransfer,
}) => showTorvinDialog<String>(
  context,
  builder: (_) => _OwnTransferDialog(card: card, targets: targets, onTransfer: onTransfer),
);

class _OwnTransferDialog extends StatefulWidget {
  const _OwnTransferDialog({required this.card, required this.targets, required this.onTransfer});

  final CardResponse card;
  final List<CardResponse> targets;
  final Future<void> Function(int toCardId, int amountCents) onTransfer;

  @override
  State<_OwnTransferDialog> createState() => _OwnTransferDialogState();
}

class _OwnTransferDialogState extends State<_OwnTransferDialog> with ApiFormState {
  final _amount = TextEditingController();
  late CardResponse _target = widget.targets.first;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _confirm() => submit(() async {
    final cents = MoneyFormatter.parseCents(_amount.text)!;
    await widget.onTransfer(_target.id, cents);
    if (mounted) {
      final amount = MoneyFormatter.format(MoneyFormatter.fromCents(cents), currency: widget.card.currencyCode);
      Navigator.of(context).pop('Prebačeno $amount na karticu ${_target.maskedNumber}.');
    }
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = widget.card;

    return TorvinDialog(
      icon: LucideIcons.arrowLeftRight,
      title: 'Prebaci na drugu karticu',
      message:
          'Novac prelazi s kartice ${card.maskedNumber} na vašu drugu karticu. '
          'Dostupno ${MoneyFormatter.format(card.balance, currency: card.currencyCode)}.',
      confirmLabel: 'Prebaci',
      onConfirm: _confirm,
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AmountField(
              controller: _amount,
              label: 'Iznos',
              currency: card.currencyCode,
              forceErrorText: serverError('amount'),
              onChanged: (_) => clearServerError('amount'),
              validator: Validators.combine([
                Validators.required('Iznos je obavezan.'),
                Validators.amount,
                Validators.amountAtMost(
                  (card.balance * 100).round(),
                  Validators.insufficientFundsMessage(card.last4Digits),
                ),
              ]),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            Text('Na karticu', style: FieldNote.labelStyle(theme)),
            RadioGroup<int>(
              groupValue: _target.id,
              onChanged: (id) {
                clearServerError('toCardId');
                setState(() => _target = widget.targets.firstWhere((target) => target.id == id));
              },
              child: Column(
                children: [
                  for (final target in widget.targets)
                    RadioListTile<int>(
                      value: target.id,
                      // Red kartice kao u biraču kartice (1k): naziv 14/20/600, "Dostupno" 12/16
                      title: Text(target.label, style: theme.textTheme.titleSmall),
                      subtitle: Text(
                        'Dostupno ${MoneyFormatter.format(target.balance, currency: target.currencyCode)}',
                        style: FieldNote.captionStyle(theme),
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
            FieldNote(error: serverError('toCardId')),
            if (apiError != null) ...[const SizedBox(height: AppConstants.spacingSM), FormErrorText(apiError?.message)],
          ],
        ),
      ),
    );
  }
}
