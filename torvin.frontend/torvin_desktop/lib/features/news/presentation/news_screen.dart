import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_list_page.dart';
import '../../../shared/data_table_card.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/filter_bar.dart';
import '../data/news_providers.dart';
import 'news_details_panel.dart';
import 'news_dialogs.dart';

/// Obavijesti administracije: objavljene i zakazane, sa slikom, pretragom i statusom, a desno detalji s izmjenom i
/// brisanjem.
class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key});

  static const List<TableColumn> columns = [
    TableColumn('Slika', flex: 2),
    TableColumn('Naslov', flex: 7),
    TableColumn('Objava', flex: 4),
    TableColumn('Autor', flex: 3),
    TableColumn('Status', flex: 3),
  ];

  /// Uz otvoren panel za pet kolona nema mjesta, a datum i autor su i u panelu.
  static const List<TableColumn> compactColumns = [
    TableColumn('Slika', flex: 3),
    TableColumn('Naslov', flex: 6),
    TableColumn('Status', flex: 4),
  ];

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends ConsumerState<NewsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    NewsResponse? created;
    final outcome = await showNewsFormDialog(
      context,
      news: null,
      onSave: (draft) async => created = await ref.read(newsListProvider.notifier).create(draft),
    );
    if (outcome == DecisionOutcome.decided) {
      _search.clear();
    }
    _finish(outcome, () => _publishMessage(created!));
  }

  /// Dok se obavijest čita prije forme, drugi klik ne smije otvoriti još jednu.
  bool _opening = false;

  /// Zakazana je u međuvremenu možda objavljena, a tada forma nema datum, pa se obavijest prije izmjene ponovo pročita.
  Future<void> _edit(int id) async {
    if (_opening) {
      return;
    }
    _opening = true;
    final NewsResponse news;
    try {
      news = await ref.refresh(newsDetailProvider(id).future);
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, 'Obavijest nije učitana. ${error.message}', isError: true);
      }
      return;
    } finally {
      _opening = false;
    }
    if (!mounted) {
      return;
    }

    NewsResponse? saved;
    final outcome = await showNewsFormDialog(
      context,
      news: news,
      onSave: (draft) async => saved = await ref.read(newsListProvider.notifier).edit(news.id, draft),
    );
    // "Objavi odmah" na zakazanoj promijeni datum, i to je objava, a ne samo izmjena
    _finish(
      outcome,
      () => saved!.isPublished && saved!.publishedAt != news.publishedAt
          ? _publishMessage(saved!)
          : 'Izmjene su sačuvane: ${saved!.title}.',
    );
  }

  Future<void> _delete(NewsResponse news) async {
    final outcome = await showDeleteNewsDialog(
      context,
      news: news,
      onDelete: () => ref.read(newsListProvider.notifier).remove(news.id),
    );
    _finish(outcome, () => 'Obavijest „${news.title}“ je obrisana.');
  }

  static String _publishMessage(NewsResponse news) => news.isPublished
      ? 'Obavijest „${news.title}“ je objavljena. Korisnici dobijaju notifikaciju uskoro.'
      : 'Obavijest „${news.title}“ je zakazana za ${DateFormatter.dateTime(news.publishedAt)}.';

  /// Poslije greške servera se podaci ponovo učitaju, jer je obavijest možda promijenio drugi administrator.
  void _finish(DecisionOutcome outcome, String Function() success) {
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case DecisionOutcome.decided:
        showTorvinSnackBar(context, success());
      case DecisionOutcome.failed:
        ref.read(newsListProvider.notifier).reload();
      case DecisionOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(newsCountProvider).value;
    final filter = ref.watch(newsFilterProvider);
    final filters = ref.read(newsFilterProvider.notifier);
    final selected = ref.watch(selectedNewsProvider);
    final select = ref.read(selectedNewsProvider.notifier).select;

    ref.listen(newsListProvider, (_, next) {
      if (lastPageWhenEmpty(next) case final page?) {
        filters.goToPage(page);
      }
    });

    return AdminListPage<NewsResponse>(
      title: 'Obavijesti',
      subtitle: count == null ? null : '${CountFormatter.format(count)} ukupno',
      add: (label: 'Nova obavijest', onPressed: _create),
      list: ref.watch(newsListProvider),
      columns: selected == null ? NewsScreen.columns : NewsScreen.compactColumns,
      cells: (row) => [
        NewsImage(row.imageUrl, width: AppConstants.newsThumbWidth, height: AppConstants.newsThumbHeight),
        CellText(row.title, strong: true, selected: row.id == selected),
        if (selected == null) ...[
          CellText(DateFormatter.dateTime(row.publishedAt)),
          CellText.person(row.authorName, photoKey: row.authorPhotoKey, starred: row.isAuthorSystemAdmin),
        ],
        NewsStatusChip(row),
      ],
      filters: FilterBar(
        children: [
          Expanded(
            child: FilterSearchField(controller: _search, hint: 'Naslov', onSearch: filters.setSearch),
          ),
          FilterDropdown<bool?>(
            width: AppConstants.filterStatusWidth,
            value: filter.published,
            items: const [
              DropdownMenuItem(child: Text('Svi statusi')),
              DropdownMenuItem(value: true, child: Text('Objavljene')),
              DropdownMenuItem(value: false, child: Text('Zakazane')),
            ],
            onChanged: filters.setPublished,
          ),
        ],
      ),
      filtered: !filter.isDefault,
      empty: const (
        icon: LucideIcons.newspaper,
        title: 'Još nema obavijesti',
        message: 'Objavljenu obavijest vide svi korisnici u mobilnoj aplikaciji.',
      ),
      noMatch: const (
        icon: LucideIcons.searchX,
        title: 'Nema obavijesti za ove filtere',
        message: 'Promijenite pretragu ili status, ili uklonite filtere.',
      ),
      onClearFilters: () {
        _search.clear();
        filters.clear();
      },
      onRetry: ref.read(newsListProvider.notifier).reload,
      onPage: filters.goToPage,
      isSelected: (row) => row.id == selected,
      onSelect: (row) => select(row.id),
      detail: selected == null
          ? null
          : NewsDetailsPanel(
              key: ValueKey(selected),
              id: selected,
              onClose: () => select(null),
              onEdit: (news) => _edit(news.id),
              onDelete: _delete,
            ),
    );
  }
}
