import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';
import '../theme/torvin_colors.dart';
import 'state_layout.dart';

/// Podaci se nisu učitali: poruka (najčešće ona s backenda) i dugme za ponovni pokušaj.
///
/// Podrazumijevano je greška za sekciju ekrana. `ErrorState.screen` puni cijeli ekran kao 1j (`ScreenStateLayout`):
/// ikona `server-crash` 64/28 i donji razmak 48.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, this.title = defaultTitle, required this.message, required this.onRetry})
      : _screen = false,
        secondaryLabel = null,
        onSecondary = null,
        _admin = false;

  const ErrorState.screen({
    super.key,
    this.title = defaultTitle,
    required this.message,
    required this.onRetry,
    this.secondaryLabel,
    this.onSecondary,
  })  : _screen = true,
        _admin = false;

  /// Greška na ekranu desktop administracije (2i): šira poruka i dugmad s paddingom 16.
  const ErrorState.adminScreen({
    super.key,
    this.title = defaultTitle,
    required this.message,
    required this.onRetry,
    this.secondaryLabel,
    this.onSecondary,
  })  : _screen = true,
        _admin = true;

  /// Naslov kad ekran ne kaže šta se nije učitalo.
  static const String defaultTitle = 'Podaci se nisu učitali';

  final String title;
  final String message;
  final VoidCallback onRetry;

  /// Druga akcija pored ponovnog pokušaja ("Nazad na stranicu 1", 2i). Bez nje je samo "Pokušaj ponovo".
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  final bool _screen;
  final bool _admin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final scheme = theme.colorScheme;
    final primary = scheme.primary;
    // DS "Sekundarno": pod mišem i pritisnuto je tint primarne (pune boje), inače boja kartice
    final background = WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.hovered) || states.contains(WidgetState.pressed)
          ? scheme.primaryContainer
          : scheme.surfaceContainerLowest,
    );
    final padding = _admin ? const EdgeInsets.symmetric(horizontal: AppConstants.adminActionPadding) : null;
    // DS: dugme greške je obrubljeno primarnom, ne neutralnom ivicom. Preko ekrana (1j) je 48 kao glavno dugme, a u
    // sekciji ekrana manje (DS: 40, padding 20, tekst 14, ikona 14), bez dodirne površine 48
    final retry = OutlinedButton.icon(
      onPressed: onRetry,
      icon: const Icon(LucideIcons.rotateCcw),
      label: const Text('Pokušaj ponovo'),
      // `styleFrom` bi iz boje teksta napravio providan sloj pri pritisku, pa je sloj isključen (DS: pune boje)
      style: (_screen
              ? OutlinedButton.styleFrom(
                  foregroundColor: primary,
                  side: BorderSide(color: primary),
                  overlayColor: Colors.transparent,
                  padding: padding,
                  iconSize: _admin ? AppConstants.detailsActionIconSize : null,
                )
              : OutlinedButton.styleFrom(
                  foregroundColor: primary,
                  side: BorderSide(color: primary),
                  overlayColor: Colors.transparent,
                  minimumSize: const Size(0, AppConstants.compactButtonHeight),
                  padding: const EdgeInsets.symmetric(horizontal: AppConstants.secondaryActionPadding),
                  textStyle: theme.textTheme.labelLarge,
                  iconSize: AppConstants.compactButtonIconSize,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ))
          .copyWith(backgroundColor: background),
    );

    if (_screen) {
      final secondaryLabel = this.secondaryLabel;
      return ScreenStateLayout(
        icon: StateIconBox(icon: LucideIcons.serverCrash, background: colors.errorTint, color: colors.errorText),
        title: title,
        message: message,
        bottomInset: AppConstants.screenStateBottomInset,
        messageWidth: _admin ? AppConstants.adminWideStateMessageWidth : AppConstants.screenStateMessageWidth,
        action: secondaryLabel == null
            ? retry
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  retry,
                  const SizedBox(width: AppConstants.spacingRow),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: padding),
                    onPressed: onSecondary,
                    child: Text(secondaryLabel),
                  ),
                ],
              ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StateIconBox(
              icon: LucideIcons.circleAlert,
              background: colors.errorTint,
              color: colors.errorText,
              size: AppConstants.errorIconBox,
              iconSize: AppConstants.errorIconSize,
            ),
            const SizedBox(height: AppConstants.spacingSM),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppConstants.spacingSM),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppConstants.spacingSM),
            retry,
          ],
        ),
      ),
    );
  }
}
