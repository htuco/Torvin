import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Krug s inicijalima osobe (primalac, druga strana transakcije), u tintu primarne kao u dizajnu. Prijavljeni
/// korisnik u zaglavlju Početne (1b) ima veće inicijale na tamnom krugu: crnom u svijetloj, a sivom u tamnoj temi.
/// Izabran omiljeni u formi slanja (1k) je pun primarni s inicijalima u boji kartice.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.firstName,
    required this.lastName,
    this.size = AppConstants.listIconBox,
    this.initialsSize,
    this.currentUser = false,
    this.selected = false,
  });

  final String firstName;
  final String lastName;
  final double size;

  /// Veličina inicijala uz veći ili manji krug (56 → 18, 48 → 14, 32 → 12), a bez nje 13 (15 za korisnika).
  final double? initialsSize;
  final bool currentUser;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final initials = [firstName, lastName].where((part) => part.isNotEmpty).map((part) => part[0]).join().toUpperCase();
    final (background, foreground) = switch ((currentUser, selected)) {
      (true, _) => dark ? (scheme.outline, scheme.onSurface) : (scheme.inverseSurface, scheme.onInverseSurface),
      (_, true) => (scheme.primary, scheme.surfaceContainerLowest),
      _ => (scheme.primaryContainer, scheme.onPrimaryContainer),
    };

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        initials,
        style: (currentUser ? theme.textTheme.bodyLarge : theme.textTheme.bodySmall)?.copyWith(
          fontSize: initialsSize,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
