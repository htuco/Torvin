import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';

/// Dugme forme koje je onemogućeno dok zahtjev traje, da dvostruki klik ne pošalje dva zahtjeva.
///
/// Dok traje, dugme ostaje u boji glavnog dugmeta, a ispred teksta se okreće `loader-circle` (DS "Šaljem…"), da se ne
/// pomiješa s dugmetom koje je neaktivno.
class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.busy, required this.onPressed, this.icon});

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  /// Ikona iza teksta (strelica u "Nastavi", 1k).
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Visinu daje tema: 48 na mobilnoj, 40 na desktopu
    if (busy) {
      return FilledButton.icon(
        onPressed: null,
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(scheme.primary),
          foregroundColor: WidgetStatePropertyAll(scheme.onPrimary),
          iconColor: WidgetStatePropertyAll(scheme.onPrimary),
          side: const WidgetStatePropertyAll(BorderSide.none),
        ),
        icon: const _Loader(),
        label: Text(label),
      );
    }

    final icon = this.icon;
    return FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? null : Icon(icon),
      label: Text(label),
      iconAlignment: IconAlignment.end,
    );
  }
}

/// `loader-circle` koji se okreće jednom u sekundi.
class _Loader extends StatefulWidget {
  const _Loader();

  @override
  State<_Loader> createState() => _LoaderState();
}

class _LoaderState extends State<_Loader> with SingleTickerProviderStateMixin {
  late final AnimationController _turns = AnimationController(vsync: this, duration: const Duration(seconds: 1))
    ..repeat();

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _turns, child: const Icon(LucideIcons.loaderCircle, size: AppConstants.buttonIconSize));
}
