import 'package:torvin_core/torvin_core.dart';

/// Izbor u filteru statusa: jedan status iz šifarnika, ili prijavljene kartice (izgubljene i ukradene zajedno).
typedef CardStatusChoice = ({int? statusId, bool reported});

/// Kartice svih korisnika za administratora (`admin/cards`). Promjenu statusa čuva server (`CardStateMachine`), uz
/// audit, pauzu trajnih naloga i notifikaciju vlasniku.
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

  /// Broj svih kartica za zaglavlje: ukupan broj iz stranice s jednim redom, bez posebnog endpointa.
  Future<int> count() async {
    final json = await _api.get('/admin/cards', query: {'page': 1, 'pageSize': 1});
    return json!['totalCount'] as int;
  }

  Future<CardResponse> getById(int id) async => CardResponse.fromJson((await _api.get('/admin/cards/$id'))!);

  /// Vraća karticu s novim statusom.
  Future<CardResponse> changeStatus(int id, {required int statusId, required String reason}) async =>
      CardResponse.fromJson(
        (await _api.put('/admin/cards/$id/status', body: {'cardStatusId': statusId, 'reason': reason}))!,
      );
}
