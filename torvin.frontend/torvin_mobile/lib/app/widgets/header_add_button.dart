import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Jedino dugme za dodavanje u zaglavlju (dizajn v3 §1): crveni kvadrat 44 s "+", bez sjene. Onemogućeno (`onPressed` je
/// `null`) je sivo.
class HeaderAddButton extends StatelessWidget {
  const HeaderAddButton({super.key, required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      icon: const Icon(LucideIcons.plus),
      onPressed: onPressed,
      // Pod mišem i pritisnuto je tamnija puna boja, bez providnog sloja (DS)
      style: ButtonStyle(
        fixedSize: const WidgetStatePropertyAll(Size.square(AppConstants.headerButtonSize)),
        iconSize: const WidgetStatePropertyAll(AppConstants.subpageActionIconSize),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? scheme.onSurfaceVariant : scheme.onPrimary,
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.surfaceContainerHigh;
          }
          return states.contains(WidgetState.hovered) || states.contains(WidgetState.pressed)
              ? AppTheme.primaryPressed(scheme)
              : scheme.primary;
        }),
      ),
    );
  }
}
