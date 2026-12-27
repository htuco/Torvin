import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

/// Prijavljen je administrator sistema: vidi ekran Administratori i mijenja odluke svih administratora.
final isSystemAdminProvider = Provider<bool>((ref) => ref.watch(authControllerProvider).value?.isSystemAdmin ?? false);

/// Zvjezdica uz ime administratora sistema, svuda gdje se ono prikazuje.
class SystemAdminStar extends StatelessWidget {
  const SystemAdminStar({super.key});

  static const String label = 'Administrator sistema';

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Icon(LucideIcons.star, size: AppConstants.kpiLabelIconSize, color: context.torvinColors.warningText),
  );
}

/// Ime u jednom redu sa zvjezdicom iza, koja ostaje vidljiva i kad se ime skrati.
class StarredName extends StatelessWidget {
  const StarredName({super.key, required this.name, required this.starred});

  /// Tekst imena sa stilom mjesta na kojem stoji.
  final Widget name;
  final bool starred;

  @override
  Widget build(BuildContext context) => starred
      ? Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppConstants.spacingXS,
          children: [
            Flexible(child: name),
            const SystemAdminStar(),
          ],
        )
      : name;
}

/// Onemogućeno dugme s razlogom u tooltipu; bez razloga ostaje kakvo jeste.
class DisabledReason extends StatelessWidget {
  const DisabledReason({super.key, required this.reason, required this.child});

  final String? reason;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (reason) {
    final reason? => Tooltip(message: reason, child: child),
    null => child,
  };
}
