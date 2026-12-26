import 'package:torvin_core/torvin_core.dart';

/// Trajni nalog s vlasnikom. API šalje isti oblik vlasniku i administratoru, a ime vlasnika treba samo administratoru.
class AdminStandingOrderResponse {
  const AdminStandingOrderResponse({required this.order, required this.owner, this.ownerPhotoKey});

  factory AdminStandingOrderResponse.fromJson(Map<String, dynamic> json) => AdminStandingOrderResponse(
    order: StandingOrderResponse.fromJson(json),
    owner: '${json['ownerFirstName']} ${json['ownerLastName']}',
    ownerPhotoKey: json['ownerPhotoKey'] as String?,
  );

  final StandingOrderResponse order;
  final String owner;
  final String? ownerPhotoKey;
}

/// Nadzor trajnih naloga (`admin/standing-orders`): nalogom upravlja vlasnik, izvršava ga Worker, a administrator ga može
/// samo otkazati uz razlog.
class AdminStandingOrdersRepository {
  const AdminStandingOrdersRepository(this._api);

  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnoviji prvi (sort na serveru). `fts` traži po vlasniku, primaocu i napomeni.
  Future<PagedResult<AdminStandingOrderResponse>> getPage({
    required int page,
    StandingOrderStatus? status,
    StandingOrderFrequency? frequency,
    String fts = '',
  }) async {
    final json = await _api.get(
      '/admin/standing-orders',
      query: {
        'page': page,
        'pageSize': pageSize,
        'status': status?.apiName,
        'frequency': frequency?.apiName,
        'fts': fts.isEmpty ? null : fts,
      },
    );
    return PagedResult.fromJson(json!, AdminStandingOrderResponse.fromJson);
  }

  /// Broj svih naloga za zaglavlje: ukupan broj iz stranice s jednim redom.
  Future<int> count() async {
    final json = await _api.get('/admin/standing-orders', query: {'page': 1, 'pageSize': 1});
    return json!['totalCount'] as int;
  }

  Future<AdminStandingOrderResponse> getById(int id) async =>
      AdminStandingOrderResponse.fromJson((await _api.get('/admin/standing-orders/$id'))!);

  Future<void> cancel(int id, {required String reason}) =>
      _api.post('/admin/standing-orders/$id/cancel', body: {'reason': reason});

  /// Pokušaji izvršenja, najnoviji prvi.
  Future<PagedResult<StandingOrderExecutionResponse>> getExecutions(
    int id, {
    required int page,
    required int pageSize,
    StandingOrderExecutionStatus? status,
  }) async {
    final json = await _api.get(
      '/admin/standing-orders/$id/executions',
      query: {'page': page, 'pageSize': pageSize, 'status': status?.apiName},
    );
    return PagedResult.fromJson(json!, StandingOrderExecutionResponse.fromJson);
  }
}
