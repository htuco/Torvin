/// Transakcija iz pogleda administratora (`AdminTransactionResponse` na backendu): obje strane, jer admin nije
/// učesnik. Čitaju se polja koja ekrani prikazuju, a ID-evi korisnika služe samo da se odredi smjer u detalju korisnika.
class AdminTransactionResponse {
  const AdminTransactionResponse({
    required this.id,
    required this.referenceNumber,
    required this.amount,
    required this.currencyCode,
    required this.transactionTypeName,
    required this.transactionStatusCode,
    required this.transactionStatusName,
    required this.senderUserId,
    required this.senderFirstName,
    required this.senderLastName,
    required this.receiverUserId,
    required this.receiverFirstName,
    required this.receiverLastName,
    required this.createdAt,
  });

  factory AdminTransactionResponse.fromJson(Map<String, dynamic> json) => AdminTransactionResponse(
    id: json['id'] as int,
    referenceNumber: json['referenceNumber'] as String,
    amount: (json['amount'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    transactionTypeName: json['transactionTypeName'] as String,
    transactionStatusCode: json['transactionStatusCode'] as String,
    transactionStatusName: json['transactionStatusName'] as String,
    senderUserId: json['senderUserId'] as int,
    senderFirstName: json['senderFirstName'] as String,
    senderLastName: json['senderLastName'] as String,
    receiverUserId: json['receiverUserId'] as int,
    receiverFirstName: json['receiverFirstName'] as String,
    receiverLastName: json['receiverLastName'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
  );

  final int id;
  final String referenceNumber;
  final double amount;
  final String currencyCode;
  final String transactionTypeName;
  final String transactionStatusCode;
  final String transactionStatusName;
  final int senderUserId;
  final String senderFirstName;
  final String senderLastName;
  final int receiverUserId;
  final String receiverFirstName;
  final String receiverLastName;
  final DateTime createdAt;

  String get sender => '$senderFirstName $senderLastName';

  String get receiver => '$receiverFirstName $receiverLastName';
}
