import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Traka koraka registracije i "Korak N od 4". Čitač ekrana je čita kao jednu rečenicu.
class StepProgress extends StatelessWidget {
  const StepProgress(this.current, {super.key});

  static const List<String> labels = ['Podaci', 'Račun', 'Lozinka', 'Potvrda'];

  /// Trenutni korak, od 1.
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: 'Korak $current od ${labels.length}: ${labels[current - 1]}',
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                for (final (index, label) in labels.indexed) Expanded(child: _step(theme, index + 1, label)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ExcludeSemantics(
            child: Text(
              'Korak $current od ${labels.length}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _step(ThemeData theme, int number, String label) {
    final scheme = theme.colorScheme;
    final done = number < current;
    final color = done
        ? scheme.onPrimaryContainer
        : number == current
        ? scheme.onSurface
        : scheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 4,
          decoration: BoxDecoration(
            color: number <= current ? scheme.primary : scheme.outline,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          spacing: AppConstants.spacingXS,
          children: [
            if (done) Icon(LucideIcons600.check, size: 12, color: color),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontSize: 11,
                  height: 14 / 11,
                  fontWeight: number == current ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
