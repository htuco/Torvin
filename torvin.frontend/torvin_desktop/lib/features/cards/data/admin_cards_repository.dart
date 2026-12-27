import 'package:torvin_core/torvin_core.dart';

import '../../../shared/report_summary_response.dart';

/// Izbor u filteru statusa: jedan status iz šifarnika, ili prijavljene kartice (izgubljene i ukradene zajedno).
typedef CardStatusChoice = ({int? statusId, bool reported});

/// Kartice svih korisnika za administratora (`admin/cards`). Promjenu statusa čuva server (`CardStateMachine`), uz
/// audit, pauzu trajnih naloga i notifikaciju vlasniku. Dopuna je transakcija koju vlasnik vidi u historiji.
class AdminCardsRepository {
  const AdminCardsRepository(this._api);

  /// Fiksna veličina stranice tabele admina, kao na Poništenjima.
  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnovija prva (sort na serveru). `fts` traži po vlasniku, nazivu kartice i zadnje 4 cifre.
  Future<PagedResult<CardResponse>> getPage({
    required int page,
    required CardStatusChoice status,
    int? typeId,
    String fts = '',
  }) async {
    final json = await _api.get(
      '/admin/cards',
      query: {
        'page': page,
        'pageSize': pageSize,
        'cardStatusId': status.statusId,
        'isReported': status.reported ? true : null,
        'cardTypeId': typeId,
        'fts': fts.isEmpty ? null : fts,
      },
    );
    return PagedResult.fromJson(json!, CardResponse.fromJson);
  }

  /// Zbirovi izvještaja stanja kartica, za iste filtere koje ima lista. `null` su svi statusi i svi tipovi.
  Future<ReportSummaryResponse> getReportSummary({int? statusId, int? typeId}) async => ReportSummaryResponse.cards(
    (await _api.get('/admin/reports/cards/preview', query: _reportQuery(statusId, typeId)))!,
  );

  Future<DownloadedFile> downloadReportPdf({int? statusId, int? typeId}) =>
      _api.download('/admin/reports/cards/pdf', query: _reportQuery(statusId, typeId));

  static Map<String, Object?> _reportQuery(int? statusId, int? typeId) => {
    'cardStatusId': statusId,
    'cardTypeId': typeId,
  };

  /// Broj svih kartica za zaglavlje: ukupan broj iz stranice s jednim redom, bez posebnog endpointa.
  Future<int> count() async {
    final json = await _api.get('/admin/cards', query: {'page': 1, 'pageSize': 1});
    return json!['totalCount'] as int;
  }

  Future<CardResponse> getById(int id) async => CardResponse.fromJson((await _api.get('/admin/cards/$id'))!);

  /// Dodaje novac na aktivnu karticu. Novo stanje se poslije čita s kartice.
  Future<void> topUp(int id, {required int amountCents, required String reason}) => _api.post(
    '/admin/cards/$id/top-up',
    body: {'amount': MoneyFormatter.fromCents(amountCents), 'reason': reason},
  );

  /// Vraća karticu s novim statusom.
  Future<CardResponse> changeStatus(int id, {required int statusId, required String reason}) async =>
      CardResponse.fromJson(
        (await _api.put('/admin/cards/$id/status', body: {'cardStatusId': statusId, 'reason': reason}))!,
      );
}
