import 'package:material_ui/material_ui.dart';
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
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(transactionDetailProvider(id)),
        onClose: onClose,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          icon: LucideIcons.arrowLeftRight,
          title: MoneyFormatter.format(transaction.amount, currency: transaction.currencyCode),
          status: StatusChip(
            label: transaction.transactionStatusName,
            tone: TransactionAppearance.tone(transaction.transactionStatusCode),
            compact: true,
          ),
          onClose: onClose,
        ),
        PanelSection(
          title: 'Transakcija',
          items: [
            if (transaction.isTopUp)
              InfoItem('Pošiljalac', transaction.senderWithCard, wide: true)
            else
              InfoItem.person(
                'Pošiljalac',
                transaction.senderWithCard,
                person: transaction.sender,
                photoKey: transaction.senderPhotoKey,
                wide: true,
              ),
            InfoItem.person(
              'Primalac',
              transaction.receiverWithCard,
              person: transaction.receiver,
              photoKey: transaction.receiverPhotoKey,
              wide: true,
            ),
            InfoItem('Referenca', transaction.referenceNumber),
            InfoItem('Datum', DateFormatter.dateTimeComma(transaction.createdAt)),
            InfoItem('Tip', transaction.transactionTypeName),
            InfoItem('Kategorija', transaction.transactionCategoryName ?? 'Bez kategorije'),
            if (transaction.note case final note?)
              InfoItem(transaction.isTopUp ? 'Razlog' : 'Napomena', note, wide: true),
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
