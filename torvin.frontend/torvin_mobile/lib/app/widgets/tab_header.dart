import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Zaglavlje taba (1f, 1o): naslov 28/36 lijevo i opciona akcija desno, gore 8, sa strane 24 i 16 do sadržaja. Tab
/// nema `AppBar`, kao Početna.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingLG,
        AppConstants.spacingSM,
        AppConstants.spacingLG,
        AppConstants.spacingMD,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: AppConstants.tabTitleSize,
                height: AppConstants.tabTitleLineHeight / AppConstants.tabTitleSize,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
