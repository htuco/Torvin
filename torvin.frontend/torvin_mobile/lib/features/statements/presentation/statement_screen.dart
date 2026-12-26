import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/filter_chips.dart';
import '../../transactions/presentation/card_picker_field.dart';
import '../../transactions/presentation/transaction_filter_sheet.dart';
import '../data/statement_providers.dart';

/// Brzi periodi s mockupa 18. Svaki završava danas, jer server ne prima datum u budućnosti.
enum StatementPeriod {
  thisMonth('Ovaj mjesec'),
  lastThirtyDays('30 dana'),
  quarter('Kvartal');

  const StatementPeriod(this.label);

  final String label;

  DateTime from(DateTime today) => switch (this) {
    thisMonth => DateTime(today.year, today.month),
    // Današnji dan je jedan od 30
    lastThirtyDays => DateTime(today.year, today.month, today.day - 29),
    // Prvi mjesec kvartala: 1, 4, 7 ili 10
    quarter => DateTime(today.year, (today.month - 1) ~/ 3 * 3 + 1),
  };
}

enum _FileAction { save, share, print }

/// PDF izvod (prijava §4.2, mockup 18): kartica i period, pregled zbirova, pa preuzimanje, dijeljenje ili ispis.
class StatementScreen extends ConsumerWidget {
  const StatementScreen({super.key});

  static const String rangeMessage = 'Datum do ne može biti prije datuma od.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(statementCardsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('PDF izvod')),
      body: cards.when(
        loading: () => const SkeletonList(padding: EdgeInsets.all(AppConstants.spacingLG)),
        error: (error, _) => ErrorState.screen(
          title: 'Forma se nije učitala',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(statementCardsProvider),
        ),
        data: (items) => items.isEmpty
            ? EmptyState.screen(
                icon: LucideIcons.fileText,
                title: 'Za izvod je potrebna kartica',
                message: 'Izvod prikazuje promjene na jednoj vašoj kartici.',
                actionLabel: 'Dodaj virtuelnu karticu',
                actionIcon: LucideIcons.plus,
                onAction: () => context.push(AppRoutes.newCard),
              )
            : _StatementForm(cards: items),
      ),
    );
  }
}

class _StatementForm extends ConsumerStatefulWidget {
  const _StatementForm({required this.cards});

  final List<CardResponse> cards;

  @override
  ConsumerState<_StatementForm> createState() => _StatementFormState();
}

class _StatementFormState extends ConsumerState<_StatementForm> {
  final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late int _cardId = (widget.cards.where((card) => card.isDefault).firstOrNull ?? widget.cards.first).id;
  late DateTime _from = StatementPeriod.thisMonth.from(_today);
  late DateTime _to = _today;
  _FileAction? _busy;

  bool get _rangeValid => !_to.isBefore(_from);

  StatementQuery get _query => (cardId: _cardId, from: _from, to: _to);

  Future<void> _run(_FileAction action) async {
    setState(() => _busy = action);
    try {
      final query = _query;
      final file = await ref.read(statementsRepositoryProvider).pdf(query);
      // PDF je svjež, pa se i pregled ispod čita ponovo (uplata je mogla stići dok je ekran otvoren)
      if (mounted) {
        ref.invalidate(statementPreviewProvider(query));
      }
      final name = file.fileName ?? 'izvod.pdf';
      final files = ref.read(statementFilesProvider);
      switch (action) {
        case _FileAction.save:
          if (await files.save(file, name) && mounted) {
            showTorvinSnackBar(context, 'Izvod je sačuvan.');
          }
        case _FileAction.share:
          await files.share(file, name);
        case _FileAction.print:
          await files.printPdf(file, name);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
      }
    } on Object {
      // Dodaci za fajlove i ispis bacaju i obične tekstove, a ne samo `Exception`
      if (mounted) {
        showTorvinSnackBar(context, 'Uređaj nije mogao obraditi PDF. Pokušajte ponovo.', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _rangeValid ? ref.watch(statementPreviewProvider(_query)) : null;
    final ready = preview != null && preview.hasValue && !preview.isLoading && _busy == null;

    // Povlačenje nadolje čita kartice i pregled ponovo, jer uplata od drugog korisnika stiže i dok je ekran otvoren
    return RefreshIndicator(
      elevation: 0,
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      onRefresh: () async {
        ref.invalidate(statementPreviewProvider);
        ref.invalidate(statementCardsProvider);
        // Grešku prikazuje ekran, pa je ovdje samo čekanje da se indikator skloni
        await ref.read(statementCardsProvider.future).then((_) {}, onError: (Object _) {});
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          AppConstants.detailsTopPadding,
          AppConstants.spacingLG,
          AppConstants.spacingLG,
        ).withBottomInset(context),
        children: [
          Text('Generiši izvod transakcija', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppConstants.spacingXS),
          Text('Odaberite karticu i period za PDF izvod.', style: FieldNote.captionStyle(theme)),
          const SizedBox(height: AppConstants.spacingMD),
          CardPickerField(
            label: 'Kartica',
            cards: widget.cards,
            initialValue: _cardId,
            onChanged: (id) => setState(() => _cardId = id),
          ),
          const SizedBox(height: AppConstants.spacingMD),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _date('Datum od', _from, (date) => _from = date)),
              const SizedBox(width: AppConstants.spacingRow),
              Expanded(
                child: _date(
                  'Datum do',
                  _to,
                  (date) => _to = date,
                  error: _rangeValid ? null : StatementScreen.rangeMessage,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMD),
          FilterChips<StatementPeriod?>(
            options: [for (final period in StatementPeriod.values) (period.label, period)],
            selected: StatementPeriod.values.where((p) => _to == _today && p.from(_today) == _from).firstOrNull,
            onSelected: (period) => setState(() {
              _from = period!.from(_today);
              _to = _today;
            }),
          ),
          const SizedBox(height: AppConstants.spacingLG),
          if (preview != null) ...[
            const SectionHeader(title: 'Pregled izvoda'),
            const SizedBox(height: AppConstants.spacingRow),
            preview.when(
              skipLoadingOnReload: false,
              loading: () => const SkeletonPanel(),
              error: (error, _) => ErrorState(
                title: 'Pregled se nije učitao',
                message: ApiException.messageOf(error),
                onRetry: () => ref.invalidate(statementPreviewProvider(_query)),
              ),
              data: (data) => _Preview(preview: data, from: _from, to: _to),
            ),
            const SizedBox(height: AppConstants.spacingLG),
          ],
          SubmitButton(
            label: 'Preuzmi PDF',
            icon: LucideIcons.download,
            iconAlignment: IconAlignment.start,
            busy: _busy == _FileAction.save,
            onPressed: ready ? () => _run(_FileAction.save) : null,
          ),
          const SizedBox(height: AppConstants.spacingRow),
          Row(
            children: [
              Expanded(child: _secondary('Podijeli', LucideIcons.share2, _FileAction.share, ready)),
              const SizedBox(width: AppConstants.spacingRow),
              Expanded(child: _secondary('Ispiši', LucideIcons.printer, _FileAction.print, ready)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _date(String label, DateTime value, ValueChanged<DateTime> assign, {String? error}) => DateField(
    // Brzi period mijenja datum izvana, a polje forme drži svoju vrijednost, pa dobija novi ključ
    key: ValueKey('$label $value'),
    label: label,
    firstDate: firstTransactionDay,
    lastDate: _today,
    initialValue: value,
    forceErrorText: error,
    onChanged: (date) => setState(() => assign(date!)),
  );

  Widget _secondary(String label, IconData icon, _FileAction action, bool ready) => OutlinedButton.icon(
    onPressed: ready ? () => _run(action) : null,
    icon: _busy == action ? const ButtonLoader() : Icon(icon),
    label: Text(label),
  );
}

class _Preview extends StatelessWidget {
  const _Preview({required this.preview, required this.from, required this.to});

  final StatementPreview preview;
  final DateTime from;
  final DateTime to;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(String label, Widget value) => Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingSM),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Uz velik font ili uzak ekran tekst se prelama umjesto da izađe preko ivice
          Expanded(
            child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
          const SizedBox(width: AppConstants.spacingSM),
          Flexible(child: value),
        ],
      ),
    );
    Widget money(num amount, {bool signed = false}) =>
        MoneyText(amount, currency: preview.currencyCode, signed: signed, style: theme.textTheme.titleSmall);

    // Sjena kartice iz DS-a, kao panel dok se učitava (Card iz teme je bez sjene)
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(AppConstants.radiusCard)),
        boxShadow: [AppConstants.cardShadow],
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMD),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Izvod transakcija', style: theme.textTheme.titleMedium),
              Text(
                'Period: ${DateFormatter.date(from)} – ${DateFormatter.date(to)}',
                style: FieldNote.captionStyle(theme),
              ),
              const SizedBox(height: AppConstants.spacingSM),
              Divider(color: theme.colorScheme.surfaceContainerHigh),
              row('Ukupno zapisa', Text('${preview.count}', style: theme.textTheme.titleSmall)),
              row('Početno stanje', money(preview.openingBalance)),
              row('Priliv', money(preview.incoming, signed: true)),
              row('Odliv', money(-preview.outgoing, signed: true)),
              row('Saldo', money(preview.net, signed: true)),
              row('Krajnje stanje', money(preview.closingBalance)),
            ],
          ),
        ),
      ),
    );
  }
}
