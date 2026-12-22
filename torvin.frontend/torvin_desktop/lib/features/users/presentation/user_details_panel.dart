import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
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
      AsyncError(:final error) => PanelCard(
        child: ErrorState(
          title: 'Detalji nisu učitani',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(userDetailProvider(id)),
        ),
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
                  UserAvatar(firstName: user.firstName, lastName: user.lastName, large: true),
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
                OutlinedButton.icon(
                  onPressed: _activate,
                  icon: const Icon(LucideIcons.userCheck, size: AppConstants.detailsActionIconSize),
                  label: const Text('Aktiviraj'),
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
        _Tabs(
          cardCount: detail.cards.length,
          showTransactions: _showTransactions,
          onChanged: (value) => setState(() => _showTransactions = value),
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

/// Tabovi "Kartice (n)" i "Transakcije" (2d): aktivan je 600 u boji greške s crtom 2 primarne ispod, a neaktivan
/// 500 sekundaran.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.cardCount, required this.showTransactions, required this.onChanged});

  final int cardCount;
  final bool showTransactions;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.detailsPanelPadding),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          _Tab(label: 'Kartice ($cardCount)', active: !showTransactions, onTap: () => onChanged(false)),
          const SizedBox(width: AppConstants.detailsTabGap),
          _Tab(label: 'Transakcije', active: showTransactions, onTap: () => onChanged(true)),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: AppConstants.detailsTabPadding,
        // Crta preko donjeg ruba (kao inset sjena u 2d), da aktivan tab ne bude viši od neaktivnog
        foregroundDecoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? scheme.primary : Colors.transparent,
              width: AppConstants.detailsTabIndicator,
            ),
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? scheme.error : scheme.onSurfaceVariant,
          ),
        ),
      ),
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
    final colors = context.torvinColors;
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
                        Container(
                          width: AppConstants.cardThumbWidth,
                          height: AppConstants.cardThumbHeight,
                          decoration: BoxDecoration(
                            color: CardAppearance.isLocked(card.cardStatusCode)
                                ? colors.cardBlocked
                                : CardAppearance.color(colors, card.cardTypeId),
                            borderRadius: BorderRadius.circular(AppConstants.radiusGrid),
                          ),
                        ),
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
                                '${_networkLabel(card.network)} · ističe ${DateFormatter.cardExpiry(card.expiresAt)}',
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

  /// Mreža kako je piše 2d: "VISA" velikim slovima, a "Mastercard" kao naziv.
  static String _networkLabel(CardNetwork network) => switch (network) {
    CardNetwork.visa => 'VISA',
    CardNetwork.mastercard => 'Mastercard',
  };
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
    final colors = context.torvinColors;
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
              _TransactionRow(transaction: transaction, sent: transaction.senderUserId == user.id, colors: colors),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.transaction, required this.sent, required this.colors});

  final AdminTransactionResponse transaction;

  /// Korisnik je pošiljalac, pa je iznos trošak.
  final bool sent;
  final TorvinColors colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodySmall;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSM),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.colorScheme.surfaceContainerHigh)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: sent ? transaction.receiver : transaction.sender,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  TextSpan(
                    text: ' · ${DateFormatter.date(transaction.createdAt)}',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text,
            ),
          ),
          Text(
            MoneyFormatter.format(
              sent ? -transaction.amount : transaction.amount,
              currency: transaction.currencyCode,
              signed: true,
            ),
            style: text?.copyWith(fontWeight: FontWeight.w600, color: sent ? colors.errorText : colors.successText),
          ),
        ],
      ),
    );
  }
}
