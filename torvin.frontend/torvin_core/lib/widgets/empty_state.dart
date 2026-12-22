import 'package:flutter/material.dart';

import '../theme/app_constants.dart';
import 'info_note.dart';
import 'state_layout.dart';

/// Kako izgleda akcija praznog stanja.
enum EmptyStateAction {
  /// Glavna akcija 48 s tekstom 15 ("Dodaj virtuelnu karticu", 1i i 1n).
  primary,

  /// Kompaktna glavna akcija 40 s tekstom 14 (prazno stanje iz DS-a, "Pošalji novac").
  compact,

  /// Obrubljena neutralna akcija 44 s tekstom 14 ("Ukloni filtere", 1o i 1r).
  outlined,

  /// Glavna akcija admina 40 s paddingom 16 ("Otvori Korisnike", 2b).
  adminPrimary,

  /// Obrubljena akcija admina 40 s paddingom 16 ("Ukloni filtere", 2e).
  adminOutlined,
}

/// Lista ili ekran bez podataka: ikona, naslov, objašnjenje i (ako ima smisla) akcija koja to mijenja. Akcija bez
/// `onAction` je onemogućena, a `actionNote` ispod nje kaže zašto (§6).
///
/// Podrazumijevano je prazno stanje iz DS-a (naslov 16/24, poruka 14/20 do 240), za sekciju ekrana. `EmptyState.screen`
/// puni cijeli ekran kao 1n i 1r (`ScreenStateLayout`).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionStyle = EmptyStateAction.primary,
    this.actionIcon,
    this.actionNote,
  })  : _screen = false,
        bottomInset = 0,
        messageWidth = AppConstants.emptyMessageWidth;

  const EmptyState.screen({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionStyle = EmptyStateAction.primary,
    this.actionIcon,
    this.actionNote,
    this.bottomInset = AppConstants.screenStateBottomInsetLarge,
    this.messageWidth = AppConstants.screenStateMessageWidth,
  }) : _screen = true;

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EmptyStateAction actionStyle;

  /// Ikona ispred teksta akcije ("+" u 1n).
  final IconData? actionIcon;

  /// Razlog zašto akcija nije dostupna, ispod nje (npr. granica otvorenih kartica).
  final String? actionNote;

  /// Koliko je sadržaj ekrana podignut od sredine: 64 (1n, 1r) ili 48 (ekran kartica, kao 1i i 1j).
  final double bottomInset;

  /// Najveća širina poruke: 240 u sekciji, 280 na cijelom ekranu, a na desktopu admina 420 (2b, 2e).
  final double messageWidth;

  final bool _screen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actionLabel = this.actionLabel;
    final iconBox = StateIconBox(
      icon: icon,
      background: theme.colorScheme.primaryContainer,
      color: theme.colorScheme.primary,
    );
    final actionNote = this.actionNote;
    final button = actionLabel == null ? null : _action(theme, actionLabel);
    final action = button == null || actionNote == null
        ? button
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              button,
              const SizedBox(height: AppConstants.spacingSM),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppConstants.screenStateMessageWidth),
                child: InfoNote(actionNote),
              ),
            ],
          );

    if (_screen) {
      return ScreenStateLayout(
        icon: iconBox,
        title: title,
        message: message,
        bottomInset: bottomInset,
        messageWidth: messageWidth,
        action: action,
        actionGap: actionStyle == EmptyStateAction.primary || actionStyle == EmptyStateAction.adminPrimary
            ? AppConstants.screenStatePrimaryActionGap
            : AppConstants.spacingMD,
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconBox,
            const SizedBox(height: AppConstants.spacingRow),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppConstants.spacingRow),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: messageWidth),
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ),
            if (action != null) ...[const SizedBox(height: AppConstants.spacingMD), action],
          ],
        ),
      ),
    );
  }

  /// Dugme akcije. Ikona (ako je zadata) stoji ispred teksta: 18 s razmakom 8 iz dugmeta s ikonom.
  Widget _action(ThemeData theme, String label) {
    final icon = actionIcon == null ? null : Icon(actionIcon);
    final text = Text(label);

    return switch (actionStyle) {
      EmptyStateAction.primary => FilledButton.icon(onPressed: onAction, icon: icon, label: text),
      EmptyStateAction.compact => FilledButton.icon(
          onPressed: onAction,
          style: _secondaryStyle(theme, AppConstants.compactButtonHeight),
          icon: icon,
          label: text,
        ),
      EmptyStateAction.outlined => OutlinedButton.icon(
          onPressed: onAction,
          style: _secondaryStyle(theme, AppConstants.secondaryActionHeight),
          icon: icon,
          label: text,
        ),
      EmptyStateAction.adminPrimary => FilledButton.icon(
          onPressed: onAction,
          style: _secondaryStyle(theme, AppConstants.compactButtonHeight, padding: AppConstants.adminActionPadding),
          icon: icon,
          label: text,
        ),
      EmptyStateAction.adminOutlined => OutlinedButton.icon(
          onPressed: onAction,
          style: _secondaryStyle(theme, AppConstants.compactButtonHeight, padding: AppConstants.adminActionPadding),
          icon: icon,
          label: text,
        ),
    };
  }

  /// Manja akcija od dugmeta 48: zadata visina, padding 20 (admin 16) i tekst 14/600, a boje ostaju iz teme dugmeta.
  /// Bez Flutterove dodirne površine 48, koja bi dugme spustila ispod razmaka iz dizajna.
  static ButtonStyle _secondaryStyle(
    ThemeData theme,
    double height, {
    double padding = AppConstants.secondaryActionPadding,
  }) =>
      ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: padding)),
        textStyle: WidgetStatePropertyAll(theme.textTheme.labelLarge),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );
}
