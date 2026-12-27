import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Pozivni broj lijevo u polju telefona (registracija i profil).
class DialCode extends StatelessWidget {
  const DialCode({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: AppConstants.filterChipHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.dialCodeGap),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppConstants.segmentRadius),
      ),
      // `widthFactor`: čip je širok koliko i tekst, a ne koliko polje dopušta
      child: Center(
        widthFactor: 1,
        child: Text(Validators.dialCode, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
      ),
    );
  }
}
