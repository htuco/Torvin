import 'package:torvin_core/torvin_core.dart';

/// Zahtjev za novac iz mog pogleda (`MoneyRequestResponse` na backendu): `sent` sam poslao ja, `received` traži
/// novac od mene. Druga strana je onaj drugi učesnik.
class MoneyRequestResponse {
  const MoneyRequestResponse({
    required this.id,
    required this.direction,
    required this.counterpartyUserId,
    required this.counterpartyFirstName,
    required this.counterpartyLastName,
    this.counterpartyPhotoKey,
    required this.amount,
    required this.currencyId,
    required this.currencyCode,
    required this.note,
    required this.status,
    required this.rejectionReason,
    this.cancellationReason,
    required this.createdAt,
    required this.respondedAt,
    required this.transactionId,
  });

  factory MoneyRequestResponse.fromJson(Map<String, dynamic> json) => MoneyRequestResponse(
    id: json['id'] as int,
    direction: TransactionDirection.fromApi(json['direction'] as String),
    counterpartyUserId: json['counterpartyUserId'] as int,
    counterpartyFirstName: json['counterpartyFirstName'] as String,
    counterpartyLastName: json['counterpartyLastName'] as String,
    counterpartyPhotoKey: json['counterpartyPhotoKey'] as String?,
    amount: (json['amount'] as num).toDouble(),
    currencyId: json['currencyId'] as int,
    currencyCode: json['currencyCode'] as String,
    note: json['note'] as String?,
    status: MoneyRequestStatus.fromApi(json['status'] as String),
    rejectionReason: json['rejectionReason'] as String?,
    cancellationReason: json['cancellationReason'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    respondedAt: json['respondedAt'] == null ? null : DateTime.parse(json['respondedAt'] as String).toUtc(),
    transactionId: json['transactionId'] as int?,
  );

  final int id;
  final TransactionDirection direction;

  /// Druga strana. Ne prikazuje se.
  final int counterpartyUserId;
  final String counterpartyFirstName;
  final String counterpartyLastName;
  final String? counterpartyPhotoKey;
  final double amount;
  final int currencyId;
  final String currencyCode;
  final String? note;
  final MoneyRequestStatus status;

  /// Razlog koji je platilac upisao kad je odbio zahtjev.
  final String? rejectionReason;

  /// Razlog administratora. Zahtjev koji je otkazao podnosilac ga nema.
  final String? cancellationReason;
  final DateTime createdAt;
  final DateTime? respondedAt;

  /// Transakcija kojom je zahtjev plaćen. Ne prikazuje se, nego vodi na detalje transakcije.
  final int? transactionId;

  String get counterpartyName => '$counterpartyFirstName $counterpartyLastName';

  /// Novac se traži od mene, pa ja odgovaram i plaćam.
  bool get isReceived => direction == TransactionDirection.received;
}
