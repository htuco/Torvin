import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';

/// Dodavanje novca na aktivnu karticu, s iznosom i obaveznim razlogom koji vidi i vlasnik. Odbijanje servera ostaje u
/// dijalogu.
Future<DecisionOutcome> showCardTopUpDialog(
  BuildContext context, {
  required CardResponse card,
  required Future<void> Function(int amountCents, String reason) onTopUp,
}) => showDecisionDialog(context, (outcome) => _CardTopUpDialog(card: card, onTopUp: onTopUp, outcome: outcome));

class _CardTopUpDialog extends StatefulWidget {
  const _CardTopUpDialog({required this.card, required this.onTopUp, required this.outcome});

  final CardResponse card;
  final Future<void> Function(int amountCents, String reason) onTopUp;
  final DecisionTracker outcome;

  @override
  State<_CardTopUpDialog> createState() => _CardTopUpDialogState();
}

class _CardTopUpDialogState extends State<_CardTopUpDialog> with ApiFormState, DecisionState {
  final _amount = TextEditingController();
  final _reason = TextEditingController();

  @override
  DecisionTracker get outcome => widget.outcome;

  CardResponse get _card => widget.card;

  /// Server nije odgovorio ili je pukao, pa je dopuna možda ipak knjižena. Ponavljanje bi je udvostručilo, a ne može se
  /// poništiti, pa se nudi samo zatvaranje, poslije kojeg panel ponovo čita balans i transakcije. Izmjena polja zato ne
  /// briše grešku.
  bool get _outcomeUnknown {
    final status = failure?.statusCode;
    return status != null && (status == 0 || status >= 500);
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TorvinDialog(
      icon: LucideIcons.plus,
      title: 'Dodati sredstva na karticu?',
      message:
          '${_card.label}, ${_card.holderName}. Trenutni balans: '
          '${MoneyFormatter.format(_card.balance, currency: _card.currencyCode)}. '
          'Vlasnik dobija notifikaciju s razlogom.',
      note: 'Dopuna se ne može poništiti.',
      confirmLabel: _outcomeUnknown ? 'Zatvori i provjeri' : confirmLabel('Dodaj sredstva'),
      confirmIcon: _outcomeUnknown ? null : confirmIcon,
      onConfirm: _outcomeUnknown
          ? () => Navigator.of(context).pop()
          : () => decide(() => widget.onTopUp(MoneyFormatter.parseCents(_amount.text)!, _reason.text.trim())),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AmountField(
              controller: _amount,
              label: 'Iznos',
              currency: _card.currencyCode,
              validator: Validators.combine([Validators.required('Iznos je obavezan.'), Validators.amount]),
              forceErrorText: serverError('amount'),
              onChanged: _outcomeUnknown ? null : clearServerError,
            ),
            const SizedBox(height: AppConstants.spacingMD),
            TorvinTextField(
              controller: _reason,
              label: 'Razlog (obavezno)',
              hint: 'npr. Uplata na šalteru',
              helper: 'Od ${Validators.rejectionReasonMinLength} do ${Validators.rejectionReasonMaxLength} znakova.',
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              validator: Validators.rejectionReason,
              forceErrorText: serverError('reason'),
              onChanged: _outcomeUnknown ? null : clearServerError,
            ),
            if (failure case final failure?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              if (_outcomeUnknown)
                DialogServerError(
                  title: 'Nije poznato da li su sredstva dodana.',
                  message: '${failure.message} Prije nove dopune provjerite transakcije kartice.',
                )
              else
                DialogServerError(title: 'Sredstva nisu dodana.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}
