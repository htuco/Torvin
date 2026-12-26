import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../assistant/presentation/vin_avatar.dart';
import '../../assistant/presentation/vin_pose.dart';
import '../../../app/widgets/appear.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/profile_avatar.dart';
import '../../money_requests/data/money_request_providers.dart';
import '../../news/data/news_providers.dart';
import '../../standing_orders/data/standing_order_providers.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../data/dashboard_models.dart';
import '../data/dashboard_providers.dart';
import 'card_carousel.dart';
import 'dashboard_empty_states.dart';
import 'home_carousel.dart';
import 'progress_cards.dart';
import 'quick_actions.dart';
import 'services_grid.dart';

/// Pozdrav u zaglavlju po lokalnom satu uređaja (prikaz, ne vrijeme zapisa). Korisnik bez ijedne kartice dobija
/// "Dobro došli", kao 1d.
String greeting(DateTime now, {required bool isNewUser}) {
  if (isNewUser) {
    return 'Dobro došli';
  }
  final hour = now.hour;
  if (hour >= 4 && hour < 12) {
    return 'Dobro jutro';
  }
  if (hour >= 12 && hour < 18) {
    return 'Dobar dan';
  }
  return 'Dobro veče';
}

/// Početna (1b): ukupan balans s novostima, brze akcije, otvorene kartice, zadnje transakcije i usluge (sve osim novosti iz jednog poziva).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          // Bez Materialove sjene, jer je DS nema
          elevation: 0,
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
          // Greška osvježavanja je već u stanju providera (ekran greške), pa se ovdje samo ne propušta dalje
          onRefresh: () {
            // Brojevi u Uslugama (zahtjevi na čekanju, aktivni nalozi) nisu dio `/dashboard`, pa se osvježavaju posebno
            ref.invalidate(pendingReceivedCountProvider);
            ref.invalidate(activeStandingOrderCountProvider);
            ref.invalidate(latestNewsProvider);
            // Slika koja se nije učitala ostaje greška dok se ne zatraži ponovo
            ref.invalidate(newsImageProvider);
            return ref.refresh(dashboardProvider.future).then((_) {}, onError: (Object _) {});
          },
          child: ListView(
            // Povlačenje radi i kad je sadržaj kraći od ekrana (prazno stanje, greška)
            physics: const AlwaysScrollableScrollPhysics(),
            // Gore 8 kao u 1b. Bočni razmak imaju sekcije, a ne lista, da karusel ide do ivice ekrana
            padding: const EdgeInsets.only(
              top: AppConstants.spacingSM,
              bottom: AppConstants.spacingLG,
            ).withBottomInset(context),
            children: [
              _inset(_Header(isNewUser: dashboard.value?.isNewUser ?? false)),
              const SizedBox(height: AppConstants.spacingLG),
              ...dashboard.when(
                loading: () => [_inset(const SkeletonList(top: _BalanceSkeleton()))],
                error: (error, _) => [
                  // Lista već ima razmak za dock, pa ga stanje ne dodaje drugi put
                  MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: ErrorState.screen(
                      message: ApiException.messageOf(error),
                      onRetry: () => ref.invalidate(dashboardProvider),
                    ),
                  ),
                ],
                data: (data) => [for (final section in _sections(context, data)) Appear(child: section)],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
    child: child,
  );

  List<Widget> _sections(BuildContext context, DashboardResponse data) {
    const gap = SizedBox(height: AppConstants.homeSectionGap);
    return [
      HomeCarousel(balances: data.balances, cardCount: data.cards.length),
      const SizedBox(height: AppConstants.spacingLG),
      if (data.cards.isNotEmpty) ...[
        _inset(QuickActions(cards: data.cards)),
        const SizedBox(height: AppConstants.cardSectionGap),
        _inset(SectionHeader(title: 'Moje kartice', onSeeAll: () => context.go(AppRoutes.cards))),
        const SizedBox(height: AppConstants.cardSectionTitleGap),
        CardCarousel(cards: data.cards),
      ] else
        // Bez otvorene kartice nema slanja ni primanja, pa je jedina ponuđena akcija dodavanje (1d)
        _inset(
          AddCardPrompt(
            title: data.isNewUser ? 'Još nemate karticu' : 'Nemate otvorenu karticu',
            message: data.isNewUser
                ? 'Dodajte karticu i potvrdite je kodom iz emaila.'
                : 'Izgubljene, ukradene, istekle i zatvorene kartice su u tabu Kartice.',
            onAdd: () => context.push(AppRoutes.newCard),
          ),
        ),
      // Kartice napretka su između karusela i zadnjih transakcija, kao u 1b
      if (!data.isNewUser) ...[
        gap,
        _inset(ProgressCards(topSavingsGoal: data.topSavingsGoal, monthBudget: data.monthBudget)),
      ],
      gap,
      _inset(_RecentTransactions(transactions: data.recentTransactions)),
      if (!data.isNewUser) ...[gap, _inset(const ServicesGrid())],
    ];
  }
}

/// Kartica balansa dok se učitava, iste veličine kao strana karusela.
class _BalanceSkeleton extends StatelessWidget {
  const _BalanceSkeleton();

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppConstants.cardFaceMaxWidth),
      child: const AspectRatio(aspectRatio: AppConstants.homeSlideRatio, child: SkeletonBlock()),
    ),
  );
}

class _Header extends ConsumerWidget {
  const _Header({required this.isNewUser});

  final bool isNewUser;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(authControllerProvider).value;
    final firstName = session?.firstName ?? '';
    final lastName = session?.lastName ?? '';

    return Row(
      children: [
        // Ulaz u profil (dizajn v2: profil je na avataru)
        IconButton(
          tooltip: 'Profil',
          style: IconButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(AppConstants.greetingAvatarSize),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => context.push(AppRoutes.profile),
          icon: ProfileAvatar(firstName: firstName, lastName: lastName, size: AppConstants.greetingAvatarSize),
        ),
        const SizedBox(width: AppConstants.spacingRow),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${greeting(DateTime.now(), isNewUser: isNewUser)},',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              Text(
                '$firstName $lastName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge,
              ),
            ],
          ),
        ),
        // Ulaz u asistenta: umjesto dugmeta "Asistent" iz 1b je sam Vin, u mirovanju
        IconButton(
          tooltip: 'Vin',
          style: IconButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(AppConstants.greetingAvatarSize),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => context.push(AppRoutes.assistant),
          icon: const VinAvatar(state: VinState.idle, size: AppConstants.greetingAvatarSize, headOnly: true),
        ),
      ],
    );
  }
}

class _RecentTransactions extends StatelessWidget {
  const _RecentTransactions({required this.transactions});

  /// Koliko zadnjih transakcija stane na Početnu.
  static const int _count = 5;

  final List<TransactionResponse> transactions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Posljednje transakcije',
          onSeeAll: transactions.isEmpty ? null : () => context.go(AppRoutes.transactions),
        ),
        const SizedBox(height: AppConstants.cardSectionTitleGap),
        if (transactions.isEmpty) const NoTransactionsCard() else _groups(context),
      ],
    );
  }

  /// Jedan kontejner s grupama po lokalnom danu.
  Widget _groups(BuildContext context) {
    final theme = Theme.of(context);
    final days = <String, List<TransactionResponse>>{};
    for (final transaction in transactions.take(_count)) {
      days.putIfAbsent(DateFormatter.dayHeader(transaction.createdAt), () => []).add(transaction);
    }
    // Jedno dijete panela, pa između grupa nema razdjelnika
    return DetailsPanel.list(
      padding: AppConstants.homeListPadding,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final MapEntry(key: day, value: items) in days.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppConstants.spacingMD,
                  AppConstants.spacingRow,
                  AppConstants.spacingMD,
                  AppConstants.sidebarItemGap,
                ),
                child: Text(
                  day.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final transaction in items)
                TransactionTile(
                  transaction: transaction,
                  date: TransactionTileDate.direction,
                  onTap: () => context.push(AppRoutes.transactionDetails(transaction.id)),
                ),
            ],
          ],
        ),
      ],
    );
  }
}
