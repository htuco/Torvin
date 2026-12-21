import 'package:torvin_core/torvin_core.dart';

import 'budget_response.dart';

/// Pozivi `/budgets/*` prijavljenog korisnika. Vlasnika server uzima iz tokena, pa tuđi budžet daje 404.
class BudgetRepository {
  const BudgetRepository(this._api);

  final ApiClient _api;

  /// Budžeti jednog mjeseca, po nazivu kategorije.
  Future<PagedResult<BudgetResponse>> getPage({required int year, required int month, required int page}) async {
    final json = await _api.get(
      '/budgets',
      query: {'month': DateFormatter.apiMonth(year, month), 'page': page, 'pageSize': PagedNotifier.pageSize},
    );
    return PagedResult.fromJson(json!, BudgetResponse.fromJson);
  }

  Future<BudgetResponse> getById(int id) async => BudgetResponse.fromJson((await _api.get('/budgets/$id'))!);

  /// Kategorija, valuta i mjesec se biraju samo pri kreiranju: druga kategorija ili mjesec je drugi budžet.
  Future<BudgetResponse> create({
    required int categoryId,
    required int currencyId,
    required int year,
    required int month,
    required int limitCents,
  }) async => BudgetResponse.fromJson(
    (await _api.post(
      '/budgets',
      body: {
        'transactionCategoryId': categoryId,
        'currencyId': currencyId,
        'year': year,
        'month': month,
        'limitAmount': MoneyFormatter.fromCents(limitCents),
      },
    ))!,
  );

  Future<BudgetResponse> update(int id, {required int limitCents}) async => BudgetResponse.fromJson(
    (await _api.put('/budgets/$id', body: {'limitAmount': MoneyFormatter.fromCents(limitCents)}))!,
  );

  Future<void> delete(int id) => _api.delete('/budgets/$id');
}
