import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/photo_avatar.dart';
import '../../recipients/data/recipient_providers.dart';
import '../../reversals/presentation/reversal_section.dart';
import '../data/transaction_providers.dart';
import 'transaction_category_field.dart';

/// Detalji jedne moje transakcije iz mog pogleda (poslano ili primljeno). ID-evi se ne prikazuju, a za podršku je
/// tu referentni broj. Prenos između mojih kartica pokazuje obje kartice umjesto druge strane, a dopuna razlog
/// administratora, oboje bez omiljenih. Moja poslana transakcija drugom korisniku ima i poništenje, a moj trošak i kategoriju za budžet.
class TransactionDetailsScreen extends ConsumerWidget {
  const TransactionDetailsScreen({super.key, required this.transactionId});

  final int transactionId;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna (1p).
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transaction = ref.watch(transactionProvider(transactionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Detalji transakcije')),
      body: transaction.when(
        loading: () => const SkeletonList(blocks: 1, padding: _padding),
        error: (error, _) => ErrorState.screen(
          title: 'Transakcija se nije učitala',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(transactionProvider(transactionId)),
        ),
        data: (transaction) => _Details(transaction: transaction),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.transaction});

  final TransactionResponse transaction;

  @override
  Widget build(BuildContext context) {
    final myCard = transaction.myCardLast4Digits;
    final otherCard = transaction.counterpartyCardLast4Digits;
    final note = transaction.note;
    final category = transaction.transactionCategoryName;
    final categoryEditable = TransactionCategoryField.appliesTo(transaction);
    final sent = transaction.direction == TransactionDirection.sent;
    final own = transaction.isOwnCardTransfer;
    final hasCounterparty = !own && !transaction.isTopUp;

    return ListView(
      padding: TransactionDetailsScreen._padding.withBottomInset(context),
      children: [
        _Header(transaction: transaction),
        const SizedBox(height: AppConstants.spacingMD),
        // Smjer se ne piše posebno: kaže ga predznak iznosa i labele "Sa kartice" / "Na karticu"
        DetailsPanel(
          children: [
            DetailsRow.text(
              icon: LucideIcons.calendarClock,
              label: 'Datum i vrijeme',
              text: DateFormatter.dateTimeComma(transaction.createdAt),
            ),
            DetailsRow.text(icon: LucideIcons.arrowLeftRight, label: 'Tip', text: transaction.transactionTypeName),
            if (myCard != null)
              DetailsRow.text(
                icon: LucideIcons.creditCard,
                label: sent ? 'Sa kartice' : 'Na karticu',
                text: CardResponse.mask(myCard),
              ),
            if (hasCounterparty)
              DetailsRow.text(
                icon: LucideIcons.user,
                label: sent ? 'Primalac' : 'Pošiljalac',
                text: transaction.counterpartyName,
              ),
            if (otherCard != null)
              DetailsRow.text(
                icon: LucideIcons.creditCard,
                label: switch ((own, sent)) {
                  (true, true) => 'Na karticu',
                  (true, false) => 'Sa kartice',
                  (false, true) => 'Kartica primaoca',
                  (false, false) => 'Kartica pošiljaoca',
                },
                text: CardResponse.mask(otherCard),
              ),
            if (note != null)
              DetailsRow.text(
                icon: LucideIcons.messageSquare,
                label: transaction.isTopUp ? 'Razlog' : 'Napomena',
                text: note,
              ),
            // Kategoriju troška pokazuje polje ispod panela, gdje se i mijenja
            if (category != null && !categoryEditable)
              DetailsRow.text(icon: LucideIcons.tag, label: 'Kategorija', text: category),
            DetailsRow.text(icon: LucideIcons.hash, label: 'Referenca', text: transaction.referenceNumber),
          ],
        ),
        if (categoryEditable) ...[
          const SizedBox(height: AppConstants.spacingMD),
          TransactionCategoryField(transaction: transaction),
        ],
        if (hasCounterparty) ...[
          const SizedBox(height: AppConstants.spacingMD),
          _AddFavorite(transaction: transaction),
        ],
        if (ReversalSection.appliesTo(transaction)) ...[
          const SizedBox(height: AppConstants.spacingMD),
          ReversalSection(transaction: transaction),
        ],
      ],
    );
  }
}

/// Zaglavna kartica (1p): avatar 56, ime 15/500, iznos 32/40 i status, s razmakom 8. Prenos između mojih kartica ima
/// ikonu prenosa umjesto avatara, naziv tipa umjesto imena i iznos bez predznaka, jer ukupan balans ne mijenja. Dopuna
/// ima zelenu ikonu, naziv tipa i priliv.
class _Header extends StatelessWidget {
  const _Header({required this.transaction});

  final TransactionResponse transaction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const gap = SizedBox(height: AppConstants.spacingSM);
    final own = transaction.isOwnCardTransfer;
    final topUp = transaction.isTopUp;
    final colors = context.torvinColors;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingLG, horizontal: AppConstants.spacingMD),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      child: Column(
        children: [
          if (own || topUp)
            Container(
              width: AppConstants.transactionAvatarSize,
              height: AppConstants.transactionAvatarSize,
              decoration: BoxDecoration(
                color: topUp ? colors.successTint : scheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(
                topUp ? LucideIcons.plus : LucideIcons.arrowLeftRight,
                size: AppConstants.actionTileIconSize,
                color: topUp ? colors.successChip : scheme.onSurface,
              ),
            )
          else
            PhotoAvatar(
              photoKey: transaction.counterpartyPhotoKey,
              firstName: transaction.counterpartyFirstName,
              lastName: transaction.counterpartyLastName,
              size: AppConstants.transactionAvatarSize,
              initialsSize: AppConstants.transactionInitialsSize,
            ),
          gap,
          Text(
            transaction.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
          gap,
          MoneyText(
            own ? transaction.amount : transaction.signedAmount,
            currency: transaction.currencyCode,
            signed: !own,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: AppConstants.transactionAmountSize,
              height: AppConstants.transactionAmountLineHeight / AppConstants.transactionAmountSize,
            ),
          ),
          gap,
          StatusChip(
            label: transaction.transactionStatusName,
            tone: TransactionAppearance.tone(transaction.transactionStatusCode),
          ),
        ],
      ),
    );
  }
}

/// "Dodaj u omiljene" za drugu stranu. Kad je već među omiljenim, dugme je onemogućeno uz razlog. Dok provjera
/// traje ili kad ne uspije, dugme je dostupno, a duplikat i tako odbija server.
class _AddFavorite extends ConsumerStatefulWidget {
  const _AddFavorite({required this.transaction});

  final TransactionResponse transaction;

  @override
  ConsumerState<_AddFavorite> createState() => _AddFavoriteState();
}

class _AddFavoriteState extends ConsumerState<_AddFavorite> {
  /// Isto kao `FavoriteRecipientService.AlreadyFavorite` na backendu.
  static const String alreadyFavorite = 'Primalac je već među omiljenim.';

  bool _busy = false;

  FavoriteCheck get _check =>
      (userId: widget.transaction.counterpartyUserId, lastName: widget.transaction.counterpartyLastName);

  Future<void> _add() async {
    setState(() => _busy = true);
    try {
      await ref.read(recipientsRepositoryProvider).addFavorite(widget.transaction.counterpartyUserId);
      if (mounted) {
        showTorvinSnackBar(context, 'Dodano u omiljene: ${widget.transaction.counterpartyName}.');
      }
    } on ApiException catch (error) {
      // Server javlja razlog kao grešku polja ("Primalac nije pronađen."), a opšta poruka je samo
      // "Podaci nisu ispravni."
      if (mounted) {
        showTorvinSnackBar(context, error.fieldError('recipientUserId') ?? error.message, isError: true);
      }
    } finally {
      if (mounted) {
        refreshFavorites(ref);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFavorite = ref.watch(isFavoriteProvider(_check)).value ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: isFavorite || _busy ? null : _add,
          icon: const Icon(LucideIcons.star, size: AppConstants.iconSize),
          label: const Text('Dodaj u omiljene'),
        ),
        if (isFavorite) ...[const SizedBox(height: AppConstants.spacingSM), const InfoNote(alreadyFavorite)],
      ],
    );
  }
}
