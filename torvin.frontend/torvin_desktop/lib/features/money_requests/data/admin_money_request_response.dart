import 'package:torvin_core/torvin_core.dart';

/// Zahtjev za novac iz pogleda administratora (`AdminMoneyRequestResponse` na backendu): podnosilac traži novac od
/// platioca.
class AdminMoneyRequestResponse {
  const AdminMoneyRequestResponse({
    required this.id,
    required this.requester,
    required this.payer,
    this.requesterPhotoKey,
    this.payerPhotoKey,
    required this.amount,
    required this.currencyCode,
    required this.note,
    required this.status,
    required this.rejectionReason,
    required this.cancellationReason,
    required this.createdAt,
    required this.respondedAt,
    required this.transactionId,
  });

  factory AdminMoneyRequestResponse.fromJson(Map<String, dynamic> json) => AdminMoneyRequestResponse(
    id: json['id'] as int,
    requester: '${json['requesterFirstName']} ${json['requesterLastName']}',
    payer: '${json['payerFirstName']} ${json['payerLastName']}',
    requesterPhotoKey: json['requesterPhotoKey'] as String?,
    payerPhotoKey: json['payerPhotoKey'] as String?,
    amount: (json['amount'] as num).toDouble(),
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
  final String requester;
  final String payer;
  final String? requesterPhotoKey;
  final String? payerPhotoKey;
  final double amount;
  final String currencyCode;
  final String? note;
  final MoneyRequestStatus status;
  final String? rejectionReason;

  /// Razlog administratora. Zahtjev koji je otkazao podnosilac ga nema.
  final String? cancellationReason;
  final DateTime createdAt;
  final DateTime? respondedAt;

  /// Transakcija kojom je zahtjev plaćen. Ne prikazuje se, nego vodi na njene detalje.
  final int? transactionId;
}
