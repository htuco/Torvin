import '../widgets/status_chip.dart';

/// Status zahtjeva za poništenje, isto kao `ReversalRequestStatus` na backendu. Prelaze čuva server
/// (`ReversalRequestStateMachine`): o zahtjevu na čekanju odlučuje administrator, a podnosilac ga može otkazati.
enum ReversalRequestStatus {
  pending('Pending'),
  approved('Approved'),
  rejected('Rejected'),
  cancelled('Cancelled');

  const ReversalRequestStatus(this.apiName);

  final String apiName;

  static ReversalRequestStatus fromApi(String value) => values.firstWhere(
    (status) => status.apiName == value,
    orElse: () => throw FormatException('Nepoznat status zahtjeva za poništenje: $value'),
  );
}

/// Zahtjev za poništenje transakcije (`ReversalRequestResponse` na backendu), isti za korisnika i administratora.
/// Iznos i valuta su iz originalne transakcije.
class ReversalRequestResponse {
  const ReversalRequestResponse({
    required this.id,
    required this.transactionId,
    required this.transactionReferenceNumber,
    required this.amount,
    required this.currencyCode,
    required this.requestedByUserId,
    required this.requestedByFirstName,
    required this.requestedByLastName,
    this.requestedByPhotoKey,
    required this.reason,
    required this.status,
    required this.decisionReason,
    required this.createdAt,
    required this.decidedAt,
    required this.correctiveTransactionId,
  });

  factory ReversalRequestResponse.fromJson(Map<String, dynamic> json) => ReversalRequestResponse(
    id: json['id'] as int,
    transactionId: json['transactionId'] as int,
    transactionReferenceNumber: json['transactionReferenceNumber'] as String,
    amount: (json['amount'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    requestedByUserId: json['requestedByUserId'] as int,
    requestedByFirstName: json['requestedByFirstName'] as String,
    requestedByLastName: json['requestedByLastName'] as String,
    requestedByPhotoKey: json['requestedByPhotoKey'] as String?,
    reason: json['reason'] as String,
    status: ReversalRequestStatus.fromApi(json['status'] as String),
    decisionReason: json['decisionReason'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    decidedAt: json['decidedAt'] == null ? null : DateTime.parse(json['decidedAt'] as String).toUtc(),
    correctiveTransactionId: json['correctiveTransactionId'] as int?,
  );

  final int id;

  /// Transakcija koja se poništava. Ne prikazuje se, a za podršku je tu referentni broj.
  final int transactionId;
  final String transactionReferenceNumber;
  final double amount;
  final String currencyCode;

  /// Podnosilac (pošiljalac transakcije). Ne prikazuje se.
  final int requestedByUserId;
  final String requestedByFirstName;
  final String requestedByLastName;
  final String? requestedByPhotoKey;
  final String reason;
  final ReversalRequestStatus status;

  /// Obrazloženje administratora kad je zahtjev odbijen.
  final String? decisionReason;
  final DateTime createdAt;
  final DateTime? decidedAt;

  /// Transakcija kojom je novac vraćen, kad je zahtjev odobren. Ne prikazuje se.
  final int? correctiveTransactionId;
}

/// Naziv i ton statusa zahtjeva za poništenje, isti na mobilnoj i desktopu. API šalje samo kod statusa (enum).
extension ReversalRequestStatusLabel on ReversalRequestStatus {
  String get label => switch (this) {
    ReversalRequestStatus.pending => 'Na čekanju',
    ReversalRequestStatus.approved => 'Odobren',
    ReversalRequestStatus.rejected => 'Odbijen',
    ReversalRequestStatus.cancelled => 'Otkazan',
  };

  /// Čeka odluku je upozorenje, odobren (novac vraćen) uspjeh, odbijen greška, a otkazan neutralan.
  StatusTone get tone => switch (this) {
    ReversalRequestStatus.pending => StatusTone.warning,
    ReversalRequestStatus.approved => StatusTone.success,
    ReversalRequestStatus.rejected => StatusTone.error,
    ReversalRequestStatus.cancelled => StatusTone.neutral,
  };
}
