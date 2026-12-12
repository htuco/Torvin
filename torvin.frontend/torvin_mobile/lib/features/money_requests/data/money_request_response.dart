import 'package:torvin_core/torvin_core.dart';

/// Status zahtjeva za novac, isto kao `MoneyRequestStatus` na backendu. Prelaze čuva server
/// (`MoneyRequestStateMachine`): plaćen, odbijen i otkazan zahtjev su konačni.
enum MoneyRequestStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected'),
  paid('Paid'),
  cancelled('Cancelled');

  const MoneyRequestStatus(this.apiName);

  final String apiName;

  static MoneyRequestStatus fromApi(String value) => values.firstWhere(
    (status) => status.apiName == value,
    orElse: () => throw FormatException('Nepoznat status zahtjeva za novac: $value'),
  );
}

/// Zahtjev za novac iz mog pogleda (`MoneyRequestResponse` na backendu): `sent` sam poslao ja, `received` traži
/// novac od mene. Druga strana je onaj drugi učesnik.
class MoneyRequestResponse {
  const MoneyRequestResponse({
    required this.id,
    required this.direction,
    required this.counterpartyUserId,
    required this.counterpartyFirstName,
    required this.counterpartyLastName,
    required this.amount,
    required this.currencyId,
    required this.currencyCode,
    required this.note,
    required this.status,
    required this.rejectionReason,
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
    amount: (json['amount'] as num).toDouble(),
    currencyId: json['currencyId'] as int,
    currencyCode: json['currencyCode'] as String,
    note: json['note'] as String?,
    status: MoneyRequestStatus.fromApi(json['status'] as String),
    rejectionReason: json['rejectionReason'] as String?,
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
  final double amount;
  final int currencyId;
  final String currencyCode;
  final String? note;
  final MoneyRequestStatus status;

  /// Razlog koji je platilac upisao kad je odbio zahtjev.
  final String? rejectionReason;
  final DateTime createdAt;
  final DateTime? respondedAt;

  /// Transakcija kojom je zahtjev plaćen. Ne prikazuje se, nego vodi na detalje transakcije.
  final int? transactionId;

  String get counterpartyName => '$counterpartyFirstName $counterpartyLastName';

  /// Novac se traži od mene, pa ja odgovaram i plaćam.
  bool get isReceived => direction == TransactionDirection.received;
}
