import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

// Tok dijaloga odluke admina (poništenja, korisnici): potvrda, slanje i greška servera u dijalogu (2f)

/// Kako je završio dijalog odluke.
enum DecisionOutcome {
  /// Server je prihvatio odluku.
  decided,

  /// Administrator je odustao prije slanja.
  cancelled,

  /// Administrator je odustao poslije greške servera (npr. drugi administrator je već odlučio), pa podatke na ekranu
  /// treba ponovo učitati.
  failed,
}

/// Dijalog upiše u `outcome` je li server odbio odluku, jer X i klik van zatvaraju dijalog bez vrijednosti.
Future<DecisionOutcome> showDecisionDialog(
  BuildContext context,
  Widget Function(DecisionTracker outcome) dialog, {
  double maxWidth = AppConstants.dialogMaxWidth,
}) async {
  final outcome = DecisionTracker();
  final decided = await showTorvinDialog<bool>(context, maxWidth: maxWidth, builder: (_) => dialog(outcome));
  if (decided ?? false) {
    return DecisionOutcome.decided;
  }
  return outcome.failed ? DecisionOutcome.failed : DecisionOutcome.cancelled;
}

/// Dijalog tu bilježi da je server odbio odluku, a `showDecisionDialog` to čita poslije zatvaranja.
class DecisionTracker {
  bool failed = false;
}

/// Zajednički tok dijaloga odluke: slanje kroz `ApiFormState`, zatvaranje tek kad server prihvati odluku.
mixin DecisionState<T extends StatefulWidget> on State<T>, ApiFormState<T> {
  DecisionTracker get outcome;

  /// Greška servera koja nije greška polja: stoji u kutiji (2f), a potvrda postaje "Pokušaj ponovo".
  ApiException? get failure {
    final error = apiError;
    return error == null || error.fieldErrors.isNotEmpty ? null : error;
  }

  String confirmLabel(String label) => failure == null ? label : 'Pokušaj ponovo';

  IconData? get confirmIcon => failure == null ? null : LucideIcons.rotateCcw;

  void decide(Future<void> Function() action) => submit(() async {
    try {
      await action();
    } on ApiException {
      outcome.failed = true;
      rethrow;
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  });
}

/// Greška servera u dijalogu kao u 2f: kutija u tintu greške s ivicom, ikona `circle-alert` 18 i tekst 13/18 s
/// podebljanim uvodom. Greška polja (npr. obrazloženje) stoji ispod polja, a ne ovdje.
class DialogServerError extends StatelessWidget {
  const DialogServerError({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;

    return Container(
      padding: AppConstants.dialogErrorPadding,
      decoration: BoxDecoration(
        color: colors.errorTint,
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        border: Border.all(color: colors.errorBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.circleAlert, size: AppConstants.iconSize, color: colors.errorText),
          const SizedBox(width: AppConstants.dialogErrorIconGap),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: message),
                ],
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
