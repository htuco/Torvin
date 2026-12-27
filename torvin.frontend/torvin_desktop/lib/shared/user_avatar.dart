import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_transaction_response.dart';

/// Krug s profilnom slikom, a bez nje s inicijalima korisnika (2d). U tabeli je 32 u tintu primarne, a odabran red ga ima tamnog. U panelu
/// detalja je 56 i taman kao avatar administratora u top baru (u tamnoj temi siv).
class UserAvatar extends ConsumerWidget {
  const UserAvatar({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.photoKey,
    this.large = false,
    this.selected = false,
    this.small = false,
    this.placeholder,
  });

  final String firstName;
  final String lastName;
  final String? photoKey;

  /// Avatar 56 u zaglavlju panela detalja.
  final bool large;

  /// Avatar 20 uz ime u redu (`PersonName`).
  final bool small;

  /// Umjesto kruga s inicijalima, dok slike nema ili se ne učita.
  final Widget? placeholder;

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
    final size = large
        ? AppConstants.detailsPanelIconSize
        : small
        ? AppConstants.personAvatarSize
        : AppConstants.avatarSize;

    final url = photoKey;
    final bytes = url == null ? null : ref.watch(userPhotoProvider(url)).value;

    final placeholder =
        this.placeholder ??
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Text(
            initials,
            style: (large ? theme.textTheme.titleLarge : theme.textTheme.labelMedium)?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: small ? AppConstants.personInitialsSize : null,
              letterSpacing: small ? 0 : null,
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

/// Ime osobe s malom slikom ispred, svuda gdje je osoba samo tekst u redu (tabela, red podataka, historija).
class PersonName extends StatelessWidget {
  const PersonName({super.key, required this.name, required this.photoKey, required this.child, this.selected = false});

  /// "Ime Prezime", za inicijale kad slike nema.
  final String name;
  final String? photoKey;

  /// Tekst sa stilom mjesta na kojem stoji.
  final Widget child;

  /// Red tabele je odabran.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final words = name.split(' ');
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < AppConstants.personAvatarMinWidth
          ? child
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppConstants.personAvatarGap,
              children: [
                UserAvatar(
                  firstName: words.first,
                  lastName: words.length > 1 ? words.last : '',
                  photoKey: photoKey,
                  small: true,
                  selected: selected,
                ),
                Flexible(child: child),
              ],
            ),
    );
  }
}

/// Učesnik transakcije sa slikom. Dopunu šalje administrator bez imena, pa ona slike nema.
class TransactionPerson extends StatelessWidget {
  const TransactionPerson({
    super.key,
    required this.transaction,
    required this.sender,
    required this.child,
    this.selected = false,
  });

  final AdminTransactionResponse transaction;

  /// Pošiljalac, a inače primalac.
  final bool sender;
  final Widget child;

  /// Red tabele je odabran.
  final bool selected;

  @override
  Widget build(BuildContext context) => sender && transaction.isTopUp
      ? child
      : PersonName(
          name: sender ? transaction.sender : transaction.receiver,
          photoKey: sender ? transaction.senderPhotoKey : transaction.receiverPhotoKey,
          selected: selected,
          child: child,
        );
}
