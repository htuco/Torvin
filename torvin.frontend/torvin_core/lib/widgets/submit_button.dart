import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';

/// Dugme forme koje je onemogućeno dok zahtjev traje, da dvostruki klik ne pošalje dva zahtjeva.
///
/// Dok traje, dugme ostaje u boji glavnog dugmeta, a ispred teksta se okreće `loader-circle` (DS "Šaljem…"), da se ne
/// pomiješa s dugmetom koje je neaktivno.
class SubmitButton extends StatelessWidget {
  const SubmitButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.icon,
    this.iconAlignment = IconAlignment.end,
  });

  final String label;
  final bool busy;
  /// `null` dok forma nije spremna za slanje (npr. kod još nema svih cifara).
  final VoidCallback? onPressed;

  /// Ikona uz tekst: iza teksta za korak dalje (strelica u "Nastavi", 1k), a ispred za završnu akciju
  /// (`send` u "Pošalji", DS).
  final IconData? icon;
  final IconAlignment iconAlignment;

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
        icon: const ButtonLoader(),
        label: Text(label),
      );
    }

    final icon = this.icon;
    return FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? null : Icon(icon),
      label: Text(label),
      iconAlignment: iconAlignment,
    );
  }
}

/// `loader-circle` koji se okreće jednom u sekundi: ikona dugmeta dok zahtjev traje (DS "Šaljem…"), u formi i u
/// dijalogu koji sam šalje (`TorvinDialog.busy`).
class ButtonLoader extends StatefulWidget {
  const ButtonLoader({super.key});

  @override
  State<ButtonLoader> createState() => _ButtonLoaderState();
}

class _ButtonLoaderState extends State<ButtonLoader> with SingleTickerProviderStateMixin {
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
