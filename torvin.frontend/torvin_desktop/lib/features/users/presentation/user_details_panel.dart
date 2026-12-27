import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import '../../../shared/card_thumb.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/panel_transaction_row.dart';
import '../../../shared/system_admin.dart';
import '../../../shared/user_avatar.dart';
import '../data/user_providers.dart';
import '../data/user_response.dart';
import 'user_dialogs.dart';

/// Profil odabranog korisnika desno od tabele (2d): podaci, blokiranje ili aktivacija, a ispod kartice i
/// posljednje transakcije u dva taba.
class UserDetailsPanel extends ConsumerWidget {
  const UserDetailsPanel({super.key, required this.id, required this.onClose});

  final int id;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(userDetailProvider(id));

    return switch (detail) {
      AsyncData(:final value) => PanelCard(
        child: SingleChildScrollView(
          child: _Details(detail: value, onClose: onClose),
        ),
      ),
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(userDetailProvider(id)),
        onClose: onClose,
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }
}

/// Broj zadnjih transakcija ispod kartica u tabu "Kartice" (2d). Tab "Transakcije" ima sve koje vrati server.
const int _transactionsUnderCards = 3;

class _Details extends ConsumerStatefulWidget {
  const _Details({required this.detail, required this.onClose});

  final UserDetailResponse detail;
  final VoidCallback onClose;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  bool _showTransactions = false;

  UserResponse get _user => widget.detail.user;

  Future<void> _block() async {
    final notifier = ref.read(userDetailProvider(_user.id).notifier);
    final outcome = await showBlockUserDialog(context, user: _user, onBlock: notifier.block);
    if (mounted) {
      _finish(notifier, outcome, 'Korisnik ${_user.fullName} je blokiran.');
    }
  }

  Future<void> _activate() async {
    final notifier = ref.read(userDetailProvider(_user.id).notifier);
    final outcome = await showActivateUserDialog(context, user: _user, onActivate: notifier.activate);
    if (mounted) {
      _finish(notifier, outcome, 'Korisnik ${_user.fullName} je aktiviran.');
    }
  }

  void _finish(UserDetail notifier, DecisionOutcome outcome, String success) {
    switch (outcome) {
      case DecisionOutcome.decided:
        showTorvinSnackBar(context, success);
      case DecisionOutcome.failed:
        notifier.reload();
      case DecisionOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final detail = widget.detail;
    final user = detail.user;
    final lastLogin = user.lastLoginAt;
    final activateDisabled = detail.isBlockedBySystemAdmin && !ref.watch(isSystemAdminProvider)
        ? 'Korisnika je blokirao administrator sistema, pa ga aktivira samo on.'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppConstants.detailsPanelPadding),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  UserAvatar(firstName: user.firstName, lastName: user.lastName, photoKey: user.photoKey, large: true),
                  const SizedBox(width: AppConstants.detailsPanelIconGap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName, style: theme.textTheme.titleLarge),
                        const SizedBox(height: AppConstants.spacingXS),
                        StatusChip(label: user.status.label, tone: user.status.tone, compact: true),
                      ],
                    ),
                  ),
                  PanelCloseButton(onPressed: widget.onClose),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              InfoGrid(
                items: [
                  InfoItem('E-mail', user.email),
                  InfoItem('Telefon', user.phoneNumber ?? '—'),
                  InfoItem('Registrovan', DateFormatter.date(user.createdAt)),
                  InfoItem('Posljednja prijava', lastLogin == null ? 'Nikad' : DateFormatter.dateTimeComma(lastLogin)),
                  // Kursa nema, pa svaka valuta ima svoj zbir u svom redu
                  InfoItem(
                    'Ukupan balans',
                    detail.balances.isEmpty
                        ? MoneyFormatter.format(0)
                        : detail.balances
                              .map((balance) => MoneyFormatter.format(balance.total, currency: balance.currencyCode))
                              .join('\n'),
                    wide: true,
                    strong: true,
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              if (user.status == UserStatus.blocked)
                DisabledReason(
                  reason: activateDisabled,
                  child: OutlinedButton.icon(
                    onPressed: activateDisabled == null ? _activate : null,
                    icon: const Icon(LucideIcons.userCheck, size: AppConstants.detailsActionIconSize),
                    label: const Text('Aktiviraj'),
                  ),
                )
              else
                OutlinedButton.icon(
                  // Obrub i tekst u boji greške ("Blokiraj" u 2d), bez providnog sloja kao sva dugmad teme
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    overlayColor: Colors.transparent,
                    side: BorderSide(color: scheme.error),
                  ),
                  onPressed: _block,
                  icon: const Icon(LucideIcons.ban, size: AppConstants.detailsActionIconSize),
                  label: const Text('Blokiraj'),
                ),
            ],
          ),
        ),
        PanelTabs(
          labels: ['Kartice (${detail.cards.length})', 'Transakcije'],
          current: _showTransactions ? 1 : 0,
          onChanged: (index) => setState(() => _showTransactions = index == 1),
        ),
        if (_showTransactions)
          _TransactionList(user: user, transactions: detail.recentTransactions)
        else ...[
          _CardList(cards: detail.cards),
          if (detail.recentTransactions.isNotEmpty)
            _TransactionList(
              user: user,
              title: 'Posljednje transakcije',
              transactions: detail.recentTransactions.take(_transactionsUnderCards).toList(),
            ),
        ],
      ],
    );
  }
}

/// Kartice korisnika (2d): pločica u boji tipa, naziv i zadnje 4 cifre, mreža i istek, a desno balans i status.
class _CardList extends StatelessWidget {
  const _CardList({required this.cards});

  final List<CardResponse> cards;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w400,
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.detailsPanelPadding,
        vertical: AppConstants.spacingRow,
      ),
      child: cards.isEmpty
          ? Text('Korisnik još nema kartica.', style: theme.textTheme.bodySmall?.copyWith(color: secondary?.color))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, card) in cards.indexed) ...[
                  if (index > 0) const SizedBox(height: AppConstants.spacingSM),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSM),
                    child: Row(
                      children: [
                        CardThumb(card: card),
                        const SizedBox(width: AppConstants.spacingRow),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${card.name ?? card.cardTypeName} ${CardResponse.mask(card.last4Digits)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                              ),
                              Text(
                                '${CardThumb.networkLabel(card.network)} · ističe ${DateFormatter.cardExpiry(card.expiresAt)}',
                                style: secondary,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            MoneyText(card.balance, currency: card.currencyCode, style: theme.textTheme.titleSmall),
                            StatusLabel(
                              label: card.cardStatusName,
                              tone: CardAppearance.tone(card.cardStatusCode),
                              gap: AppConstants.cardStatusDotGap,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

/// Transakcije korisnika (2d): druga strana i datum lijevo, a iznos iz pogleda korisnika desno (primljeno zeleno s
/// plusom, poslano crveno s minusom).
class _TransactionList extends StatelessWidget {
  const _TransactionList({required this.user, required this.transactions, this.title});

  final UserResponse user;
  final List<AdminTransactionResponse> transactions;

  /// Naslov iznad liste ispod kartica; tab "Transakcije" ga nema.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    final text = theme.textTheme.bodySmall;
    final title = this.title;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.detailsPanelPadding,
        title == null ? AppConstants.spacingRow : AppConstants.spacingXS,
        AppConstants.detailsPanelPadding,
        AppConstants.spacingMD,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title,
              style: text?.copyWith(
                color: secondary,
                fontWeight: FontWeight.w600,
                height: AppConstants.detailsSectionTitleLineHeight / text.fontSize!,
              ),
            ),
            const SizedBox(height: AppConstants.spacingSM),
          ],
          if (transactions.isEmpty)
            Text('Korisnik još nema transakcija.', style: text?.copyWith(color: secondary))
          else
            for (final transaction in transactions)
              PanelTransactionRow(
                transaction: transaction,
                sent: !transaction.isTopUp && transaction.senderUserId == user.id,
              ),
        ],
      ),
    );
  }
}
