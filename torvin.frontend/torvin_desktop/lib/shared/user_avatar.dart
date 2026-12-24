import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

/// Krug s profilnom slikom, a bez nje s inicijalima korisnika (2d). U tabeli je 32 u tintu primarne, a odabran red ga ima tamnog. U panelu
/// detalja je 56 i taman kao avatar administratora u top baru (u tamnoj temi siv).
class UserAvatar extends ConsumerWidget {
  const UserAvatar({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.photoUrl,
    this.large = false,
    this.selected = false,
  });

  final String firstName;
  final String lastName;
  final String? photoUrl;

  /// Avatar 56 u zaglavlju panela detalja.
  final bool large;

  /// Red tabele je odabran.
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final initials = [firstName, lastName].where((part) => part.isNotEmpty).map((part) => part[0]).join().toUpperCase();
    final (background, foreground) = switch ((large, selected)) {
      (true, _) => dark ? (scheme.outline, scheme.onSurface) : (scheme.inverseSurface, scheme.onInverseSurface),
      (_, true) => (context.torvinColors.cardDark, scheme.surfaceContainerLowest),
      _ => (scheme.primaryContainer, scheme.error),
    };
    final size = large ? AppConstants.detailsPanelIconSize : AppConstants.avatarSize;

    final url = photoUrl;
    final bytes = url == null ? null : ref.watch(userPhotoProvider(url)).value;

    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        initials,
        style: (large ? theme.textTheme.titleLarge : theme.textTheme.labelMedium)?.copyWith(
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
    if (bytes == null) {
      return placeholder;
    }

    return ClipOval(
      child: Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context) * 2).ceil(),
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
