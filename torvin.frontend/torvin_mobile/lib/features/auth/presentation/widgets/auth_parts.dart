import 'dart:async';

import 'package:material_ui/material_ui.dart';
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
  const AuthTextLink({super.key, required this.label, this.icon, required this.onPressed, this.compact = false, this.flush = false});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// Link uz labelu polja: 13/16, bez razmaka sa strane.
  final bool compact;

  /// Bez razmaka sa strane, kad link sam stoji na početku reda.
  final bool flush;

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
          padding: EdgeInsets.symmetric(horizontal: compact || flush ? 0 : AppConstants.spacingXS),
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

/// Ponovno slanje koda: link, a poslije slanja odbrojavanje do sljedećeg.
class ResendCodeRow extends StatefulWidget {
  const ResendCodeRow({super.key, this.question, this.startsWaiting = false, required this.onResend});

  /// Tekst ispred linka.
  final String? question;

  /// Kod je upravo poslan (registracija), pa se odbrojava odmah.
  final bool startsWaiting;

  /// Vraća `true` kad je zahtjev uspio. Greške prikazuje ekran.
  final Future<bool> Function() onResend;

  @override
  State<ResendCodeRow> createState() => _ResendCodeRowState();
}

class _ResendCodeRowState extends State<ResendCodeRow> {
  /// Pauza između dva koda, ista kao na serveru.
  static const int _resendSeconds = 60;

  Timer? _countdown;
  int _secondsLeft = 0;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    if (widget.startsWaiting) {
      _startCountdown();
    }
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    final sent = await widget.onResend();
    if (mounted) {
      setState(() => _resending = false);
      if (sent) {
        setState(_startCountdown);
      }
    }
  }

  void _startCountdown() {
    _countdown?.cancel();
    _secondsLeft = _resendSeconds;
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) {
        timer.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final question = widget.question;

    if (_secondsLeft > 0) {
      return Text.rich(
        TextSpan(
          text: 'Novi kod možete zatražiti za ',
          children: [
            TextSpan(
              text: '${_secondsLeft ~/ 60}:${(_secondsLeft % 60).toString().padLeft(2, '0')}',
              style: TextStyle(fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
            ),
          ],
        ),
        style: secondary,
      );
    }

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (question != null) Text(question, style: secondary),
        AuthTextLink(label: 'Pošalji novi kod', flush: question == null, onPressed: _resending ? null : _resend),
      ],
    );
  }
}

/// Zelena potvrda ispod polja ("Lozinke se poklapaju").
class AuthSuccessNote extends StatelessWidget {
  const AuthSuccessNote(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppConstants.spacingSM),
    child: Row(
      children: [
        const Icon(LucideIcons600.check, size: 12, color: AuthStyle.successText),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: AuthStyle.successText,
            ),
          ),
        ),
      ],
    ),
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
