import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/search_field.dart';
import '../data/news_providers.dart';
import 'news_tile.dart';

/// Segment News na ekranu Obavijesti: pretraga po naslovu i lista objavljenih obavijesti.
class NewsList extends ConsumerStatefulWidget {
  const NewsList({super.key});

  @override
  ConsumerState<NewsList> createState() => _NewsListState();
}

class _NewsListState extends ConsumerState<NewsList> {
  String _fts = '';

  @override
  Widget build(BuildContext context) {
    final news = ref.watch(newsFeedProvider(_fts));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
          child: SearchField(label: 'Pretraga', hint: 'Naslov', onSearch: (text) => setState(() => _fts = text)),
        ),
        const SizedBox(height: AppConstants.spacingMD),
        Expanded(
          child: news.when(
            loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
            error: (error, _) => _state(
              ErrorState.screen(
                title: 'Novosti se nisu učitale',
                message: ApiException.messageOf(error),
                onRetry: () => ref.invalidate(newsFeedProvider(_fts)),
              ),
            ),
            data: (page) => page.items.isEmpty ? _state(_empty()) : _list(page),
          ),
        ),
      ],
    );
  }

  /// Prazno stanje i greška imaju isti donji razmak kao na segmentu Notifikacije.
  Widget _state(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: AppConstants.spacingMD),
    child: child,
  );

  Widget _empty() => _fts.isEmpty
      ? const EmptyState.screen(
          icon: LucideIcons.newspaper,
          title: 'Još nema novosti',
          message: 'Ovdje će se pojaviti obavijesti administracije.',
        )
      : const EmptyState.screen(
          icon: LucideIcons.searchX,
          title: 'Nema rezultata',
          message: 'Nijedna obavijest nema takav naslov.',
        );

  Widget _list(PagedList<NewsResponse> page) {
    return RefreshIndicator(
      elevation: 0,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      onRefresh: () => ref.refresh(newsFeedProvider(_fts).future),
      child: LoadMoreListener(
        onLoadMore: () => ref.read(newsFeedProvider(_fts).notifier).loadMore(),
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
                for (final item in page.items)
                  NewsTile(news: item, onTap: () => context.push(AppRoutes.newsDetails(item.id))),
              ],
            ),
            PagedListFooter(
              page: page,
              title: 'Starije novosti se nisu učitale',
              onRetry: () => ref.read(newsFeedProvider(_fts).notifier).loadMore(),
            ),
          ],
        ),
      ),
    );
  }
}
