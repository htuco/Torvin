import 'package:torvin_core/torvin_core.dart';

import 'money_request_response.dart';

/// Pozivi `/money-requests/*` prijavljenog korisnika. Podnosioca i platioca server uzima iz tokena i zahtjeva, pa
/// tuđi zahtjev daje 404.
class MoneyRequestsRepository {
  const MoneyRequestsRepository(this._api);

  final ApiClient _api;

  /// Najnoviji zahtjev je prvi (sort na serveru). Filter koji je `null` se ne šalje.
  Future<PagedResult<MoneyRequestResponse>> getPage({
    required int page,
    TransactionDirection? direction,
    MoneyRequestStatus? status,
  }) async {
    final json = await _api.get(
      '/money-requests',
      query: {
        'page': page,
        'pageSize': PagedNotifier.pageSize,
        'direction': direction?.apiName,
        'status': status?.apiName,
      },
    );
    return PagedResult.fromJson(json!, MoneyRequestResponse.fromJson);
  }

  /// Broj primljenih zahtjeva koji čekaju moj odgovor. Stranica od jednog reda, jer treba samo ukupan broj.
  Future<int> pendingReceivedCount() async {
    final json = await _api.get(
      '/money-requests',
      query: {
        'page': 1,
        'pageSize': 1,
        'direction': TransactionDirection.received.apiName,
        'status': MoneyRequestStatus.pending.apiName,
      },
    );
    return json!['totalCount'] as int;
  }

  Future<MoneyRequestResponse> getById(int id) async =>
      MoneyRequestResponse.fromJson((await _api.get('/money-requests/$id'))!);

  /// Iznos ide kao decimalni broj iz feninga, bez računa u `double`.
  Future<MoneyRequestResponse> create({
    required int payerUserId,
    required int amountCents,
    required int currencyId,
    required String? note,
  }) async {
    final json = await _api.post(
      '/money-requests',
      body: {
        'payerUserId': payerUserId,
        'amount': MoneyFormatter.fromCents(amountCents),
        'currencyId': currencyId,
        'note': note,
      },
    );
    return MoneyRequestResponse.fromJson(json!);
  }

  Future<MoneyRequestResponse> accept(int id) async =>
      MoneyRequestResponse.fromJson((await _api.post('/money-requests/$id/accept'))!);

  Future<MoneyRequestResponse> reject(int id, {required String reason}) async =>
      MoneyRequestResponse.fromJson((await _api.post('/money-requests/$id/reject', body: {'reason': reason}))!);

  Future<MoneyRequestResponse> cancel(int id) async =>
      MoneyRequestResponse.fromJson((await _api.post('/money-requests/$id/cancel'))!);

  /// Plaćanje prihvaćenog zahtjeva s moje kartice u valuti zahtjeva. Server vraća transakciju plaćanja.
  Future<TransactionResponse> pay(int id, {required int fromCardId}) async =>
      TransactionResponse.fromJson((await _api.post('/money-requests/$id/pay', body: {'fromCardId': fromCardId}))!);
}
