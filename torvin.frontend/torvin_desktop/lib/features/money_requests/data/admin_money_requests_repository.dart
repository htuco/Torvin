import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/period_query.dart';
import 'admin_money_request_response.dart';

/// Nadzor zahtjeva za novac (`admin/money-requests`): zahtjevom upravljaju podnosilac i platilac, a administrator ga može
/// samo otkazati uz razlog.
class AdminMoneyRequestsRepository {
  const AdminMoneyRequestsRepository(this._api);

  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnoviji prvi (sort na serveru). `fts` traži po obje strane i napomeni.
  Future<PagedResult<AdminMoneyRequestResponse>> getPage({
    required int page,
    MoneyRequestStatus? status,
    DateTimeRange? period,
    String fts = '',
  }) async {
    final json = await _api.get(
      '/admin/money-requests',
      query: {
        'page': page,
        'pageSize': pageSize,
        'status': status?.apiName,
        ...periodQuery(period),
        'fts': fts.isEmpty ? null : fts,
      },
    );
    return PagedResult.fromJson(json!, AdminMoneyRequestResponse.fromJson);
  }

  /// Broj svih zahtjeva za zaglavlje: ukupan broj iz stranice s jednim redom.
  Future<int> count() async {
    final json = await _api.get('/admin/money-requests', query: {'page': 1, 'pageSize': 1});
    return json!['totalCount'] as int;
  }

  Future<AdminMoneyRequestResponse> getById(int id) async =>
      AdminMoneyRequestResponse.fromJson((await _api.get('/admin/money-requests/$id'))!);

  Future<void> cancel(int id, {required String reason}) =>
      _api.post('/admin/money-requests/$id/cancel', body: {'reason': reason});
}
