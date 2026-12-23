import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';
import '../data/news_providers.dart';

/// Status obavijesti u tabeli i panelu.
class NewsStatusChip extends StatelessWidget {
  const NewsStatusChip(this.news, {super.key});

  final NewsResponse news;

  @override
  Widget build(BuildContext context) => news.isPublished
      ? const StatusChip(label: 'Objavljena', tone: StatusTone.success, compact: true)
      : const StatusChip(label: 'Zakazana', tone: StatusTone.warning, compact: true);
}

/// Detalji odabrane obavijesti desno od tabele: slika, tekst, izmjena i brisanje.
class NewsDetailsPanel extends ConsumerWidget {
  const NewsDetailsPanel({
    super.key,
    required this.id,
    required this.onClose,
    required this.onEdit,
    required this.onDelete,
  });

  final int id;
  final VoidCallback onClose;
  final ValueChanged<NewsResponse> onEdit;
  final ValueChanged<NewsResponse> onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(newsDetailProvider(id))) {
      AsyncData(:final value) => PanelCard(child: SingleChildScrollView(child: _details(context, value))),
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(newsDetailProvider(id)),
        onClose: onClose,
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }

  Widget _details(BuildContext context, NewsResponse news) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(icon: LucideIcons.newspaper, title: news.title, status: NewsStatusChip(news), onClose: onClose),
        PanelContentSection(
          title: 'Obavijest',
          first: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NewsImage(news.imageUrl, height: AppConstants.newsPanelImageHeight),
              const SizedBox(height: AppConstants.spacingRow),
              InfoGrid(
                items: [
                  InfoItem('Objava', DateFormatter.dateTimeComma(news.publishedAt)),
                  InfoItem('Autor', news.authorName),
                ],
              ),
            ],
          ),
        ),
        PanelContentSection(
          title: 'Tekst',
          child: Text(news.content, style: theme.textTheme.bodyMedium),
        ),
        PanelLinks(
          children: [
            OutlinedButton.icon(
              onPressed: () => onEdit(news),
              icon: const Icon(LucideIcons.pencil, size: AppConstants.detailsActionIconSize),
              label: const Text('Uredi'),
            ),
            OutlinedButton.icon(
              // Obrub i tekst u boji greške, kao "Blokiraj" u 2d
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                overlayColor: Colors.transparent,
                side: BorderSide(color: scheme.error),
              ),
              onPressed: () => onDelete(news),
              icon: const Icon(LucideIcons.trash2, size: AppConstants.detailsActionIconSize),
              label: const Text('Obriši'),
            ),
          ],
        ),
      ],
    );
  }
}
