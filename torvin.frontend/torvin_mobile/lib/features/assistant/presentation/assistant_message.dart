import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/photo_avatar.dart';
import '../../cards/presentation/virtual_card_view.dart';
import '../../dashboard/data/dashboard_providers.dart';
import '../../recipients/data/recipient_models.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../data/assistant_models.dart';
import '../data/assistant_providers.dart';
import 'vin_avatar.dart';

/// Poruka razgovora: korisnikova desno u primarnoj boji, a Vinova lijevo uz malu glavu. Ispod Vinovog odgovora su
/// kartice, transakcije i omiljeni primaoci na osnovu kojih je nastao, nacrtani kao u ostatku aplikacije.
class AssistantMessage extends StatelessWidget {
  const AssistantMessage.user(this.text, {super.key})
      : fromUser = true,
        sources = const [];

  const AssistantMessage.vin(this.text, {super.key, this.sources = const []}) : fromUser = false;

  /// Uvučenost sadržaja ispod Vinovog oblačića: glava i razmak do nje.
  static const double indent = VinHead.size + AppConstants.spacingSM;

  final String text;
  final bool fromUser;
  final List<AssistantSource> sources;

  /// Model ponekad piše markdown iako mu je rečeno da ne piše, pa se zvjezdice uklone, a crtice postanu tačke.
  static String plain(String text) =>
      text.replaceAll('**', '').replaceAll(RegExp(r'^\s*[-*]\s+', multiLine: true), '• ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bubble = Container(
      padding: const EdgeInsets.all(AppConstants.spacingMD),
      decoration: BoxDecoration(
        color: fromUser ? scheme.primary : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: fromUser ? null : Border.all(color: scheme.outlineVariant),
        boxShadow: fromUser ? null : const [AppConstants.cardShadow],
      ),
      child: Text(
        fromUser ? text : plain(text),
        style: theme.textTheme.bodyLarge?.copyWith(color: fromUser ? scheme.onPrimary : null),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingRow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: fromUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fromUser)
                const SizedBox(width: AppConstants.spacingXL)
              else ...[
                const VinHead(),
                const SizedBox(width: AppConstants.spacingSM),
              ],
              Flexible(child: bubble),
              if (!fromUser) const SizedBox(width: AppConstants.spacingLG),
            ],
          ),
          if (sources.isNotEmpty)
            Padding(padding: const EdgeInsets.only(left: indent), child: _Sources(sources)),
        ],
      ),
    );
  }
}

/// "Na osnovu:": kartice jedna do druge, transakcije i primaoci kao liste (duža lista se prikaže tek na zahtjev). Dodir otvara zapis.
/// Izvor koji aplikacija nema (starija poruka, neuspio poziv) ostaje tekst koji je poslao server, osim primaoca.
class _Sources extends ConsumerStatefulWidget {
  const _Sources(this.sources);

  static const int shown = 3;

  final List<AssistantSource> sources;

  @override
  ConsumerState<_Sources> createState() => _SourcesState();
}

class _SourcesState extends ConsumerState<_Sources> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    bool has(String type) => widget.sources.any((source) => source.type == type && source.id != null);
    final cardsById = has(AssistantSourceTypes.card) ? ref.watch(chatCardsProvider) : null;
    final transactionsById = has(AssistantSourceTypes.transaction) ? ref.watch(chatTransactionsProvider) : null;

    final recipientsById = has(AssistantSourceTypes.recipient) ? ref.watch(chatRecipientsProvider) : null;

    final recipientMap = recipientsById?.value ?? const <int, FavoriteRecipientResponse>{};
    final recipients = <FavoriteRecipientResponse>[];
    final cardMap = cardsById?.value ?? const <int, CardResponse>{};
    final transactionMap = transactionsById?.value ?? const <int, TransactionResponse>{};
    final cards = <CardResponse>[];
    final transactions = <TransactionResponse>[];
    final rest = <AssistantSource>[];
    for (final source in widget.sources) {
      final card = source.type == AssistantSourceTypes.card ? cardMap[source.id] : null;
      final transaction = source.type == AssistantSourceTypes.transaction ? transactionMap[source.id] : null;
      final recipient = source.type == AssistantSourceTypes.recipient ? recipientMap[source.id] : null;
      if (card != null) {
        cards.add(card);
      } else if (recipient != null) {
        recipients.add(recipient);
      } else if (transaction != null) {
        transactions.add(transaction);
      } else if (source.type != AssistantSourceTypes.recipient) {
        // Uklonjen omiljeni se preskače: opis mu je za svakog isti i ništa ne govori
        rest.add(source);
      }
    }
    // Skeleton samo dok zapisa još nema: pri osvježavanju ostaje ono što je već nacrtano
    bool waiting(AsyncValue<Object>? value) => value != null && value.isLoading && !value.hasValue;
    final loading = waiting(cardsById) || waiting(transactionsById) || waiting(recipientsById);
    final error = cardsById?.error ?? transactionsById?.error ?? recipientsById?.error;
    final hidden = transactions.length - _Sources.shown;
    final restHidden = rest.length - _Sources.shown;
    final recipientsHidden = recipients.length - _Sources.shown;
    final more = [hidden, restHidden, recipientsHidden].fold(0, (sum, count) => sum + math.max(count, 0));

    // Svi izvori mogu biti uklonjeni primaoci, pa ne ostaje ni naslov
    if (!loading && error == null && cards.isEmpty && recipients.isEmpty && transactions.isEmpty && rest.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppConstants.spacingRow),
        Text('Na osnovu:', style: muted),
        const SizedBox(height: AppConstants.spacingSM),
        if (loading)
          const SkeletonPanel()
        else ...[
          if (cards.isNotEmpty) _cards(cards),
          if (recipients.isNotEmpty) ...[
            if (cards.isNotEmpty) const SizedBox(height: AppConstants.spacingRow),
            DetailsPanel.list(
              children: [
                for (final recipient in _all ? recipients : recipients.take(_Sources.shown)) _RecipientRow(recipient),
              ],
            ),
          ],
          if (transactions.isNotEmpty) ...[
            if (cards.isNotEmpty || recipients.isNotEmpty) const SizedBox(height: AppConstants.spacingRow),
            DetailsPanel.list(
              children: [
                for (final transaction in _all ? transactions : transactions.take(_Sources.shown))
                  TransactionTile(
                    transaction: transaction,
                    date: TransactionTileDate.recent,
                    onTap: () => context.push(AppRoutes.transactionDetails(transaction.id)),
                  ),
              ],
            ),
          ],
          for (final source in _all ? rest : rest.take(_Sources.shown))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingXS),
              child: Text('${source.type}: ${source.description}', style: muted),
            ),
          if (error != null) InfoNote('Prikaz se nije učitao. ${ApiException.messageOf(error)}'),
          if (!_all && more > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text('još $more'),
              ),
            ),
        ],
      ],
    );
  }

  Widget _cards(List<CardResponse> cards) {
    final hideBalance = ref.watch(amountsHiddenProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Na užem ekranu kartica se smanji, da nijedna nije odrezana
        final width = math.min(AppConstants.carouselCardWidth, constraints.maxWidth);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: AppConstants.spacingRow),
                SizedBox(
                  width: width,
                  child: InkWell(
                    onTap: () => context.push(AppRoutes.cardDetails(cards[i].id)),
                    borderRadius: BorderRadius.circular(AppConstants.radiusCard),
                    child: VirtualCardView(card: cards[i], showName: true, hideBalance: hideBalance),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Omiljeni primalac ispod odgovora: dodir otvara slanje novca, kao u listi omiljenih.
class _RecipientRow extends StatelessWidget {
  const _RecipientRow(this.recipient);

  final FavoriteRecipientResponse recipient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final username = '@${recipient.username}';

    return InkWell(
      onTap: () => context.push(AppRoutes.newTransaction, extra: Recipient.fromFavorite(recipient)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingSM),
        child: Row(
          children: [
            PhotoAvatar(photoKey: recipient.photoKey, firstName: recipient.firstName, lastName: recipient.lastName),
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(recipient.displayName, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
                  Text(
                    recipient.nickname == null ? username : '${recipient.fullName} · $username',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.send, size: AppConstants.iconSize, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// Vin sprema odgovor: tri tačke koje pulsiraju jedna za drugom. Uz smanjeno kretanje miruju.
class TypingBubble extends StatefulWidget {
  const TypingBubble({super.key});

  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble> with SingleTickerProviderStateMixin {
  static const double _dot = 8;

  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingRow),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const VinHead(),
          const SizedBox(width: AppConstants.spacingSM),
          Semantics(
            label: 'Vin piše',
            child: Container(
              padding: const EdgeInsets.all(AppConstants.spacingMD),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppConstants.radiusCard),
                border: Border.all(color: scheme.outlineVariant),
                boxShadow: const [AppConstants.cardShadow],
              ),
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: AppConstants.spacingXS),
                      _buildDot(scheme, i),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(ColorScheme scheme, int index) {
    // Svaka tačka kasni petinu kruga za prethodnom, pa puls putuje slijeva nadesno
    final phase = (_pulse.value - index * 0.2) % 1;
    final lift = phase < 0.5 ? Curves.easeInOut.transform(1 - (phase * 4 - 1).abs()) : 0.0;
    return Transform.scale(
      scale: 1 + 0.4 * lift,
      child: Container(
        width: _dot,
        height: _dot,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(scheme.onSurfaceVariant, scheme.primary, lift),
        ),
      ),
    );
  }
}
