import 'package:torvin_core/torvin_core.dart';

import 'card_movement.dart';

/// Razlog prijave kartice, isto kao `CardReportReason` na backendu.
enum CardReportReason {
  lost('Lost'),
  stolen('Stolen');

  const CardReportReason(this.apiName);

  final String apiName;
}

/// Kod koji mobilna prikaže kao QR. Poslije `expiresAt` treba tražiti novi.
class ReceiveCode {
  const ReceiveCode({required this.code, required this.amount, required this.expiresAt, required this.validUntil});

  factory ReceiveCode.fromJson(Map<String, dynamic> json, {required DateTime requestedAt}) => ReceiveCode(
        code: json['code'] as String,
        amount: (json['amount'] as num?)?.toDouble(),
        expiresAt: DateTime.parse(json['expiresAt'] as String).toUtc(),
        validUntil: requestedAt.add(receiveCodeLifetime),
      );

  final String code;

  /// Iznos koji pošiljalac dobija popunjen, ako ga je primalac zadao.
  final double? amount;

  /// Rok sa servera, za prikaz.
  final DateTime expiresAt;

  /// Rok po satu telefona, za odbrojavanje. Računa se od slanja zahtjeva, pa pogrešan sat na telefonu ne pokaže nov
  /// kod kao istekao, a kod se sakrije prije nego što istekne na serveru.
  final DateTime validUntil;
}

/// Koliko kod važi. Isto kao `ReceiveCodeService.Lifetime` na backendu, koji rok i provjerava.
const Duration receiveCodeLifetime = Duration(minutes: 15);

/// Pozivi `/cards/*` prijavljenog korisnika. Vlasnika server uzima iz tokena, pa se `userId` nikad ne šalje.
class CardsRepository {
  const CardsRepository(this._api);

  final ApiClient _api;

  /// Najnovija kartica je prva (sort na serveru).
  Future<PagedResult<CardResponse>> getPage({
    required int page,
    int? cardStatusId,
    int? cardTypeId,
    int? currencyId,
  }) async {
    final json = await _api.get('/cards', query: {
      'page': page,
      'pageSize': PagedNotifier.pageSize,
      'cardStatusId': cardStatusId,
      'cardTypeId': cardTypeId,
      'currencyId': currencyId,
    });
    return PagedResult.fromJson(json!, CardResponse.fromJson);
  }

  /// Koliko kartica ima dati status. Stranica od jednog reda je dovoljna, jer se čita samo `totalCount`.
  Future<int> countByStatus(int cardStatusId) async {
    final json = await _api.get('/cards', query: {'cardStatusId': cardStatusId, 'pageSize': 1});
    return PagedResult.fromJson(json!, CardResponse.fromJson).totalCount;
  }

  Future<CardResponse> getById(int id) async => CardResponse.fromJson((await _api.get('/cards/$id'))!);

  /// Pun broj ide samo u tijelo zahtjeva. Server ga provjeri, a čuva samo zadnje 4 cifre i mrežu.
  Future<CardResponse> create({
    required int cardTypeId,
    required int currencyId,
    required String? name,
    required String cardNumber,
    required String expiry,
  }) async {
    final json = await _api.post('/cards', body: {
      'cardTypeId': cardTypeId,
      'currencyId': currencyId,
      'name': name,
      'cardNumber': cardNumber,
      'expiry': expiry,
    });
    return CardResponse.fromJson(json!);
  }

  Future<CardResponse> verify(int id, {required String code}) async =>
      CardResponse.fromJson((await _api.post('/cards/$id/verify', body: {'code': code}))!);

  Future<void> resendCode(int id) => _api.post('/cards/$id/resend-code');

  /// Na primarnu karticu stiže novac poslan meni.
  Future<CardResponse> setDefault(int id) async => CardResponse.fromJson((await _api.post('/cards/$id/default'))!);

  Future<CardResponse> block(int id) async => CardResponse.fromJson((await _api.post('/cards/$id/block'))!);

  Future<CardResponse> unblock(int id) async => CardResponse.fromJson((await _api.post('/cards/$id/unblock'))!);

  /// Najnovije promjene balansa kartice: transakcije i štednja.
  Future<List<CardMovement>> latestMovements(int id, {required int count}) async => PagedResult.fromJson(
    (await _api.get('/cards/$id/movements', query: {'page': 1, 'pageSize': count}))!,
    CardMovement.fromJson,
  ).items;

  /// Otkazuje karticu na čekanju: server je zatvara, pa više ne zauzima mjesto u granici otvorenih kartica.
  Future<CardResponse> cancel(int id) async => CardResponse.fromJson((await _api.post('/cards/$id/cancel'))!);

  Future<CardResponse> report(int id, {required CardReportReason reason, String? note}) async =>
      CardResponse.fromJson((await _api.post('/cards/$id/report', body: {'reason': reason.apiName, 'note': note}))!);

  /// Cijeli balans izgubljene, ukradene ili istekle kartice ide na moju aktivnu karticu iste valute. Iznos ne šalje klijent.
  Future<TransactionResponse> moveBalance(int id, {required int toCardId}) async =>
      TransactionResponse.fromJson((await _api.post('/cards/$id/move-balance', body: {'toCardId': toCardId}))!);

  /// Iznos s aktivne kartice na moju drugu aktivnu karticu iste valute.
  Future<void> transferToOwnCard(int id, {required int toCardId, required int amountCents}) => _api.post(
    '/cards/$id/move-balance',
    body: {'toCardId': toCardId, 'amount': MoneyFormatter.fromCents(amountCents)},
  );

  /// `amountCents` je opcioni iznos u kodu. API dobija decimalni broj (`50.0`), a bez iznosa se parametar ne šalje.
  Future<ReceiveCode> receiveCode(int id, {required DateTime requestedAt, int? amountCents}) async {
    final amount = amountCents == null ? null : MoneyFormatter.fromCents(amountCents);
    final json = await _api.get('/cards/$id/receive-code', query: {'amount': amount});
    return ReceiveCode.fromJson(json!, requestedAt: requestedAt);
  }
}
