import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../features/profile/data/profile_providers.dart';
import 'initials_avatar.dart';

/// Moj avatar: profilna slika, a dok je nema (ili se ne učita) inicijali.
class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.size,
    this.initialsSize,
  });

  final String firstName;
  final String lastName;
  final double size;
  final double? initialsSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(profileProvider).value?.photoUrl;
    final bytes = url == null ? null : ref.watch(userPhotoProvider(url)).value;
    final initials = InitialsAvatar(
      firstName: firstName,
      lastName: lastName,
      size: size,
      initialsSize: initialsSize,
      currentUser: true,
    );
    if (bytes == null) {
      return initials;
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
        errorBuilder: (_, _, _) => initials,
      ),
    );
  }
}
