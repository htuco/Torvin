import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/period_query.dart';
import 'anomaly_response.dart';

/// Anomalije transakcija za administratora (`admin/anomalies`). Samo čitanje.
class AdminAnomaliesRepository {
  const AdminAnomaliesRepository(this._api);

  static const int pageSize = 10;

  final ApiClient _api;

  /// Najveći skor prvi (sort na serveru). Bez `onlyFlagged` su tu i provjerene transakcije ispod praga. `fts` traži po
  /// pošiljaocu i broju reference.
  Future<PagedResult<AnomalyResponse>> getPage({
    required int page,
    required bool onlyFlagged,
    DateTimeRange? period,
    String fts = '',
  }) async {
    final json = await _api.get(
      '/admin/anomalies',
      query: {
        'page': page,
        'pageSize': pageSize,
        'isAnomaly': onlyFlagged,
        ...periodQuery(period),
        'fts': fts.isEmpty ? null : fts,
      },
    );
    return PagedResult.fromJson(json!, AnomalyResponse.fromJson);
  }

  /// Broj označenih transakcija za zaglavlje: ukupan broj iz stranice s jednim redom.
  Future<int> flaggedCount() async {
    final json = await _api.get('/admin/anomalies', query: {'page': 1, 'pageSize': 1, 'isAnomaly': true});
    return json!['totalCount'] as int;
  }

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
