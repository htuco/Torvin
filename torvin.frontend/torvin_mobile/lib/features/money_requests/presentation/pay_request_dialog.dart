import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Potvrda plaćanja i izbor kartice u jednom dijalogu, kao prebacivanje balansa (16b): dijalog već pokazuje iznos,
/// podnosioca i kartice. Kartice su moje aktivne u valuti zahtjeva, podrazumijevana je izabrana kad je među njima.
/// Dijalog sam plaća kroz `onPay` i zatvara se tek kad server prihvati, da greška kartice (npr. nedovoljno
/// sredstava) stoji ispod izbora kartice (upute §4). Vraća ID kartice s koje je plaćeno, a `null` kad korisnik odustane.
Future<int?> showPayRequestDialog(
  BuildContext context, {
  required String amount,
  required String requester,
  required List<CardResponse> cards,
  required Future<void> Function(int cardId) onPay,
}) => showTorvinDialog<int>(
  context,
  builder: (_) => _PayRequestDialog(amount: amount, requester: requester, cards: cards, onPay: onPay),
);

class _PayRequestDialog extends StatefulWidget {
  const _PayRequestDialog({required this.amount, required this.requester, required this.cards, required this.onPay});

  final String amount;
  final String requester;
  final List<CardResponse> cards;
  final Future<void> Function(int cardId) onPay;

  @override
  State<_PayRequestDialog> createState() => _PayRequestDialogState();
}

class _PayRequestDialogState extends State<_PayRequestDialog> with ApiFormState {
  late int _cardId = (widget.cards.where((card) => card.isDefault).firstOrNull ?? widget.cards.first).id;

  void _confirm() => submit(() async {
    final cardId = _cardId;
    await widget.onPay(cardId);
    if (mounted) {
      Navigator.of(context).pop(cardId);
    }
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TorvinDialog(
      icon: LucideIcons.handCoins,
      title: 'Platiti ${widget.amount}?',
      message: 'Novac odmah prelazi na karticu podnosioca. Podnosilac: ${widget.requester}.',
      confirmLabel: 'Plati',
      onConfirm: _confirm,
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Sa kartice', style: FieldNote.labelStyle(theme)),
            RadioGroup<int>(
              groupValue: _cardId,
              onChanged: (id) {
                clearServerError('');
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
            FieldNote(error: serverError('fromCardId')),
            if (apiError != null) ...[const SizedBox(height: AppConstants.spacingSM), FormErrorText(apiError?.message)],
          ],
        ),
      ),
    );
  }
}
