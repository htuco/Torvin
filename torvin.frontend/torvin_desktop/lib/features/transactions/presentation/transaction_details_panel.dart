import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import '../../../shared/anomaly_signals.dart';
import '../../../shared/details_panel.dart';
import '../../anomalies/data/anomaly_response.dart';
import '../data/transaction_providers.dart';

/// Detalji odabrane transakcije desno od tabele, po uzoru na panel poništenja: obje strane, kategorija i napomena, a
/// za označenu transakciju i skor anomalije. Samo čitanje.
class TransactionDetailsPanel extends ConsumerWidget {
  const TransactionDetailsPanel({super.key, required this.id, required this.onClose});

  final int id;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(transactionDetailProvider(id));

    return switch (detail) {
      AsyncData(:final value) => PanelCard(
        child: SingleChildScrollView(
          child: _Details(transaction: value, onClose: onClose),
        ),
      ),
      AsyncError(:final error) => PanelCard(
        child: Stack(
          children: [
            ErrorState(
              title: 'Detalji nisu učitani',
              message: ApiException.messageOf(error),
              onRetry: () => ref.invalidate(transactionDetailProvider(id)),
            ),
            Positioned(
              top: AppConstants.detailsPanelPadding,
              right: AppConstants.detailsPanelPadding,
              child: PanelCloseButton(onPressed: onClose),
            ),
          ],
        ),
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.transaction, required this.onClose});

  final AdminTransactionResponse transaction;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppConstants.detailsPanelPadding),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Row(
            children: [
              Container(
                width: AppConstants.detailsPanelIconSize,
                height: AppConstants.detailsPanelIconSize,
                decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(LucideIcons.arrowLeftRight, size: AppConstants.iconSize, color: scheme.primary),
              ),
              const SizedBox(width: AppConstants.detailsPanelIconGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      MoneyFormatter.format(transaction.amount, currency: transaction.currencyCode),
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppConstants.spacingXS),
                    StatusChip(
                      label: transaction.transactionStatusName,
                      tone: TransactionAppearance.tone(transaction.transactionStatusCode),
                      compact: true,
                    ),
                  ],
                ),
              ),
              PanelCloseButton(onPressed: onClose),
            ],
          ),
        ),
        PanelSection(
          title: 'Transakcija',
          items: [
            InfoItem('Pošiljalac', transaction.senderWithCard),
            InfoItem('Primalac', transaction.receiverWithCard),
            InfoItem('Referenca', transaction.referenceNumber),
            InfoItem('Datum', DateFormatter.dateTimeComma(transaction.createdAt)),
            InfoItem('Tip', transaction.transactionTypeName),
            InfoItem('Kategorija', transaction.transactionCategoryName ?? 'Bez kategorije'),
            if (transaction.note case final note?) InfoItem('Napomena', note, wide: true),
          ],
        ),
        if (transaction.isAnomaly) _AnomalySection(transaction: transaction),
      ],
    );
  }
}

/// Skor stiže s transakcijom, a doprinosi signala posebnim pozivom. Dok oni ne stignu ili ne uspiju, skor je vidljiv.
class _AnomalySection extends ConsumerWidget {
  const _AnomalySection({required this.transaction});

  final AdminTransactionResponse transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signals = ref.watch(
      transactionAnomalyProvider((transactionId: transaction.id, referenceNumber: transaction.referenceNumber)),
    );
    if (signals.value case final anomaly?) {
      return AnomalySignals(anomaly: anomaly);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelSection(
          first: false,
          title: 'Anomalija',
          items: [InfoItem('Skor', AnomalyResponse.percent(transaction.anomalyScore!), wide: true, strong: true)],
        ),
        if (signals.error case final error?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.detailsPanelPadding,
              0,
              AppConstants.detailsPanelPadding,
              AppConstants.detailsPanelPadding,
            ),
            child: InfoNote('Doprinosi signala nisu učitani. ${ApiException.messageOf(error)}'),
          ),
      ],
    );
  }
}
