import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../widgets/torvin_dialog.dart';
import '../auth_providers.dart';

/// Odjava uz potvrdu, ista na svakom mjestu u obje aplikacije.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final confirmed = await showConfirmDialog(
    context,
    icon: LucideIcons.logOut,
    title: 'Odjaviti se?',
    message: 'Za ponovni ulaz će trebati korisničko ime i lozinka.',
    confirmLabel: 'Odjavi se',
  );
  if (confirmed && context.mounted) {
    await ref.read(authControllerProvider.notifier).signOut();
  }
}
