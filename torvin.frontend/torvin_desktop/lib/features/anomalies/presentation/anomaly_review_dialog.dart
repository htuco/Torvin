import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../data/anomaly_response.dart';

/// Ishod pregleda označene transakcije. Konačan je, a sumnjivoj je napomena obavezna.
Future<DecisionOutcome> showAnomalyReviewDialog(
  BuildContext context, {
  required Future<void> Function(AnomalyOutcome outcome, String note) onReview,
}) => showDecisionDialog(context, (outcome) => _ReviewDialog(onReview: onReview, outcome: outcome));

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.onReview, required this.outcome});

  final Future<void> Function(AnomalyOutcome outcome, String note) onReview;
  final DecisionTracker outcome;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> with ApiFormState, DecisionState {
  final _note = TextEditingController();
  final _noteField = GlobalKey<FormFieldState<String>>();
  AnomalyOutcome? _selected;

  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final suspicious = _selected == AnomalyOutcome.suspicious;
    return TorvinDialog(
      icon: LucideIcons.triangleAlert,
      title: 'Ishod pregleda',
      message: 'Ishod se ne može mijenjati i ostaje u audit tragu. Kartica se ne blokira sama.',
      confirmLabel: confirmLabel('Sačuvaj ishod'),
      confirmIcon: confirmIcon,
      onConfirm: () => decide(() => widget.onReview(_selected!, _note.text.trim())),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FormField<AnomalyOutcome>(
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (_) => _selected == null ? 'Izaberite ishod pregleda.' : null,
              forceErrorText: serverError('outcome'),
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ishod', style: FieldNote.labelStyle(Theme.of(context))),
                  const SizedBox(height: AppConstants.spacingSM),
                  SegmentedToggle<AnomalyOutcome?>(
                    values: AnomalyOutcome.values,
                    label: (value) => value!.label,
                    selected: _selected,
                    onSelected: busy
                        ? null
                        : (value) {
                            setState(() => _selected = value);
                            clearServerError('outcome');
                            field.didChange(value);
                            // Obaveznost napomene zavisi od ishoda, pa se njena greška provjeri ponovo
                            if (_noteField.currentState?.hasError ?? false) {
                              _noteField.currentState!.validate();
                            }
                          },
                  ),
                  FieldNote(error: field.errorText),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            TorvinTextField(
              key: _noteField,
              controller: _note,
              label: suspicious ? 'Napomena (obavezno)' : 'Napomena',
              optional: !suspicious,
              hint: suspicious ? 'npr. Korisnik se ne javlja na telefon' : 'npr. Korisnik je potvrdio prenos',
              helper: 'Od ${Validators.reviewNoteMinLength} do ${Validators.reviewNoteMaxLength} znakova.',
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => Validators.reviewNote(value, required: _selected == AnomalyOutcome.suspicious),
              forceErrorText: serverError('note'),
              onChanged: clearServerError,
            ),
            if (failure case final failure?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              DialogServerError(title: 'Ishod nije sačuvan.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }
}
