import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import 'auth_theme.dart';

/// Zadnji red svakog auth ekrana (visina 44): pitanje i link, ili samo link s ikonom.
class AuthLinkRow extends StatelessWidget {
  const AuthLinkRow({super.key, this.question, required this.label, this.icon, required this.onPressed});

  final String? question;
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final question = this.question;
    final icon = this.icon;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AuthStyle.linkRowHeight),
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        children: [
          if (question != null)
            Text(question, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          AuthTextLink(label: label, icon: icon, onPressed: onPressed),
        ],
      ),
    );
  }
}

/// Tekstualni link 14/600 u tamnijoj crvenoj, bez visine dugmeta.
class AuthTextLink extends StatelessWidget {
  const AuthTextLink({super.key, required this.label, this.icon, required this.onPressed, this.compact = false});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// Link uz labelu polja: 13/16, bez razmaka sa strane.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    final icon = this.icon;

    return Semantics(
      link: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 0 : AppConstants.spacingXS),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: AppConstants.buttonIconSize, color: color),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: compact ? 13 : null,
                    height: compact ? 16 / 13 : null,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Drugo dugme prijave: svijetlo crvena podloga i tamnocrveni tekst.
class AuthTonalButton extends StatelessWidget {
  const AuthTonalButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return TextButton(
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.primaryContainer),
        foregroundColor: WidgetStatePropertyAll(scheme.onPrimaryContainer),
      ),
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// Okvir greške prijave. Čitač ekrana ga pročita čim se pojavi.
class AuthErrorBox extends StatelessWidget {
  const AuthErrorBox(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: AppConstants.spacingRow),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppConstants.radiusControl),
          border: Border.all(color: AuthStyle.errorBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(LucideIcons.circleAlert, size: AppConstants.listIconSize, color: scheme.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Oko za prikaz lozinke, iste veličine kao na prijavi.
class AuthEyeButton extends StatelessWidget {
  const AuthEyeButton({super.key, required this.obscured, required this.onPressed});

  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: obscured ? 'Prikaži lozinku' : 'Sakrij lozinku',
    icon: Icon(obscured ? LucideIcons.eye : LucideIcons.eyeOff, size: AppConstants.listIconSize),
    onPressed: onPressed,
  );
}

/// Numerisani koraci ispod polja ("šta slijedi").
class AuthNumberedSteps extends StatelessWidget {
  const AuthNumberedSteps(this.steps, {super.key});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        for (final (index, step) in steps.indexed) ...[
          if (index > 0) const SizedBox(height: AppConstants.spacingRow),
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                child: Text(
                  '${index + 1}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.spacingRow),
              Expanded(
                child: Text(step, style: theme.textTheme.bodyMedium?.copyWith(color: context.torvinColors.neutralChip)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
