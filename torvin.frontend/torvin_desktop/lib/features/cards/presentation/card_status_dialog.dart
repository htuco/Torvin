import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../data/card_transitions.dart';

/// Ručna promjena statusa kartice s obaveznim razlogom (prijava §4.1). Nude se samo statusi u koje administrator smije
/// prevesti karticu, a odbijanje servera ostaje u dijalogu.
Future<DecisionOutcome> showCardStatusDialog(
  BuildContext context, {
  required CardResponse card,
  required List<CardStatusResponse> statuses,
  required Future<void> Function(int statusId, String reason) onChange,
}) => showDecisionDialog(
  context,
  (outcome) => _CardStatusDialog(card: card, statuses: statuses, onChange: onChange, outcome: outcome),
);

class _CardStatusDialog extends StatefulWidget {
  const _CardStatusDialog({required this.card, required this.statuses, required this.onChange, required this.outcome});

  final CardResponse card;
  final List<CardStatusResponse> statuses;
  final Future<void> Function(int statusId, String reason) onChange;
  final DecisionTracker outcome;

  @override
  State<_CardStatusDialog> createState() => _CardStatusDialogState();
}

class _CardStatusDialogState extends State<_CardStatusDialog> with ApiFormState, DecisionState {
  final _reason = TextEditingController();
  CardStatusResponse? _status;

  @override
  DecisionTracker get outcome => widget.outcome;

  CardResponse get _card => widget.card;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// Šta promjena povlači, prije nego što je administrator potvrdi.
  String? get _note {
    final status = _status;
    if (status == null) {
      return null;
    }
    final effects = [
      if (CardTransitions.isFinal(status.code)) 'Kartica se poslije ovoga ne može vratiti u upotrebu.',
      if (_card.balance > 0 && const {CardStatusCodes.lost, CardStatusCodes.stolen}.contains(status.code))
        'Vlasnik tada može prebaciti balans na svoju drugu karticu.',
      if (status.code == _card.cardStatusCode)
        'Preuzimate blokadu koju je postavio vlasnik, pa je on više ne može sam ukloniti.',
      if (_card.cardStatusCode == CardStatusCodes.active) 'Trajni nalozi s ove kartice se pauziraju.',
    ];
    return effects.isEmpty ? null : effects.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final allowed = CardTransitions.from(_card.cardStatusCode, blockedByAdmin: _card.isBlockedByAdmin);
    final options = widget.statuses.where((status) => allowed.contains(status.code));
    final hasBalance = _card.balance > 0;

    return TorvinDialog(
      icon: LucideIcons.creditCard,
      destructive: CardTransitions.isFinal(_status?.code ?? ''),
      title: 'Promijeniti status kartice?',
      message:
          '${_card.label}, ${_card.holderName}. Trenutni status: ${_card.cardStatusName}. '
          'Vlasnik dobija notifikaciju s razlogom.',
      note: _note,
      confirmLabel: confirmLabel('Promijeni status'),
      confirmIcon: confirmIcon,
      onConfirm: () => decide(() => widget.onChange(_status!.id, _reason.text.trim())),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorvinDropdownField<CardStatusResponse>(
              label: 'Novi status',
              hint: 'Izaberite status',
              helper: hasBalance ? 'Kartica s balansom se ne može zatvoriti.' : null,
              items: [
                for (final status in options)
                  DropdownMenuItem(
                    value: status,
                    enabled: !(status.code == CardStatusCodes.closed && hasBalance),
                    child: Text(
                      status.name,
                      style: status.code == CardStatusCodes.closed && hasBalance
                          ? TextStyle(color: context.torvinColors.subdued)
                          : null,
                    ),
                  ),
              ],
              validator: (value) => value == null ? 'Izaberite novi status.' : null,
              forceErrorText: serverError('cardStatusId'),
              onChanged: (value) {
                setState(() => _status = value);
                clearServerError('');
              },
            ),
            const SizedBox(height: AppConstants.spacingMD),
            TorvinTextField(
              controller: _reason,
              label: 'Razlog (obavezno)',
              hint: 'npr. Vlasnik je prijavio gubitak telefonom',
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
              DialogServerError(title: 'Status nije promijenjen.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}
