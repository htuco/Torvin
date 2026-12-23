import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/document_printer.dart';
import '../../../shared/file_saver.dart';
import '../../../shared/filter_bar.dart';
import '../../../shared/reference_filters.dart';
import '../../../shared/report_download.dart';
import '../../../shared/report_summary_response.dart';
import '../../../shared/report_summary_table.dart';
import '../../../shared/segmented_toggle.dart';
import '../../cards/data/card_providers.dart';
import '../../transactions/data/transaction_providers.dart';
import '../data/report_providers.dart';

/// Šta se trenutno radi s PDF-om.
enum _Action { download, print }

/// Izvještaji (prijava §4.1): izbor izvještaja i parametara, pregled zbirova, pa preuzimanje ili ispis PDF-a.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  _Action? _running;
  ({String title, String message})? _error;

  Future<void> _run(_Action action) async {
    final filter = ref.read(reportFilterProvider);
    setState(() {
      _running = action;
      _error = null;
    });

    ({String title, String message})? error;
    try {
      final file = await ref.read(reportsRepositoryProvider).downloadPdf(filter);
      // Ekran je zatvoren dok se PDF pravio, pa se ne otvara dijalog nad drugim ekranom
      if (!mounted) {
        return;
      }
      switch (action) {
        case _Action.download:
          await _save(file, filter.kind);
        case _Action.print:
          final printed = await ref
              .read(documentPrinterProvider)
              .printPdf(file, fallbackName: filter.kind.fallbackName, landscape: filter.kind.landscape);
          // Otkazan ispis je odluka administratora, pa nema poruke
          if (printed && mounted) {
            showTorvinSnackBar(context, 'Izvještaj je poslan na štampač.');
          }
      }
    } on ApiException catch (exception) {
      error = (title: 'Izvještaj nije preuzet.', message: exception.message);
    } on ReportSaveException catch (exception) {
      error = (title: 'Izvještaj nije sačuvan.', message: exception.message);
    } on DocumentPrintException {
      error = (title: 'Ispis nije uspio.', message: DocumentPrintException.message);
    }
    if (mounted) {
      setState(() {
        _running = null;
        _error = error;
      });
    }
  }

  Future<void> _save(DownloadedFile file, ReportKind kind) async {
    final name = await saveReport(ref.read(fileSaverProvider), file, fallbackName: kind.fallbackName);
    if (name != null && mounted) {
      showTorvinSnackBar(context, 'Izvještaj $name je sačuvan.');
    }
  }

  String? _unavailableReason(AsyncValue<ReportSummaryResponse> summary, ReportKind kind) {
    final value = summary.value;
    if (summary.isLoading) {
      return 'Pregled se učitava.';
    }
    if (summary.hasError || value == null) {
      return 'Pregled nije učitan, pa izvještaj nije dostupan.';
    }
    return value.unavailableReason(empty: kind.emptyMessage);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filter = ref.watch(reportFilterProvider);
    final summary = ref.watch(reportSummaryProvider);
    final reason = _unavailableReason(summary, filter.kind);

    // Greška se odnosi na prethodne parametre
    ref.listen(reportFilterProvider, (_, _) => setState(() => _error = null));

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Izvještaji', style: theme.textTheme.headlineMedium),
                    Text(
                      'Pregled zbirova prije preuzimanja ili ispisa PDF-a',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              _button(_Action.print, reason),
              const SizedBox(width: AppConstants.spacingRow),
              _button(_Action.download, reason),
            ],
          ),
          const SizedBox(height: AppConstants.adminSectionGap),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedToggle<ReportKind>(
              values: ReportKind.values,
              label: (kind) => kind.label,
              selected: filter.kind,
              // Dok PDF traje parametri su zaključani, da sačuvan izvještaj bude onaj koji je na ekranu
              onSelected: _running == null ? ref.read(reportFilterProvider.notifier).show : null,
            ),
          ),
          const SizedBox(height: AppConstants.spacingMD),
          Expanded(
            child: PanelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeFocus(
                    excluding: _running != null,
                    child: IgnorePointer(
                      ignoring: _running != null,
                      child: _ReportFilters(filter: filter),
                    ),
                  ),
                  const Divider(height: AppConstants.borderWidthThin),
                  if (_error case final error?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppConstants.spacingLG,
                        AppConstants.spacingLG,
                        AppConstants.spacingLG,
                        0,
                      ),
                      child: DialogServerError(title: error.title, message: error.message),
                    ),
                  Expanded(child: _preview(filter, summary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(_Action action, String? reason) {
    const padding = EdgeInsets.symmetric(horizontal: AppConstants.adminActionPadding);
    final onPressed = reason == null && _running == null ? () => _run(action) : null;
    final icon = _running == action
        ? const ButtonLoader()
        : Icon(action == _Action.print ? LucideIcons.printer : LucideIcons.fileDown, size: AppConstants.iconSize);
    final button = switch (action) {
      _Action.print => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(padding: padding),
        onPressed: onPressed,
        icon: icon,
        label: const Text('Ispiši'),
      ),
      _Action.download => FilledButton.icon(
        style: FilledButton.styleFrom(padding: padding),
        onPressed: onPressed,
        icon: icon,
        label: const Text('Preuzmi PDF'),
      ),
    };
    return reason == null ? button : Tooltip(message: reason, child: button);
  }

  Widget _preview(ReportFilter filter, AsyncValue<ReportSummaryResponse> summary) {
    final value = summary.value;
    return switch (summary) {
      AsyncError(:final error) when !summary.isLoading => ErrorState.adminScreen(
        title: 'Pregled nije učitan',
        message: ApiException.messageOf(error),
        onRetry: () => ref.invalidate(reportSummaryProvider),
      ),
      _ when summary.isLoading || value == null => const SkeletonList(padding: EdgeInsets.all(AppConstants.spacingMD)),
      _ when value.count == 0 => EmptyState.screen(
        icon: filter.isDefault ? LucideIcons.fileText : LucideIcons.searchX,
        title: 'Nema podataka za izvještaj',
        message: filter.isDefault
            ? 'Izvještaj će biti dostupan kad u sistemu bude podataka.'
            : filter.kind == ReportKind.transactions
            ? 'Proširite period ili uklonite filtere.'
            : 'Promijenite status ili tip, ili uklonite filtere.',
        actionLabel: filter.isDefault ? null : 'Ukloni filtere',
        actionStyle: EmptyStateAction.adminOutlined,
        onAction: ref.read(reportFilterProvider.notifier).clear,
        bottomInset: AppConstants.screenStateBottomInset,
        messageWidth: AppConstants.adminStateMessageWidth,
      ),
      _ => SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.spacingLG),
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppConstants.reportPreviewMaxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReportSummaryTable(summary: value),
                if (filter.kind == ReportKind.cards) ...[
                  const SizedBox(height: AppConstants.spacingMD),
                  const InfoNote('Stanje na današnji dan.'),
                ],
              ],
            ),
          ),
        ),
      ),
    };
  }
}

/// Parametri izvještaja: period (samo transakcije), status i tip iz šifarnika izabranog izvještaja.
class _ReportFilters extends ConsumerWidget {
  const _ReportFilters({required this.filter});

  final ReportFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.read(reportFilterProvider.notifier);
    final transactions = filter.kind == ReportKind.transactions;
    final AsyncValue<List<Object>> statuses;
    final AsyncValue<List<Object>> types;
    // Lista se čita iz `value`, jer ona ostaje i kad novo učitavanje šifarnika padne, pa izabran filter ostane vidljiv
    final List<(int, String)> statusItems;
    final List<(int, String)> typeItems;
    if (transactions) {
      final (loadedStatuses, loadedTypes) = (
        ref.watch(transactionStatusesProvider),
        ref.watch(transactionTypesProvider),
      );
      (statuses, types) = (loadedStatuses, loadedTypes);
      statusItems = [
        for (final item in loadedStatuses.value ?? const <TransactionStatusResponse>[]) (item.id, item.name),
      ];
      typeItems = [for (final item in loadedTypes.value ?? const <TransactionTypeResponse>[]) (item.id, item.name)];
    } else {
      final (loadedStatuses, loadedTypes) = (ref.watch(cardStatusesProvider), ref.watch(cardTypesProvider));
      (statuses, types) = (loadedStatuses, loadedTypes);
      statusItems = [for (final item in loadedStatuses.value ?? const <CardStatusResponse>[]) (item.id, item.name)];
      typeItems = [for (final item in loadedTypes.value ?? const <CardTypeResponse>[]) (item.id, item.name)];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilterBar(
          children: [
            if (transactions)
              FilterPeriodField(
                width: AppConstants.filterCardPeriodWidth,
                period: filter.period,
                onChanged: filters.setPeriod,
              ),
            ReferenceDropdown(
              width: AppConstants.filterStatusWidth,
              value: filter.statusId,
              allLabel: 'Svi statusi',
              items: statusItems,
              onChanged: filters.setStatus,
            ),
            ReferenceDropdown(
              width: AppConstants.filterStatusWidth,
              value: filter.typeId,
              allLabel: 'Svi tipovi',
              items: typeItems,
              onChanged: filters.setType,
            ),
          ],
        ),
        if (statuses.error ?? types.error case final error?)
          ReferenceFilterError(
            error: error,
            onRetry: () {
              ref.invalidate(transactions ? transactionStatusesProvider : cardStatusesProvider);
              ref.invalidate(transactions ? transactionTypesProvider : cardTypesProvider);
            },
          ),
      ],
    );
  }
}
