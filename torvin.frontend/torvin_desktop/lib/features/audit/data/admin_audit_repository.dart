import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/period_query.dart';
import 'audit_labels.dart';
import 'audit_log_response.dart';

/// Audit trag za administratora (`admin/audit-logs`), samo čitanje.
class AdminAuditRepository {
  const AdminAuditRepository(this._api);

  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnoviji prvi (sort na serveru). `fts` traži po opisu i imenu aktera.
  Future<PagedResult<AuditLogResponse>> getPage({
    required int page,
    String? action,
    String? entityType,
    DateTimeRange? period,
    String fts = '',
  }) async {
    final json = await _api.get(
      '/admin/audit-logs',
      query: {
        'page': page,
        'pageSize': pageSize,
        'action': action,
        'entityType': entityType,
        ...periodQuery(period),
        'fts': fts.isEmpty ? null : fts,
      },
    );
    return PagedResult.fromJson(json!, AuditLogResponse.fromJson);
  }

  /// Broj svih zapisa za zaglavlje: ukupan broj iz stranice s jednim redom.
  Future<int> count() async {
    final json = await _api.get('/admin/audit-logs', query: {'page': 1, 'pageSize': 1});
    return json!['totalCount'] as int;
  }

  /// Promjene statusa kartice, najnovija prva. Kartica u audit tragu ima samo promjene statusa.
  Future<PagedResult<AuditLogResponse>> getForCard(int cardId, {required int page, required int pageSize}) async {
    final json = await _api.get(
      '/admin/audit-logs',
      query: {'page': page, 'pageSize': pageSize, 'entityType': AuditLabels.card, 'entityId': cardId},
    );
    return PagedResult.fromJson(json!, AuditLogResponse.fromJson);
  }
}

final adminAuditRepositoryProvider = Provider<AdminAuditRepository>(
  (ref) => AdminAuditRepository(ref.watch(apiClientProvider)),
);
