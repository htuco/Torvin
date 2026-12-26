import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../data/administrator_response.dart';

/// Dodavanje administratora: ime, prezime, korisničko ime i email. Lozinku pravi server.
Future<DecisionOutcome> showAddAdministratorDialog(
  BuildContext context, {
  required Future<void> Function(AdministratorDraft draft) onSave,
}) => showDecisionDialog(context, (outcome) => _AddDialog(onSave: onSave, outcome: outcome));

/// Potvrda akcije bez unosa (nova lozinka, aktivacija). Greška servera stoji u dijalogu.
Future<DecisionOutcome> showAdministratorConfirmDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String confirmLabel,
  required String errorTitle,
  required Future<void> Function() onConfirm,
}) => showDecisionDialog(
  context,
  (outcome) => _ConfirmDialog(
    icon: icon,
    title: title,
    message: message,
    label: confirmLabel,
    errorTitle: errorTitle,
    onConfirm: onConfirm,
    outcome: outcome,
  ),
);

/// Privremena lozinka, vidljiva samo dok je dijalog otvoren. Klik van dijaloga i Esc ga ne zatvaraju, da se ne izgubi
/// slučajno.
Future<void> showTemporaryPasswordDialog(BuildContext context, AdministratorPasswordResponse result) =>
    showTorvinDialog<void>(
      context,
      builder: (_) => PopScope(canPop: false, child: _TemporaryPasswordDialog(result: result)),
    );

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.onSave, required this.outcome});

  final Future<void> Function(AdministratorDraft draft) onSave;
  final DecisionTracker outcome;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> with ApiFormState, DecisionState, UnsavedInput {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();

  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _username.dispose();
    _email.dispose();
    super.dispose();
  }

  Widget _name(
    TextEditingController controller,
    String label,
    String hint,
    String field,
    String required,
    String tooLong,
  ) =>
      TorvinTextField(
        controller: controller,
        label: label,
        hint: hint,
        textCapitalization: TextCapitalization.words,
        validator: Validators.combine([Validators.required(required), Validators.maxLength(50, tooLong)]),
        forceErrorText: serverError(field),
        onChanged: clearServerError,
      );

  @override
  Object get input => (_firstName.text, _lastName.text, _username.text, _email.text);

  @override
  Widget build(BuildContext context) => guardInput(_form(context));

  Widget _form(BuildContext context) {
    return TorvinDialog(
      icon: LucideIcons.userPlus,
      title: 'Novi administrator',
      message: 'Privremena lozinka se pravi sama i prikazuje samo jednom. Administrator je mijenja pri prvoj prijavi.',
      confirmLabel: confirmLabel('Dodaj administratora'),
      confirmIcon: confirmIcon,
      onConfirm: () => decide(
        () => widget.onSave((
          firstName: _firstName.text.trim(),
          lastName: _lastName.text.trim(),
          username: _username.text.trim(),
          email: _email.text.trim(),
        )),
      ),
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppConstants.spacingMD,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppConstants.spacingRow,
              children: [
                Expanded(
                  child: _name(
                    _firstName,
                    'Ime',
                    'npr. Amra',
                    'firstName',
                    'Ime je obavezno.',
                    'Ime može imati najviše 50 znakova.',
                  ),
                ),
                Expanded(
                  child: _name(
                    _lastName,
                    'Prezime',
                    'npr. Hodžić',
                    'lastName',
                    'Prezime je obavezno.',
                    'Prezime može imati najviše 50 znakova.',
                  ),
                ),
              ],
            ),
            TorvinTextField(
              controller: _username,
              label: 'Korisničko ime',
              hint: 'npr. amra.hodzic',
              helper: '3–50 znakova: slova, cifre, tačka i donja crta',
              validator: Validators.combine([
                Validators.required('Korisničko ime je obavezno.'),
                Validators.username,
              ]),
              forceErrorText: serverError('username'),
              onChanged: clearServerError,
            ),
            TorvinTextField(
              controller: _email,
              label: 'E-mail',
              hint: 'ime@domena.ba',
              keyboardType: TextInputType.emailAddress,
              validator: Validators.combine([
                Validators.required('Email je obavezan.'),
                Validators.maxLength(256, 'Email može imati najviše 256 znakova.'),
                Validators.email,
              ]),
              forceErrorText: serverError('email'),
              onChanged: clearServerError,
            ),
            if (failure case final failure?)
              DialogServerError(title: 'Administrator nije dodan.', message: failure.message),
          ],
        ),
      ),
    );
  }
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.icon,
    required this.title,
    required this.message,
    required this.label,
    required this.errorTitle,
    required this.onConfirm,
    required this.outcome,
  });

  final IconData icon;
  final String title;
  final String message;
  final String label;
  final String errorTitle;
  final Future<void> Function() onConfirm;
  final DecisionTracker outcome;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> with ApiFormState, DecisionState {
  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  Widget build(BuildContext context) {
    // Polja nema, a forma je tu zbog zajedničkog toka slanja
    return Form(
      key: formKey,
      child: TorvinDialog(
        icon: widget.icon,
        title: widget.title,
        message: widget.message,
        confirmLabel: confirmLabel(widget.label),
        confirmIcon: confirmIcon,
        onConfirm: () => decide(widget.onConfirm),
        busy: busy,
        child: switch (failure) {
          final failure? => DialogServerError(title: widget.errorTitle, message: failure.message),
          null => null,
        },
      ),
    );
  }
}

class _TemporaryPasswordDialog extends StatefulWidget {
  const _TemporaryPasswordDialog({required this.result});

  final AdministratorPasswordResponse result;

  @override
  State<_TemporaryPasswordDialog> createState() => _TemporaryPasswordDialogState();
}

class _TemporaryPasswordDialogState extends State<_TemporaryPasswordDialog> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.result.temporaryPassword));
    if (mounted) {
      setState(() => _copied = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final administrator = widget.result.administrator;

    return TorvinDialog(
      icon: LucideIcons.keyRound,
      title: 'Privremena lozinka',
      message: 'Za administratora ${administrator.fullName} (${administrator.username}).',
      note: 'Predajte je lično. Poslije zatvaranja se više ne može vidjeti, a ako se izgubi, postavlja se nova.',
      confirmLabel: 'Gotovo',
      onConfirm: () => Navigator.of(context).pop(),
      onClose: () => Navigator.of(context).pop(),
      child: Container(
        padding: const EdgeInsets.only(left: AppConstants.spacingMD, right: AppConstants.spacingXS),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppConstants.radiusControl),
          border: Border.all(color: scheme.outline),
        ),
        child: Row(
          children: [
            Expanded(
              child: SelectableText(widget.result.temporaryPassword, style: theme.textTheme.titleMedium),
            ),
            IconButton(
              tooltip: _copied ? 'Kopirano' : 'Kopiraj lozinku',
              icon: Icon(_copied ? LucideIcons.check : LucideIcons.copy, size: AppConstants.iconSize),
              onPressed: _copy,
            ),
          ],
        ),
      ),
    );
  }
}
