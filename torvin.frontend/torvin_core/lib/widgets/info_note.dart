import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';
import '../theme/torvin_colors.dart';

/// Objašnjenje na sivoj podlozi s ikonom: savjet u dijalogu ili razlog zašto akcija nije dostupna. `InfoNote.plain`
/// je savjet bez podloge (1l): ikona `info` u primarnoj boji, 10 do teksta 13/18 u boji neutralnog teksta.
class InfoNote extends StatelessWidget {
  const InfoNote(this.message, {super.key}) : _plain = false;

  const InfoNote.plain(this.message, {super.key}) : _plain = true;

  final String message;
  final bool _plain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(LucideIcons.info, size: AppConstants.iconSize, color: theme.colorScheme.primary),
        SizedBox(width: _plain ? AppConstants.hintIconGap : AppConstants.spacingSM),
        Expanded(
          child: Text(
            message,
            style: _plain
                ? theme.textTheme.bodySmall?.copyWith(color: context.torvinColors.neutralChip)
                : theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
    if (_plain) {
      return row;
    }

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingRow),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
      ),
      child: row,
    );
  }
}
