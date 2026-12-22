import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'anomaly_response.dart';

/// Anomalije transakcija za administratora (`admin/anomalies`). Samo čitanje.
class AdminAnomaliesRepository {
  const AdminAnomaliesRepository(this._api);

  final ApiClient _api;

  /// Doprinosi signala jedne označene transakcije. Traži se po broju reference, a ID potvrdi da je to baš ona.
  Future<AnomalyResponse?> forTransaction({required int transactionId, required String referenceNumber}) async {
    final json = await _api.get('/admin/anomalies', query: {'page': 1, 'pageSize': 10, 'fts': referenceNumber});
    return PagedResult.fromJson(
      json!,
      AnomalyResponse.fromJson,
    ).items.where((anomaly) => anomaly.transactionId == transactionId).firstOrNull;
  }
}

final adminAnomaliesRepositoryProvider = Provider<AdminAnomaliesRepository>(
  (ref) => AdminAnomaliesRepository(ref.watch(apiClientProvider)),
);
