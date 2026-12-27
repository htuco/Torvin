import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../data/reference_item.dart';
import '../data/reference_kind.dart';

/// Dodavanje (`item` je `null`) ili izmjena zapisa šifarnika. Ista forma je za sve šifarnike, a polja bira
/// `ReferenceKind`.
Future<DecisionOutcome> showReferenceFormDialog(
  BuildContext context, {
  required ReferenceKind kind,
  required ReferenceItem? item,
  required Future<void> Function(ReferenceDraft draft) onSave,
}) => showDecisionDialog(
  context,
  (outcome) => _ReferenceFormDialog(kind: kind, item: item, onSave: onSave, outcome: outcome),
);

/// Potvrda brisanja (upute §6). Sistemski i korišten zapis odbija server, a njegova poruka ostaje u dijalogu.
Future<DecisionOutcome> showDeleteReferenceDialog(
  BuildContext context, {
  required ReferenceKind kind,
  required ReferenceItem item,
  required Future<void> Function() onDelete,
}) => showDecisionDialog(
  context,
  (outcome) => _DeleteReferenceDialog(kind: kind, item: item, onDelete: onDelete, outcome: outcome),
);

class _ReferenceFormDialog extends StatefulWidget {
  const _ReferenceFormDialog({required this.kind, required this.item, required this.onSave, required this.outcome});

  /// Granice iz requesta šifarnika na backendu.
  static const int nameMaxLength = 50;
  static const int descriptionMaxLength = 200;
  static const int symbolMaxLength = 5;

  final ReferenceKind kind;
  final ReferenceItem? item;
  final Future<void> Function(ReferenceDraft draft) onSave;
  final DecisionTracker outcome;

  @override
  State<_ReferenceFormDialog> createState() => _ReferenceFormDialogState();
}

class _ReferenceFormDialogState extends State<_ReferenceFormDialog> with ApiFormState, DecisionState, UnsavedInput {
  late final _code = TextEditingController(text: widget.item?.code);
  late final _name = TextEditingController(text: widget.item?.name);
  late final _symbol = TextEditingController(text: widget.item?.symbol);
  late final _description = TextEditingController(text: widget.item?.description);

  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _symbol.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() => decide(
    () => widget.onSave((
      code: _code.text,
      name: _name.text.trim(),
      description: _description.text.trim(),
      symbol: _symbol.text.trim(),
    )),
  );

  @override
  Object get input => (_code.text, _name.text, _symbol.text, _description.text);

  @override
  Widget build(BuildContext context) => guardInput(_form(context));

  Widget _form(BuildContext context) {
    final kind = widget.kind;
    final adding = widget.item == null;
    final fields = [
      if (kind.hasCode)
        TorvinTextField(
          controller: _code,
          enabled: adding,
          label: 'Kod',
          hint: 'npr. ${kind.codeExample}',
          helper: adding ? kind.codeHelper : 'Kod je stalan i ne mijenja se.',
          validator: adding
              ? Validators.combine([Validators.required(kind.codeRequiredMessage), kind.codeFormat])
              : null,
          forceErrorText: serverError('code'),
          onChanged: clearServerError,
        ),
      TorvinTextField(
        controller: _name,
        label: 'Naziv',
        hint: 'npr. ${kind.nameExample}',
        textCapitalization: TextCapitalization.sentences,
        validator: Validators.combine([
          Validators.required('Naziv je obavezan.'),
          Validators.trimmedMaxLength(
            _ReferenceFormDialog.nameMaxLength,
            'Naziv može imati najviše ${_ReferenceFormDialog.nameMaxLength} znakova.',
          ),
        ]),
        forceErrorText: serverError('name'),
        onChanged: clearServerError,
      ),
      if (kind.hasSymbol)
        TorvinTextField(
          controller: _symbol,
          label: 'Simbol',
          hint: 'npr. Fr',
          validator: Validators.combine([
            Validators.required('Simbol je obavezan.'),
            Validators.trimmedMaxLength(
              _ReferenceFormDialog.symbolMaxLength,
              'Simbol može imati najviše ${_ReferenceFormDialog.symbolMaxLength} znakova.',
            ),
          ]),
          forceErrorText: serverError('symbol'),
          onChanged: clearServerError,
        ),
      if (kind.hasDescription)
        TorvinTextField(
          controller: _description,
          label: 'Opis',
          hint: 'npr. ${kind.descriptionExample}',
          helper: 'Najviše ${_ReferenceFormDialog.descriptionMaxLength} znakova.',
          optional: true,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          validator: Validators.trimmedMaxLength(
            _ReferenceFormDialog.descriptionMaxLength,
            'Opis može imati najviše ${_ReferenceFormDialog.descriptionMaxLength} znakova.',
          ),
          forceErrorText: serverError('description'),
          onChanged: clearServerError,
        ),
      if (failure case final failure?) DialogServerError(title: 'Zapis nije sačuvan.', message: failure.message),
    ];

    return TorvinDialog(
      icon: adding ? LucideIcons.plus : LucideIcons.pencil,
      title: '${adding ? 'Dodaj' : 'Uredi'} ${kind.accusative}',
      confirmLabel: confirmLabel(adding ? 'Dodaj' : 'Sačuvaj'),
      confirmIcon: confirmIcon,
      onConfirm: _save,
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, field) in fields.indexed) ...[
              if (index > 0) const SizedBox(height: AppConstants.spacingMD),
              field,
            ],
          ],
        ),
      ),
    );
  }
}

class _DeleteReferenceDialog extends StatefulWidget {
  const _DeleteReferenceDialog({required this.kind, required this.item, required this.onDelete, required this.outcome});

  final ReferenceKind kind;
  final ReferenceItem item;
  final Future<void> Function() onDelete;
  final DecisionTracker outcome;

  @override
  State<_DeleteReferenceDialog> createState() => _DeleteReferenceDialogState();
}

class _DeleteReferenceDialogState extends State<_DeleteReferenceDialog> with ApiFormState, DecisionState {
  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  Widget build(BuildContext context) {
    // Brisanje nema polja, a forma je tu zbog zajedničkog toka slanja
    return Form(
      key: formKey,
      child: TorvinDialog(
        icon: LucideIcons.trash2,
        destructive: true,
        title: 'Obrisati ${widget.kind.accusative} ${widget.item.titleIn(widget.kind)}?',
        message: 'Brisanje se ne može poništiti. Zapis koji se već koristi ne može se obrisati.',
        confirmLabel: confirmLabel('Obriši'),
        confirmIcon: confirmIcon,
        onConfirm: () => decide(widget.onDelete),
        busy: busy,
        child: switch (failure) {
          final failure? => DialogServerError(title: 'Brisanje nije uspjelo.', message: failure.message),
          null => null,
        },
      ),
    );
  }
}
