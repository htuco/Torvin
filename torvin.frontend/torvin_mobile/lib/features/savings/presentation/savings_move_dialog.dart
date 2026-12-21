import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/amount_field.dart';

/// Uplata na cilj ili povlačenje s cilja u jednom dijalogu, kao plaćanje zahtjeva (21): izbor moje aktivne kartice u
/// valuti cilja i iznos. Dijalog je potvrda (upute §6), sam šalje kroz `onMove` i zatvara se tek kad server prihvati,
/// pa greška kartice (nedovoljno sredstava) ili iznosa (više nego na cilju) stoji ispod svog polja. Vraća `true`
/// poslije uspjeha.
Future<bool> showSavingsMoveDialog(
  BuildContext context, {
  required bool deposit,
  required String goalName,
  required String currency,
  required List<CardResponse> cards,
  required Future<void> Function(int cardId, int amountCents) onMove,
}) async =>
    await showTorvinDialog<bool>(
      context,
      builder: (_) =>
          _SavingsMoveDialog(deposit: deposit, goalName: goalName, currency: currency, cards: cards, onMove: onMove),
    ) ??
    false;

class _SavingsMoveDialog extends StatefulWidget {
  const _SavingsMoveDialog({
    required this.deposit,
    required this.goalName,
    required this.currency,
    required this.cards,
    required this.onMove,
  });

  final bool deposit;
  final String goalName;
  final String currency;
  final List<CardResponse> cards;
  final Future<void> Function(int cardId, int amountCents) onMove;

  @override
  State<_SavingsMoveDialog> createState() => _SavingsMoveDialogState();
}

class _SavingsMoveDialogState extends State<_SavingsMoveDialog> with ApiFormState {
  final _amount = TextEditingController();
  late int _cardId = (widget.cards.where((card) => card.isDefault).firstOrNull ?? widget.cards.first).id;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _confirm() => submit(() async {
    await widget.onMove(_cardId, MoneyFormatter.parseCents(_amount.text)!);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deposit = widget.deposit;

    return TorvinDialog(
      icon: deposit ? LucideIcons.piggyBank : LucideIcons.wallet,
      title: deposit ? 'Uplata na cilj' : 'Povlačenje s cilja',
      message: deposit
          ? 'Novac prelazi s kartice na cilj „${widget.goalName}” i ostaje vaš.'
          : 'Novac se vraća s cilja „${widget.goalName}” na karticu.',
      confirmLabel: deposit ? 'Uplati' : 'Povuci',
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
              currency: widget.currency,
              forceErrorText: serverError('amount'),
              onChanged: (_) => clearServerError('amount'),
              validator: Validators.combine([Validators.required('Iznos je obavezan.'), Validators.amount]),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            Text(deposit ? 'Sa kartice' : 'Na karticu', style: FieldNote.labelStyle(theme)),
            RadioGroup<int>(
              groupValue: _cardId,
              onChanged: (id) {
                clearServerError('cardId');
                setState(() => _cardId = id!);
              },
              child: Column(
                children: [
                  for (final card in widget.cards)
                    RadioListTile<int>(
                      value: card.id,
                      // Red kartice kao u biraču kartice (1k): naziv 14/20/600, "Dostupno" 12/16
                      title: Text(card.label, style: theme.textTheme.titleSmall),
                      subtitle: Text(
                        'Dostupno ${MoneyFormatter.format(card.balance, currency: card.currencyCode)}',
                        style: FieldNote.captionStyle(theme),
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
            FieldNote(error: serverError('cardId')),
            if (apiError != null) ...[const SizedBox(height: AppConstants.spacingSM), FormErrorText(apiError?.message)],
          ],
        ),
      ),
    );
  }
}
