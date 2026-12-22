import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../../../shared/file_saver.dart';
import '../data/transaction_filter.dart';
import '../data/transaction_providers.dart';
import '../data/transaction_report_summary_response.dart';

/// Pregled zbirova prije PDF-a (prijava §4.1), pa preuzimanje. Vraća naziv sačuvanog fajla, a `null` kad administrator
/// odustane.
Future<String?> showTransactionReportDialog(
  BuildContext context, {
  required TransactionFilter filter,
  required TransactionReportSummaryResponse summary,
}) => showTorvinDialog<String>(
  context,
  builder: (_) => _ReportDialog(filter: filter, summary: summary),
);

class _ReportDialog extends ConsumerStatefulWidget {
  const _ReportDialog({required this.filter, required this.summary});

  final TransactionFilter filter;
  final TransactionReportSummaryResponse summary;

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> with ApiFormState {
  static const String _fallbackName = 'transakcije.pdf';
  static const String _notSaved = 'Provjerite da fajl nije otvoren u drugom programu i da imate pristup folderu.';

  static const String _exists = 'Fajl s tim nazivom već postoji. Izaberite drugi naziv.';

  String? _saveError;

  void _download() {
    setState(() => _saveError = null);
    submit(() async {
      final file = await ref.read(adminTransactionsRepositoryProvider).downloadPdf(widget.filter);
      try {
        final name = await ref.read(fileSaverProvider).savePdf(file, fallbackName: _fallbackName);
        // Bez izabranog mjesta dijalog ostaje otvoren, pa administrator može pokušati ponovo ili odustati
        if (name != null && mounted) {
          Navigator.of(context).pop(name);
        }
      } on PathExistsException {
        _failSave(_exists);
      } on FileSystemException {
        _failSave(_notSaved);
      } on PlatformException {
        _failSave(_notSaved);
      }
    });
  }

  void _failSave(String message) {
    if (mounted) {
      setState(() => _saveError = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = widget.summary;
    final secondary = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final strong = theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600);

    final failed = apiError != null || _saveError != null;

    return TorvinDialog(
      icon: LucideIcons.fileDown,
      title: 'PDF izvještaj transakcija',
      message: 'Izvještaj sadrži sve transakcije za primijenjene filtere, sa zbirovima po tipu i statusu.',
      confirmLabel: failed ? 'Pokušaj ponovo' : 'Preuzmi PDF',
      confirmIcon: failed ? LucideIcons.rotateCcw : null,
      onConfirm: _download,
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in summary.groups)
              Padding(
                padding: const EdgeInsets.only(bottom: AppConstants.spacingSM),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${group.transactionTypeName} · ${group.transactionStatusName} '
                        '(${CountFormatter.format(group.count)})',
                        style: secondary,
                      ),
                    ),
                    const SizedBox(width: AppConstants.spacingSM),
                    Text(MoneyFormatter.format(group.amount, currency: group.currencyCode), style: secondary),
                  ],
                ),
              ),
            const Divider(),
            const SizedBox(height: AppConstants.spacingSM),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text('Ukupno (${CountFormatter.format(summary.count)})', style: strong)),
                const SizedBox(width: AppConstants.spacingSM),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final total in summary.totals)
                      Text(MoneyFormatter.format(total.total, currency: total.currencyCode), style: strong),
                  ],
                ),
              ],
            ),
            if (apiError case final error?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              DialogServerError(title: 'Izvještaj nije preuzet.', message: error.message),
            ] else if (_saveError case final message?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              DialogServerError(title: 'Izvještaj nije sačuvan.', message: message),
            ],
          ],
        ),
      ),
    );
  }
}
