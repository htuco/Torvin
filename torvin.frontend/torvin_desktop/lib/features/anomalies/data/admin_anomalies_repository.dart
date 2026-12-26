import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/period_query.dart';
import 'anomaly_response.dart';

/// Šta tabela pokazuje. Podrazumijevano je ono što admin još treba pregledati.
enum AnomalyView {
  waiting('Čeka pregled'),
  reviewed('Pregledane'),
  flagged('Sve označene'),
  all('Sve provjerene');

  const AnomalyView(this.label);

  final String label;

  Map<String, Object?> get query => {
    'isAnomaly': this != all,
    'reviewed': switch (this) {
      waiting => false,
      reviewed => true,
      flagged || all => null,
    },
  };
}

/// Anomalije transakcija za administratora (`admin/anomalies`) i ishod njihovog pregleda.
class AdminAnomaliesRepository {
  const AdminAnomaliesRepository(this._api);

  static const int pageSize = 10;

  final ApiClient _api;

  /// Najveći skor prvi (sort na serveru). `all` ima i provjerene transakcije ispod praga. `fts` traži po
  /// pošiljaocu i broju reference.
  Future<PagedResult<AnomalyResponse>> getPage({
    required int page,
    required AnomalyView view,
    DateTimeRange? period,
    String fts = '',
  }) async {
    final json = await _api.get(
      '/admin/anomalies',
      query: {
        'page': page,
        'pageSize': pageSize,
        ...view.query,
        ...periodQuery(period),
        'fts': fts.isEmpty ? null : fts,
      },
    );
    return PagedResult.fromJson(json!, AnomalyResponse.fromJson);
  }

  /// Broj transakcija koje čekaju pregled, za zaglavlje: ukupan broj iz stranice s jednim redom.
  Future<int> waitingCount() async {
    final json = await _api.get('/admin/anomalies', query: {'page': 1, 'pageSize': 1, ...AnomalyView.waiting.query});
    return json!['totalCount'] as int;
  }

  Future<AnomalyResponse> review(int id, {required AnomalyOutcome outcome, required String note}) async {
    final json = await _api.post(
      '/admin/anomalies/$id/review',
      body: {'outcome': outcome.apiName, 'note': note.isEmpty ? null : note},
    );
    return AnomalyResponse.fromJson(json!);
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
