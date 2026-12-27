import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/profile/data/profile_providers.dart';
import 'photo_avatar.dart';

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
  Widget build(BuildContext context, WidgetRef ref) => PhotoAvatar(
    photoKey: ref.watch(profileProvider).value?.photoKey,
    firstName: firstName,
    lastName: lastName,
    size: size,
    initialsSize: initialsSize,
    currentUser: true,
  );
}
