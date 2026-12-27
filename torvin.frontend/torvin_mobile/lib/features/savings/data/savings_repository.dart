import 'package:torvin_core/torvin_core.dart';

import 'savings_goal_response.dart';

/// Pozivi `/savings-goals/*` prijavljenog korisnika. Vlasnika server uzima iz tokena, pa tuđi cilj daje 404.
class SavingsRepository {
  const SavingsRepository(this._api);

  final ApiClient _api;

  /// Najnoviji cilj je prvi. `achieved`: `false` aktivni, `true` dostignuti, `null` svi.
  Future<PagedResult<SavingsGoalResponse>> getPage({
    required int page,
    bool? achieved,
    int pageSize = PagedNotifier.pageSize,
  }) async {
    final json = await _api.get(
      '/savings-goals',
      query: {'page': page, 'pageSize': pageSize, 'achieved': achieved},
    );
    return PagedResult.fromJson(json!, SavingsGoalResponse.fromJson);
  }

  Future<SavingsGoalResponse> getById(int id) async =>
      SavingsGoalResponse.fromJson((await _api.get('/savings-goals/$id'))!);

  /// Valuta se bira samo pri kreiranju: uplate i povlačenja idu s kartica te valute.
  Future<SavingsGoalResponse> create({
    required String name,
    required int targetCents,
    required int currencyId,
    required DateTime? deadline,
  }) async => SavingsGoalResponse.fromJson(
    (await _api.post(
      '/savings-goals',
      body: {
        'name': name,
        'targetAmount': MoneyFormatter.fromCents(targetCents),
        'currencyId': currencyId,
        'deadline': deadline == null ? null : DateFormatter.apiDate(deadline),
      },
    ))!,
  );

  Future<SavingsGoalResponse> update(
    int id, {
    required String name,
    required int targetCents,
    required DateTime? deadline,
  }) async => SavingsGoalResponse.fromJson(
    (await _api.put(
      '/savings-goals/$id',
      body: {
        'name': name,
        'targetAmount': MoneyFormatter.fromCents(targetCents),
        'deadline': deadline == null ? null : DateFormatter.apiDate(deadline),
      },
    ))!,
  );

  /// Server briše samo prazan cilj, inače kaže koliko prvo treba povući.
  Future<void> delete(int id) => _api.delete('/savings-goals/$id');

  Future<SavingsGoalResponse> deposit(int id, {required int cardId, required int amountCents}) async =>
      SavingsGoalResponse.fromJson(
        (await _api.post(
          '/savings-goals/$id/deposit',
          body: {'cardId': cardId, 'amount': MoneyFormatter.fromCents(amountCents)},
        ))!,
      );

  Future<SavingsGoalResponse> withdraw(int id, {required int cardId, required int amountCents}) async =>
      SavingsGoalResponse.fromJson(
        (await _api.post(
          '/savings-goals/$id/withdraw',
          body: {'cardId': cardId, 'amount': MoneyFormatter.fromCents(amountCents)},
        ))!,
      );

  /// Uplate i povlačenja, najnovija prva.
  Future<PagedResult<SavingsMovementResponse>> movements(int id, {required int page, SavingsMovementType? type}) async {
    final json = await _api.get(
      '/savings-goals/$id/movements',
      query: {'page': page, 'pageSize': PagedNotifier.pageSize, 'type': type?.apiName},
    );
    return PagedResult.fromJson(json!, SavingsMovementResponse.fromJson);
  }
}
