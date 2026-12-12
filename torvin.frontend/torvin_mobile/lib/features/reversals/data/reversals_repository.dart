import 'package:torvin_core/torvin_core.dart';

/// Zahtjevi za poništenje prijavljenog korisnika. Podnosioca server uzima iz tokena, a poništenje tuđe transakcije
/// ili otkazivanje tuđeg zahtjeva odbija.
class ReversalsRepository {
  const ReversalsRepository(this._api);

  final ApiClient _api;

  /// Najnoviji zahtjev za transakciju (sort na serveru) ili `null` kad ga nema. Otkazan zahtjev ostaje u listi, a
  /// novi se smije poslati tek kad je zadnji otkazan.
  Future<ReversalRequestResponse?> forTransaction(int transactionId) async {
    final json = await _api.get(
      '/reversal-requests',
      query: {'page': 1, 'pageSize': 1, 'transactionId': transactionId},
    );
    final page = PagedResult.fromJson(json!, ReversalRequestResponse.fromJson);
    return page.items.firstOrNull;
  }

  Future<ReversalRequestResponse> create(int transactionId, {required String reason}) async =>
      ReversalRequestResponse.fromJson(
        (await _api.post('/transactions/$transactionId/reversal-requests', body: {'reason': reason}))!,
      );

  Future<ReversalRequestResponse> cancel(int id) async =>
      ReversalRequestResponse.fromJson((await _api.post('/reversal-requests/$id/cancel'))!);
}
