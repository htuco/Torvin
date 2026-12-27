import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filters.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/search_field.dart';
import '../../../app/widgets/tab_header.dart';
import '../../news/presentation/news_list.dart';
import '../data/notification_providers.dart';
import '../data/notification_response.dart';
import 'notification_target.dart';
import 'notification_tile.dart';

/// Tab Obavijesti: moje notifikacije, najnovija prva, s pretragom, filterom Sve / Nepročitane i "Označi sve" u zaglavlju. Dodir
/// označi notifikaciju pročitanom i otvori njen ekran. Broj na tabu osvježava polling (30 s), a kad poller javi
/// novu, i otvorena lista se učita iznova. Segment Novosti prikazuje obavijesti administracije.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _search = TextEditingController();
  String _fts = '';
  bool _unreadOnly = false;
  bool _news = false;
  bool _busy = false;

  /// Otvaranje traje dok server ne označi obavijest, pa drugi dodir u tom vremenu ne otvara ekran još jednom.
  bool _opening = false;

  NotificationFilter get _filter => (unreadOnly: _unreadOnly, fts: _fts);

  NotificationPoller get _poller => ref.read(notificationPollerProvider.notifier);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Liste svih filtera, jer se pročitanost mijenja u svakoj.
  void _refreshList() => ref.invalidate(notificationListProvider);

  Future<void> _open(NotificationResponse notification) async {
    if (_opening) {
      return;
    }
    _opening = true;
    try {
      await _markAndOpen(notification);
    } finally {
      _opening = false;
    }
  }

  Future<void> _markAndOpen(NotificationResponse notification) async {
    if (!notification.isRead) {
      try {
        await _poller.markRead(notification.id);
        if (mounted) {
          _refreshList();
        }
      } on ApiException catch (error) {
        // Ekran se ipak otvara, a obavijest ostaje nepročitana dok se ne označi
        if (mounted) {
          showTorvinSnackBar(context, error.message, isError: true);
        }
      }
    }

    final route = notificationRoute(notification);
    if (route != null && mounted) {
      await context.push(route);
    }
  }

  Future<void> _markAllRead() async {
    setState(() => _busy = true);
    try {
      await _poller.markAllRead();
      if (mounted) {
        showTorvinSnackBar(context, 'Sve obavijesti su označene kao pročitane.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) {
        _refreshList();
        setState(() => _busy = false);
      }
    }
  }

  /// Broj i lista. Kad broj poraste, listu je već učitao `ref.listen`, pa se ne traži dva puta.
  Future<void> _pullToRefresh() async {
    final before = ref.read(notificationPollerProvider);
    await _poller.refresh();
    if (!mounted) {
      return;
    }
    if (ref.read(notificationPollerProvider) <= before) {
      _refreshList();
    }
    await ref.read(notificationListProvider(_filter).future);
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = ref.watch(notificationPollerProvider);
    final notifications = ref.watch(notificationListProvider(_filter));

    // Polling je javio novu obavijest, pa se i otvorena lista učita iznova
    ref.listen(notificationPollerProvider, (previous, next) {
      if (previous != null && next > previous) {
        _refreshList();
      }
    });

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabHeader(
              title: 'Obavijesti',
              // Bez nepročitanih nema šta označiti, pa je dugme sivo. Na segmentu Novosti je skriveno, ali drži mjesto,
              // da segment ne skoči
              action: Visibility(
                visible: !_news,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: TextButton(
                  onPressed: unreadCount == 0 || _busy ? null : _markAllRead,
                  child: const Text('Označi sve'),
                ),
              ),
            ),
            TorvinSegmented<bool>(
              options: const [('Notifikacije', false), ('Novosti', true)],
              selected: _news,
              onSelected: (news) => setState(() {
                _news = news;
                // Polje se uklanja i otkazuje pretragu koja još čeka, a tekst u njemu ostaje
                _fts = _search.text.trim();
              }),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            if (_news)
              const Expanded(child: NewsList())
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
                child: SearchField.list(
                  controller: _search,
                  hint: 'Naslov ili tekst',
                  onSearch: (text) => setState(() => _fts = text),
                ),
              ),
              const SizedBox(height: AppConstants.spacingMD),
              TorvinSegmented<bool>(
                options: const [('Sve', false), ('Nepročitane', true)],
                selected: _unreadOnly,
                onSelected: (unreadOnly) => setState(() => _unreadOnly = unreadOnly),
              ),
              const SizedBox(height: AppConstants.filterSheetGap),
              Expanded(
                child: notifications.when(
                  loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
                  error: (error, _) => _state(
                    ErrorState.screen(
                      title: 'Obavijesti se nisu učitale',
                      message: ApiException.messageOf(error),
                      onRetry: () => ref.invalidate(notificationListProvider(_filter)),
                    ),
                  ),
                  data: (page) => page.items.isEmpty ? _state(_empty()) : _list(page),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Stanje preko ekrana stoji iznad dna sadržaja taba (16), kao historija (1r).
  static Widget _state(Widget state) => Padding(
    padding: const EdgeInsets.only(bottom: AppConstants.spacingMD),
    child: state,
  );

  Widget _empty() {
    if (_fts.isNotEmpty) {
      return EmptyState.screen(
        icon: LucideIcons.searchX,
        title: 'Nema rezultata',
        message: _unreadOnly
            ? 'Nijedna nepročitana obavijest ne odgovara pretrazi.'
            : 'Nijedna obavijest ne odgovara pretrazi.',
        actionLabel: 'Ukloni filtere',
        onAction: () => setState(() {
          _search.clear();
          _fts = '';
          _unreadOnly = false;
        }),
        actionStyle: EmptyStateAction.outlined,
      );
    }
    if (_unreadOnly) {
      return EmptyState.screen(
        icon: LucideIcons.checkCheck,
        title: 'Nema nepročitanih obavijesti',
        message: 'Sve obavijesti su pročitane.',
        actionLabel: 'Prikaži sve',
        onAction: () => setState(() => _unreadOnly = false),
        actionStyle: EmptyStateAction.outlined,
      );
    }

    return const EmptyState.screen(
      icon: LucideIcons.bell,
      title: 'Još nema obavijesti',
      message: 'Ovdje stižu uplate, zahtjevi za novac, odluke o poništenju i promjene na karticama.',
    );
  }

  Widget _list(PagedList<NotificationResponse> page) {
    return RefreshIndicator(
      // Bez Materialove sjene, jer je DS nema
      elevation: 0,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      onRefresh: _pullToRefresh,
      child: LoadMoreListener(
        onLoadMore: () => ref.read(notificationListProvider(_filter).notifier).loadMore(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppConstants.spacingLG,
            0,
            AppConstants.spacingLG,
            AppConstants.spacingMD,
          ).withBottomInset(context),
          children: [
            DetailsPanel.list(
              children: [
                for (final notification in page.items)
                  NotificationTile(notification: notification, onTap: () => _open(notification)),
              ],
            ),
            PagedListFooter(
              page: page,
              title: 'Starije obavijesti se nisu učitale',
              onRetry: () => ref.read(notificationListProvider(_filter).notifier).loadMore(),
            ),
          ],
        ),
      ),
    );
  }
}
