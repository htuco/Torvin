/// Skor anomalije i doprinos svakog signala (`AnomalyResponse` na backendu). Zbir doprinosa je skor, a računa ga Worker.
class AnomalyResponse {
  const AnomalyResponse({
    required this.transactionId,
    required this.referenceNumber,
    required this.senderUserId,
    required this.sender,
    required this.receiver,
    required this.amount,
    required this.currencyCode,
    required this.transactionCreatedAt,
    required this.isAnomaly,
    required this.score,
    required this.amountScore,
    required this.frequencyScore,
    required this.timeScore,
    required this.recipientScore,
  });

  factory AnomalyResponse.fromJson(Map<String, dynamic> json) => AnomalyResponse(
    transactionId: json['transactionId'] as int,
    referenceNumber: json['referenceNumber'] as String,
    senderUserId: json['senderUserId'] as int,
    sender: '${json['senderFirstName']} ${json['senderLastName']}',
    receiver: '${json['receiverFirstName']} ${json['receiverLastName']}',
    amount: (json['amount'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    transactionCreatedAt: DateTime.parse(json['transactionCreatedAt'] as String).toUtc(),
    isAnomaly: json['isAnomaly'] as bool,
    score: (json['score'] as num).toDouble(),
    amountScore: (json['amountScore'] as num).toDouble(),
    frequencyScore: (json['frequencyScore'] as num).toDouble(),
    timeScore: (json['timeScore'] as num).toDouble(),
    recipientScore: (json['recipientScore'] as num).toDouble(),
  );

  /// Veže anomaliju za transakciju. Ne prikazuje se.
  final int transactionId;
  final String referenceNumber;

  /// Otvara profil pošiljaoca. Ne prikazuje se.
  final int senderUserId;
  final String sender;
  final String receiver;
  final double amount;
  final String currencyCode;
  final DateTime transactionCreatedAt;

  /// Skor je iznad praga. Provjerena transakcija ispod praga također ima skor.
  final bool isAnomaly;

  /// Od 0 do 1.
  final double score;
  final double amountScore;
  final double frequencyScore;
  final double timeScore;
  final double recipientScore;

  /// Skor i doprinosi za prikaz ("81 %").
  static String percent(double value) => '${(value * 100).round()} %';
}
