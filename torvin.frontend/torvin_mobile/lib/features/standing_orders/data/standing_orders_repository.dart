import 'package:torvin_core/torvin_core.dart';

/// Ono što forma šalje i za novi nalog i za izmjenu. Primalac se šalje samo za novi nalog, jer ga izmjena ne mijenja.
typedef StandingOrderInput = ({
  int sourceCardId,
  int amountCents,
  StandingOrderFrequency frequency,
  DateTime startDate,
  DateTime? endDate,
  String? note,
});

/// Pozivi `/standing-orders/*` prijavljenog korisnika. Vlasnika server uzima iz tokena, pa tuđi nalog daje 404.
class StandingOrdersRepository {
  const StandingOrdersRepository(this._api);

  final ApiClient _api;

  /// Najnoviji nalog je prvi (sort na serveru). Filter koji je `null` se ne šalje.
  Future<PagedResult<StandingOrderResponse>> getPage({required int page, StandingOrderStatus? status}) async {
    final json = await _api.get(
      '/standing-orders',
      query: {'page': page, 'pageSize': PagedNotifier.pageSize, 'status': status?.apiName},
    );
    return PagedResult.fromJson(json!, StandingOrderResponse.fromJson);
  }

  /// Broj aktivnih naloga. Stranica od jednog reda, jer treba samo ukupan broj.
  Future<int> activeCount() async {
    final json = await _api.get(
      '/standing-orders',
      query: {'page': 1, 'pageSize': 1, 'status': StandingOrderStatus.active.apiName},
    );
    return json!['totalCount'] as int;
  }

  Future<StandingOrderResponse> getById(int id) async =>
      StandingOrderResponse.fromJson((await _api.get('/standing-orders/$id'))!);

  Future<StandingOrderResponse> create({required int recipientUserId, required StandingOrderInput input}) async =>
      StandingOrderResponse.fromJson(
        (await _api.post('/standing-orders', body: {'recipientUserId': recipientUserId, ..._body(input)}))!,
      );

  Future<StandingOrderResponse> update(int id, StandingOrderInput input) async =>
      StandingOrderResponse.fromJson((await _api.put('/standing-orders/$id', body: _body(input)))!);

  Future<StandingOrderResponse> pause(int id) async =>
      StandingOrderResponse.fromJson((await _api.post('/standing-orders/$id/pause'))!);

  Future<StandingOrderResponse> resume(int id) async =>
      StandingOrderResponse.fromJson((await _api.post('/standing-orders/$id/resume'))!);

  Future<StandingOrderResponse> cancel(int id) async =>
      StandingOrderResponse.fromJson((await _api.post('/standing-orders/$id/cancel'))!);

  /// Pokušaji izvršenja naloga, najnoviji prvi.
  Future<PagedResult<StandingOrderExecutionResponse>> executions(
    int id, {
    required int page,
    StandingOrderExecutionStatus? status,
  }) async {
    final json = await _api.get(
      '/standing-orders/$id/executions',
      query: {'page': page, 'pageSize': PagedNotifier.pageSize, 'status': status?.apiName},
    );
    return PagedResult.fromJson(json!, StandingOrderExecutionResponse.fromJson);
  }

  /// Iznos ide kao decimalni broj iz feninga, bez računa u `double`. Jednokratni nalog nema kraj.
  static Map<String, Object?> _body(StandingOrderInput input) => {
    'sourceCardId': input.sourceCardId,
    'amount': MoneyFormatter.fromCents(input.amountCents),
    'frequency': input.frequency.apiName,
    'startDate': DateFormatter.apiDate(input.startDate),
    'endDate': input.frequency == StandingOrderFrequency.once || input.endDate == null ? null : DateFormatter.apiDate(input.endDate!),
    'note': input.note,
  };
}
