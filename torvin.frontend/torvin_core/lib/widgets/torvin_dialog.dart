import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';
import '../theme/torvin_colors.dart';
import 'info_note.dart';
import 'submit_button.dart';

/// Otvara dijalog nad ekranom koji se zatamni filterom svjetline (DS v2), a ne providnim slojem preko njega.
/// Klik van dijaloga ga zatvara bez vrijednosti. Širi `maxWidth` je za formu u dvije kolone na desktopu.
Future<T?> showTorvinDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = AppConstants.dialogMaxWidth,
}) =>
    _showOverDimmedScreen<T>(
      context,
      // Tastatura (napomena u dijalogu) podiže dijalog, a dugi sadržaj se skrola
      (context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppConstants.spacingLG) + MediaQuery.viewInsetsOf(context),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Builder(builder: builder),
          ),
        ),
      ),
    );

/// Otvara bottom sheet (1q) nad istim zatamnjenjem kao dijalog: površina s gornjim uglovima 24 i ručicom na vrhu.
/// Tastatura podiže sheet, a klik van njega ga zatvara bez vrijednosti. Klizi odozdo, osim kad je kretanje na uređaju
/// isključeno.
Future<T?> showTorvinSheet<T>(BuildContext context, {required WidgetBuilder builder}) => _showOverDimmedScreen<T>(
      context,
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppConstants.sheetSlideDuration,
      transition: (animation, child) => SlideTransition(
        position: animation.drive(
          Tween(begin: const Offset(0, 1), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)),
        ),
        child: child,
      ),
      (context) {
        final scheme = Theme.of(context).colorScheme;
        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppConstants.radiusSheet)),
                boxShadow: const [AppConstants.sheetShadow],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: SingleChildScrollView(
                  padding: AppConstants.sheetPadding,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: AppConstants.sheetHandleWidth,
                          height: AppConstants.sheetHandleHeight,
                          decoration: BoxDecoration(
                            color: scheme.outline,
                            borderRadius: BorderRadius.circular(AppConstants.sheetHandleHeight / 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppConstants.filterSheetGap),
                      Builder(builder: builder),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

/// `transition` pomjera samo sadržaj, a zatamnjenje se uvijek pojavi na mjestu.
Future<T?> _showOverDimmedScreen<T>(
  BuildContext context,
  WidgetBuilder layout, {
  Duration duration = const Duration(milliseconds: 200),
  Widget Function(Animation<double> animation, Widget child)? transition,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Zatvori',
    barrierColor: Colors.transparent,
    transitionDuration: duration,
    pageBuilder: (context, animation, _) {
      final content = Builder(builder: layout);
      return DialogBackdrop(child: transition == null ? content : transition(animation, content));
    },
  );
}

/// Zatamnjenje ekrana ispod dijaloga iz dizajna: boje ekrana se množe s 0,42, isto kao CSS `filter: brightness(.42)`,
/// a ne providni crni sloj. Ide uz `barrierColor: Colors.transparent`, i za Materialove dijaloge (kalendar).
class DialogBackdrop extends StatelessWidget {
  const DialogBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const b = AppConstants.dialogBackdropBrightness;
    return Stack(
      children: [
        Positioned.fill(
          child: BackdropFilter(
            filter: const ColorFilter.matrix([b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]),
            child: const SizedBox.expand(),
          ),
        ),
        child,
      ],
    );
  }
}

/// Pitanje prije nepovratne akcije. Vraća `true` samo kad korisnik potvrdi, a X i klik van dijaloga
/// vraćaju `false`. `destructive` boji potvrdu u boju greške, za akciju koja se ne može vratiti.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  IconData icon = LucideIcons.circleAlert,
  bool destructive = false,
}) async {
  final confirmed = await showTorvinDialog<bool>(
    context,
    builder: (context) => TorvinDialog(
      icon: icon,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
      onConfirm: () => Navigator.of(context).pop(true),
    ),
  );
  return confirmed ?? false;
}

/// X gore desno na dijalogu i sheetu (dizajn v3 §6): zaobljen kvadrat 40 na sivoj podlozi.
class TorvinCloseButton extends StatelessWidget {
  const TorvinCloseButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Zatvori',
    icon: const Icon(LucideIcons.x),
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(AppConstants.closeButtonSize),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.radiusIcon)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );
}

/// Okvir dijaloga: ikona, naslov, poruka, opciona polja, savjet i dugmad. X gore desno zatvara dijalog bez
/// potvrde (upute §6), osim forme s nesačuvanim unosom (`UnsavedInput`).
class TorvinDialog extends StatelessWidget {
  const TorvinDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.confirmLabel,
    required this.onConfirm,
    this.message,
    this.note,
    this.destructive = false,
    this.child,
    this.confirmIcon,
    this.cancelLabel,
    this.stackedActions = false,
    this.busy = false,
    this.onClose,
  });

  final IconData icon;
  final String title;
  final String? message;

  /// Polja dijaloga (npr. razlog i napomena). Stoje između poruke i savjeta.
  final Widget? child;

  /// Savjet ispod poruke, na sivoj podlozi s ikonom.
  final String? note;
  final String confirmLabel;
  final VoidCallback onConfirm;

  /// Ikona ispred teksta potvrde ("Potvrdi i pošalji" sa štitom, 1l).
  final IconData? confirmIcon;

  /// Nepovratna akcija: ikona i dugme potvrde su u boji greške.
  final bool destructive;

  /// Drugo dugme, samo kad radi nešto svoje ("Uredi" u potvrdi transfera, 1l, vraća na formu). Bez njega dijalog ima
  /// samo X i potvrdu.
  final String? cancelLabel;

  /// Dugmad jedno ispod drugog (1l): potvrda preko cijele širine, a ispod tekstualno dugme 44. Inače stoje jedno do
  /// drugog (1h).
  final bool stackedActions;

  /// Zahtjev dijaloga traje (dijalog koji sam šalje, npr. odbijanje s razlogom): potvrda ima `loader-circle` i ostaje
  /// u svojoj boji, a X, Nazad i klik van dijaloga ga ne zatvaraju, da se ishod ne izgubi.
  final bool busy;

  /// Šta radi X. Bez njega X radi isto što i Nazad, pa forma s nesačuvanim unosom prvo pita (`UnsavedInput`).
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.torvinColors;
    final message = this.message;
    final child = this.child;
    final note = this.note;
    final confirmColor = destructive ? scheme.error : scheme.primary;
    final onConfirmColor = destructive ? scheme.onError : scheme.onPrimary;
    final confirm = FilledButton.icon(
      style: busy
          // Dok traje, dugme ne reaguje, ali ostaje u svojoj boji, kao `SubmitButton`
          ? ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(confirmColor),
              foregroundColor: WidgetStatePropertyAll(onConfirmColor),
              iconColor: WidgetStatePropertyAll(onConfirmColor),
              side: const WidgetStatePropertyAll(BorderSide.none),
            )
          : destructive
          // Bez providnog sloja pri pritisku, koji bi `styleFrom` napravio iz boje teksta
          ? FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
              overlayColor: Colors.transparent,
            )
          : null,
      onPressed: busy ? null : onConfirm,
      icon: busy ? const ButtonLoader() : (confirmIcon == null ? null : Icon(confirmIcon)),
      label: Text(confirmLabel),
    );
    final VoidCallback? close = busy ? null : onClose ?? () => Navigator.of(context).maybePop();
    final cancel = cancelLabel;

    // Nazad i klik van dijaloga (`maybePop`) ne zatvaraju dijalog dok zahtjev traje
    return PopScope(
      canPop: !busy,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppConstants.radiusSheet),
          boxShadow: const [AppConstants.dialogShadow],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.spacingLG),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: AppConstants.dialogIconBox,
                      height: AppConstants.dialogIconBox,
                      decoration: BoxDecoration(
                        color: destructive ? colors.errorTint : scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                      ),
                      child: Icon(
                        icon,
                        size: AppConstants.dialogIconSize,
                        color: destructive ? colors.errorText : scheme.primary,
                      ),
                    ),
                    const Spacer(),
                    TorvinCloseButton(onPressed: close),
                  ],
                ),
                const SizedBox(height: AppConstants.spacingMD),
                Text(title, style: theme.textTheme.titleLarge),
                if (message != null) ...[
                  const SizedBox(height: AppConstants.spacingSM),
                  Text(message, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                ],
                if (child != null) ...[const SizedBox(height: AppConstants.spacingMD), child],
                if (note != null) ...[const SizedBox(height: AppConstants.spacingMD), InfoNote(note)],
                const SizedBox(height: AppConstants.spacingMD),
                if (cancel == null)
                  confirm
                else if (stackedActions) ...[
                  confirm,
                  const SizedBox(height: AppConstants.spacingSM),
                  TextButton(
                    // 44 bez Flutterove dodirne površine 48, da razmak do potvrde bude 8 kao u dizajnu
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: close,
                    child: Text(cancel),
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(onPressed: close, child: Text(cancel)),
                      ),
                      const SizedBox(width: AppConstants.spacingRow),
                      Expanded(child: confirm),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
