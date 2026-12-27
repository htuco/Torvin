import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Sporedna akcija zaglavlja (dizajn v3 §1): kvadrat 44 s ivicom, kao dugme nazad. Za dodavanje je `HeaderAddButton`.
class HeaderActionButton extends StatelessWidget {
  const HeaderActionButton({super.key, required this.tooltip, required this.icon, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppConstants.headerButtonSize),
        iconSize: AppConstants.headerButtonIconSize,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        overlayColor: Colors.transparent,
        backgroundColor: scheme.surfaceContainerLowest,
        disabledBackgroundColor: scheme.surfaceContainerLowest,
        foregroundColor: scheme.onSurface,
        disabledForegroundColor: scheme.onSurfaceVariant,
        side: BorderSide(color: scheme.outline),
      ),
    );
  }
}
