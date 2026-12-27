import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'initials_avatar.dart';

/// Avatar osobe: profilna slika po ključu (`photoKey`), a dok je nema (ili se ne učita) inicijali.
class PhotoAvatar extends ConsumerWidget {
  const PhotoAvatar({
    super.key,
    required this.photoKey,
    required this.firstName,
    required this.lastName,
    this.size = AppConstants.listIconBox,
    this.initialsSize,
    this.currentUser = false,
    this.selected = false,
    this.placeholder,
  });

  final String? photoKey;
  final String firstName;
  final String lastName;
  final double size;
  final double? initialsSize;
  final bool currentUser;

  /// Izabran omiljeni u formi slanja: inicijali su puni primarni, a slika dobije primarni obrub.
  final bool selected;

  /// Umjesto kruga s inicijalima, dok slike nema ili se ne učita.
  final Widget? placeholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = photoKey;
    final bytes = url == null ? null : ref.watch(userPhotoProvider(url)).value;
    final initials =
        placeholder ??
        InitialsAvatar(
          firstName: firstName,
          lastName: lastName,
          size: size,
          initialsSize: initialsSize,
          currentUser: currentUser,
          selected: selected,
        );
    if (bytes == null) {
      return initials;
    }

    final photo = ClipOval(
      child: Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context) * 2).ceil(),
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => initials,
      ),
    );
    if (!selected) {
      return photo;
    }

    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.primary, width: AppConstants.borderWidthMedium),
      ),
      child: photo,
    );
  }
}
