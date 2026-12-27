import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';
import '../../../shared/system_admin.dart';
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
      AsyncData(:final value) => PanelCard(
        child: SingleChildScrollView(child: _details(context, value, isSystemAdmin: ref.watch(isSystemAdminProvider))),
      ),
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(newsDetailProvider(id)),
        onClose: onClose,
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }

  Widget _details(BuildContext context, NewsResponse news, {required bool isSystemAdmin}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final disabled = news.isAuthorSystemAdmin && !isSystemAdmin
        ? 'Obavijest je objavio administrator sistema, pa je mijenja samo on.'
        : null;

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
                  InfoItem.person(
                    'Autor',
                    news.authorName,
                    photoKey: news.authorPhotoKey,
                    starred: news.isAuthorSystemAdmin,
                  ),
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
            DisabledReason(
              reason: disabled,
              child: OutlinedButton.icon(
                onPressed: disabled == null ? () => onEdit(news) : null,
                icon: const Icon(LucideIcons.pencil, size: AppConstants.detailsActionIconSize),
                label: const Text('Uredi'),
              ),
            ),
            DisabledReason(
              reason: disabled,
              child: OutlinedButton.icon(
                // Obrub i tekst u boji greške, kao "Blokiraj" u 2d. Onemogućeno je sivo iz teme
                style: disabled == null
                    ? OutlinedButton.styleFrom(
                        foregroundColor: scheme.error,
                        overlayColor: Colors.transparent,
                        side: BorderSide(color: scheme.error),
                      )
                    : null,
                onPressed: disabled == null ? () => onDelete(news) : null,
                icon: const Icon(LucideIcons.trash2, size: AppConstants.detailsActionIconSize),
                label: const Text('Obriši'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
