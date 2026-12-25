import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../../../shared/file_saver.dart';
import '../../../shared/report_download.dart';
import '../../../shared/report_summary_response.dart';
import '../../../shared/report_summary_table.dart';
import '../data/transaction_filter.dart';
import '../data/transaction_providers.dart';

/// Pregled zbirova prije PDF-a (prijava §4.1), pa preuzimanje. Vraća naziv sačuvanog fajla, a `null` kad administrator
/// odustane.
Future<String?> showTransactionReportDialog(
  BuildContext context, {
  required TransactionFilter filter,
  required ReportSummaryResponse summary,
}) => showTorvinDialog<String>(
  context,
  builder: (_) => _ReportDialog(filter: filter, summary: summary),
);

class _ReportDialog extends ConsumerStatefulWidget {
  const _ReportDialog({required this.filter, required this.summary});

  final TransactionFilter filter;
  final ReportSummaryResponse summary;

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> with ApiFormState {
  static const String _fallbackName = 'transakcije.pdf';

  String? _saveError;

  void _download() {
    setState(() => _saveError = null);
    submit(() async {
      final file = await ref.read(adminTransactionsRepositoryProvider).downloadPdf(widget.filter);
      try {
        final name = await saveReport(ref.read(fileSaverProvider), file, fallbackName: _fallbackName);
        // Bez izabranog mjesta dijalog ostaje otvoren, pa administrator može pokušati ponovo ili odustati
        if (name != null && mounted) {
          Navigator.of(context).pop(name);
        }
      } on ReportSaveException catch (error) {
        if (mounted) {
          setState(() => _saveError = error.message);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final failed = apiError != null || _saveError != null;

    return TorvinDialog(
      icon: LucideIcons.fileDown,
      title: 'PDF izvještaj transakcija',
      isForm: true,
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
            ReportSummaryTable(summary: widget.summary),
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
