import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Krug s inicijalima osobe (primalac, druga strana transakcije), u tintu primarne kao u dizajnu. Prijavljeni
/// korisnik u zaglavlju Početne (1b) ima veće inicijale na tamnom krugu: crnom u svijetloj, a sivom u tamnoj temi.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.firstName,
    required this.lastName,
    this.size = AppConstants.listIconBox,
    this.currentUser = false,
  });

  final String firstName;
  final String lastName;
  final double size;
  final bool currentUser;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final userBackground = dark ? scheme.outline : scheme.inverseSurface;
    final userText = dark ? scheme.onSurface : scheme.onInverseSurface;
    final initials = [firstName, lastName].where((part) => part.isNotEmpty).map((part) => part[0]).join().toUpperCase();

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: currentUser ? userBackground : scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: (currentUser ? theme.textTheme.bodyLarge : theme.textTheme.bodySmall)?.copyWith(
          fontWeight: FontWeight.w600,
          color: currentUser ? userText : scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
