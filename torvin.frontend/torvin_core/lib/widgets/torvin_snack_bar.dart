import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';
import '../theme/torvin_colors.dart';

/// Toast poslije akcije ("Kartica •••• 4821 je blokirana.") ili poruka greške s backenda ([isError]).
/// Nova poruka odmah zamjenjuje prethodnu, da se poruke ne nižu jedna za drugom.
void showTorvinSnackBar(BuildContext context, String message, {bool isError = false}) {
  final colors = context.torvinColors;
  final wide = MediaQuery.sizeOf(context).width > AppConstants.toastMaxWidth + 2 * AppConstants.spacingLG;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        width: wide ? AppConstants.toastMaxWidth : null,
        padding: EdgeInsets.zero,
        // Sjena pločice izlazi izvan snackbara
        clipBehavior: Clip.none,
        content: Container(
          padding: AppConstants.toastPadding,
          decoration: BoxDecoration(
            color: colors.toast,
            borderRadius: BorderRadius.circular(AppConstants.radiusToast),
            boxShadow: const [AppConstants.toastShadow],
          ),
          // Ivica je iznad sadržaja, da pločica ne bude 2 viša
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppConstants.radiusToast),
            border: Border.all(color: colors.toastBorder),
          ),
          child: Row(
            children: [
              Container(
                width: AppConstants.toastIconBox,
                height: AppConstants.toastIconBox,
                decoration: BoxDecoration(
                  color: isError ? colors.cardPrimary : colors.successDot,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isError ? LucideIcons.triangleAlert : LucideIcons.check,
                  size: AppConstants.toastIconSize,
                  color: colors.toastText,
                ),
              ),
              const SizedBox(width: AppConstants.spacingRow),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
}
