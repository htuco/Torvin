import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_auth_frame.dart';

/// Obavezna promjena privremene lozinke. Poslije uspjeha router sam vodi na početnu, jer nova prijava više nema oznaku,
/// a do tada nijedan drugi ekran nije dostupan.
class PasswordChangeScreen extends ConsumerStatefulWidget {
  const PasswordChangeScreen({super.key});

  @override
  ConsumerState<PasswordChangeScreen> createState() => _PasswordChangeScreenState();
}

class _PasswordChangeScreenState extends ConsumerState<PasswordChangeScreen> with ApiFormState {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() => submit(
    () => ref
        .read(authControllerProvider.notifier)
        .changePassword(currentPassword: _current.text, newPassword: _next.text, confirmPassword: _confirm.text),
  );

  @override
  Widget build(BuildContext context) {
    final error = apiError;

    return AdminAuthFrame(
      title: 'Nova lozinka',
      subtitle: 'Prijavljeni ste privremenom lozinkom. Postavite svoju da nastavite.',
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Greška polja stoji ispod polja
            if (error != null && error.fieldErrors.isEmpty) ...[
              AdminAuthError(error.message),
              const SizedBox(height: AdminAuthStyle.fieldGap),
            ],
            PasswordChangeFields(
              currentLabel: 'Privremena lozinka',
              current: _current,
              next: _next,
              confirm: _confirm,
              serverError: serverError,
              onChanged: clearServerError,
            ),
            const SizedBox(height: AdminAuthStyle.submitGap),
            SubmitButton(label: 'Postavi lozinku', icon: LucideIcons.arrowRight, busy: busy, onPressed: _submit),
            const SizedBox(height: AppConstants.spacingRow),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AdminAuthStyle.label,
                overlayColor: Colors.transparent,
              ),
              onPressed: busy ? null : () => ref.read(authControllerProvider.notifier).signOut(),
              child: const Text('Odjava'),
            ),
          ],
        ),
      ),
    );
  }
}
