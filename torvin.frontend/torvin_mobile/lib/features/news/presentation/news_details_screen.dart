import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';
import '../data/news_providers.dart';

/// Detalji obavijesti: slika (najviše pola ekrana), naslov, datum objave i tekst.
class NewsDetailsScreen extends ConsumerWidget {
  const NewsDetailsScreen({super.key, required this.newsId});

  final int newsId;

  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingLG,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final news = ref.watch(newsDetailsProvider(newsId));

    return Scaffold(
      appBar: AppBar(title: const Text('Novosti')),
      body: SafeArea(
        bottom: false,
        child: news.when(
          loading: () => const SkeletonList(padding: _padding),
          error: (error, _) => ErrorState.screen(
            title: 'Obavijest se nije učitala',
            message: ApiException.messageOf(error),
            onRetry: () => ref.invalidate(newsDetailsProvider(newsId)),
          ),
          data: (item) => _content(context, item),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, NewsResponse news) {
    final theme = Theme.of(context);
    final imageHeight = math.min(AppConstants.newsPanelImageHeight, MediaQuery.sizeOf(context).height / 2);

    return ListView(
      padding: _padding.withBottomInset(context),
      children: [
        NewsImage(news.imageUrl, height: imageHeight),
        const SizedBox(height: AppConstants.spacingMD),
        Text(news.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppConstants.spacingSM),
        Text(
          DateFormatter.dateTimeComma(news.publishedAt),
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppConstants.spacingMD),
        Text(news.content, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}
