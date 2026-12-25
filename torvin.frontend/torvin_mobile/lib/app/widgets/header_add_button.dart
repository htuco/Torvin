import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Jedino dugme za dodavanje u zaglavlju (dizajn v3 §1): crveni kvadrat 44 s "+" i crvenom sjenom. Onemogućeno
/// (`onPressed` je `null`) je sivo i bez sjene.
class HeaderAddButton extends StatelessWidget {
  const HeaderAddButton({super.key, required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        boxShadow: onPressed == null
            ? null
            : [BoxShadow(color: scheme.primary.withAlpha(0x40), offset: const Offset(0, 6), blurRadius: 16)],
      ),
      child: IconButton(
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
      ),
    );
  }
}
