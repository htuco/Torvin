import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'audit_log_response.dart';

/// Audit trag za administratora (`admin/audit-logs`), samo čitanje.
class AdminAuditRepository {
  const AdminAuditRepository(this._api);

  final ApiClient _api;

  /// Promjene statusa kartice, najnovija prva. Kartica u audit tragu ima samo promjene statusa.
  Future<PagedResult<AuditLogResponse>> getForCard(int cardId, {required int page, required int pageSize}) async {
    final json = await _api.get(
      '/admin/audit-logs',
      query: {'page': page, 'pageSize': pageSize, 'entityType': 'Card', 'entityId': cardId},
    );
    return PagedResult.fromJson(json!, AuditLogResponse.fromJson);
  }
}

final adminAuditRepositoryProvider = Provider<AdminAuditRepository>(
  (ref) => AdminAuditRepository(ref.watch(apiClientProvider)),
);
