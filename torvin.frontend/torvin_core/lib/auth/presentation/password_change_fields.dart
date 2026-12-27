import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/app_constants.dart';
import '../../validation/validators.dart';
import '../../widgets/torvin_text_field.dart';

/// Unos za promjenu vlastite lozinke: trenutna, nova i potvrda (upute §4). Koriste ga Profil na mobilnoj i dijalog na
/// desktopu, svaki u svojoj formi.
class PasswordChangeFields extends StatefulWidget {
  const PasswordChangeFields({
    super.key,
    required this.current,
    required this.next,
    required this.confirm,
    required this.serverError,
    required this.onChanged,
    this.currentLabel = 'Trenutna lozinka',
  });

  final TextEditingController current;
  final TextEditingController next;
  final TextEditingController confirm;

  /// Greška polja sa servera (`ApiFormState.serverError`).
  final String? Function(String field) serverError;
  final ValueChanged<String> onChanged;

  /// "Privremena lozinka" pri prvoj prijavi administratora.
  final String currentLabel;

  @override
  State<PasswordChangeFields> createState() => _PasswordChangeFieldsState();
}

class _PasswordChangeFieldsState extends State<PasswordChangeFields> {
  bool _obscure = true;

  Widget _field(
    TextEditingController controller,
    String label,
    String name,
    FormFieldValidator<String> validator, {
    String? helper,
  }) => TorvinTextField(
    controller: controller,
    label: label,
    helper: helper,
    obscureText: _obscure,
    suffix: IconButton(
      tooltip: _obscure ? 'Prikaži lozinku' : 'Sakrij lozinku',
      icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff, size: AppConstants.listIconSize),
      onPressed: () => setState(() => _obscure = !_obscure),
    ),
    onChanged: widget.onChanged,
    forceErrorText: widget.serverError(name),
    validator: validator,
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppConstants.spacingMD,
    children: [
      _field(
        widget.current,
        widget.currentLabel,
        'currentPassword',
        Validators.required('${widget.currentLabel} je obavezna.'),
      ),
      _field(
        widget.next,
        'Nova lozinka',
        'newPassword',
        Validators.combine([Validators.required('Nova lozinka je obavezna.'), Validators.strongPassword]),
        helper: '8–100 znakova, veliko i malo slovo, broj i specijalni znak',
      ),
      _field(
        widget.confirm,
        'Potvrda lozinke',
        'confirmPassword',
        Validators.combine([
          Validators.required('Potvrda lozinke je obavezna.'),
          Validators.matches(() => widget.next.text),
        ]),
      ),
    ],
  );
}
