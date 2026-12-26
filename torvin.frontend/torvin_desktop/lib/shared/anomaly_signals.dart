import 'package:material_ui/material_ui.dart';

import '../features/anomalies/data/anomaly_response.dart';
import 'details_panel.dart';

/// Skor anomalije i doprinos svakog signala u panelu detalja. Doprinosi se sabiraju u skor.
class AnomalySignals extends StatelessWidget {
  const AnomalySignals({super.key, required this.anomaly});

  final AnomalyResponse anomaly;

  @override
  Widget build(BuildContext context) {
    return PanelSection(
      first: false,
      title: 'Anomalija',
      items: [
        InfoItem('Skor', AnomalyResponse.percent(anomaly.score), wide: true, strong: true),
        InfoItem('Neuobičajen iznos', AnomalyResponse.percent(anomaly.amountScore)),
        InfoItem('Učestalost', AnomalyResponse.percent(anomaly.frequencyScore)),
        InfoItem('Doba dana', AnomalyResponse.percent(anomaly.timeScore)),
        InfoItem('Novi primalac', AnomalyResponse.percent(anomaly.recipientScore)),
      ],
    );
  }
}
