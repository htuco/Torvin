import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import 'transaction_filter.dart';
import 'transaction_report_summary_response.dart';

/// Sve transakcije za administratora (`admin/transactions`) i PDF izvještaj za isti filter (`admin/reports`). Samo
/// čitanje: novac pomjeraju korisnici, a admin samo odobravanjem poništenja.
class AdminTransactionsRepository {
  const AdminTransactionsRepository(this._api);

  /// Fiksna veličina stranice tabele admina, kao na Poništenjima.
  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnovija prva (sort na serveru).
  Future<PagedResult<AdminTransactionResponse>> getPage(TransactionFilter filter, {required int page}) async {
    final json = await _api.get('/admin/transactions', query: {'page': page, 'pageSize': pageSize, ...filter.query});
    return PagedResult.fromJson(json!, AdminTransactionResponse.fromJson);
  }

  /// Transakcije jedne kartice, bilo da je s nje poslano ili na nju primljeno.
  Future<PagedResult<AdminTransactionResponse>> getForCard(
    int cardId, {
    required int page,
    required int pageSize,
  }) async {
    final json = await _api.get('/admin/transactions', query: {'page': page, 'pageSize': pageSize, 'cardId': cardId});
    return PagedResult.fromJson(json!, AdminTransactionResponse.fromJson);
  }

  /// Broj svih transakcija za zaglavlje: ukupan broj iz stranice s jednim redom, bez posebnog endpointa.
  Future<int> count() async {
    final json = await _api.get('/admin/transactions', query: {'page': 1, 'pageSize': 1});
    return json!['totalCount'] as int;
  }

  Future<AdminTransactionResponse> getById(int id) async =>
      AdminTransactionResponse.fromJson((await _api.get('/admin/transactions/$id'))!);

  Future<TransactionReportSummaryResponse> getSummary(TransactionFilter filter) async =>
      TransactionReportSummaryResponse.fromJson(
        (await _api.get('/admin/reports/transactions/preview', query: filter.query))!,
      );

  Future<DownloadedFile> downloadPdf(TransactionFilter filter) =>
      _api.download('/admin/reports/transactions/pdf', query: filter.query);
}
