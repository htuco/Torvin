import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'auth_theme.dart';

/// Četiri segmenta, po jedan za svako ispunjeno pravilo jake lozinke.
class PasswordStrength extends StatelessWidget {
  const PasswordStrength({super.key, required this.password});

  final TextEditingController password;

  @override
  Widget build(BuildContext context) {
    final empty = Theme.of(context).colorScheme.outline;

    return ValueListenableBuilder(
      valueListenable: password,
      builder: (context, value, _) {
        final met = Validators.passwordStrength(value.text);

        return Semantics(
          label: 'Jačina lozinke: $met od 4',
          child: Row(
            spacing: AppConstants.spacingXS,
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i < met ? AuthStyle.success : empty,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
