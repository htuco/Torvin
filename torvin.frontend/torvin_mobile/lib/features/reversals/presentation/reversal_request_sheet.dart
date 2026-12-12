import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Zahtjev za poništenje (1q): obrazloženje 10–500 znakova koje pregleda administrator. Sheet sam šalje razlog kroz
/// `onSubmit` i zatvara se tek kad ga server primi, da greška servera stoji ispod polja (upute §4). Vraća `true` kad
/// je zahtjev poslan, a `false` kad korisnik odustane.
Future<bool> showReversalRequestSheet(
  BuildContext context, {
  required TransactionResponse transaction,
  required Future<void> Function(String reason) onSubmit,
}) async {
  final sent = await showTorvinSheet<bool>(
    context,
    builder: (_) => _ReversalRequestSheet(transaction: transaction, onSubmit: onSubmit),
  );
  return sent ?? false;
}

class _ReversalRequestSheet extends StatefulWidget {
  const _ReversalRequestSheet({required this.transaction, required this.onSubmit});

  final TransactionResponse transaction;
  final Future<void> Function(String reason) onSubmit;

  @override
  State<_ReversalRequestSheet> createState() => _ReversalRequestSheetState();
}

class _ReversalRequestSheetState extends State<_ReversalRequestSheet> with ApiFormState {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _send() => submit(() async {
    await widget.onSubmit(_reason.text.trim());
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final transaction = widget.transaction;
    final amount = MoneyFormatter.format(transaction.signedAmount, currency: transaction.currencyCode);
    const gap = SizedBox(height: AppConstants.spacingMD);

    // Nazad i klik van sheeta ga ne zatvaraju dok zahtjev traje, da se ishod ne izgubi
    return PopScope(
      canPop: !busy,
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Zahtjev za poništenje',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: AppConstants.sheetTitleSize,
                          height: AppConstants.sheetTitleLineHeight / AppConstants.sheetTitleSize,
                        ),
                      ),
                      const SizedBox(height: AppConstants.spacingXS),
                      Text(
                        '$amount · ${transaction.counterpartyName} · ${DateFormatter.date(transaction.createdAt)}',
                        style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                // X kao u dijalozima (upute §6), čega 1q nema
                IconButton(
                  tooltip: 'Zatvori',
                  icon: const Icon(LucideIcons.x),
                  onPressed: busy ? null : () => Navigator.of(context).pop(false),
                ),
              ],
            ),
            gap,
            TorvinTextField(
              controller: _reason,
              label: 'Obrazloženje',
              hint: 'npr. Pogrešan iznos, trebalo je 12,00 BAM',
              minLines: 2,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              validator: Validators.reversalReason,
              forceErrorText: serverError('reason'),
              onChanged: clearServerError,
            ),
            const SizedBox(height: AppConstants.spacingSM),
            // Brojač broji kao validator i server, bez razmaka na krajevima
            ValueListenableBuilder(
              valueListenable: _reason,
              builder: (context, value, _) => Text(
                '${value.text.trim().length} / ${Validators.reversalReasonMaxLength}',
                textAlign: TextAlign.right,
                style: FieldNote.captionStyle(theme),
              ),
            ),
            if (apiError != null) ...[const SizedBox(height: AppConstants.spacingSM), FormErrorText(apiError?.message)],
            gap,
            SubmitButton(label: 'Pošalji zahtjev', busy: busy, onPressed: _send),
            const SizedBox(height: AppConstants.spacingRow),
            Text(
              'Odgovor dobijate u Obavijestima.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
