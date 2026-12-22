/// Skor anomalije i doprinos svakog signala (`AnomalyResponse` na backendu). Zbir doprinosa je skor, a računa ga Worker.
class AnomalyResponse {
  const AnomalyResponse({
    required this.transactionId,
    required this.score,
    required this.amountScore,
    required this.frequencyScore,
    required this.timeScore,
    required this.recipientScore,
  });

  factory AnomalyResponse.fromJson(Map<String, dynamic> json) => AnomalyResponse(
    transactionId: json['transactionId'] as int,
    score: (json['score'] as num).toDouble(),
    amountScore: (json['amountScore'] as num).toDouble(),
    frequencyScore: (json['frequencyScore'] as num).toDouble(),
    timeScore: (json['timeScore'] as num).toDouble(),
    recipientScore: (json['recipientScore'] as num).toDouble(),
  );

  /// Veže anomaliju za transakciju. Ne prikazuje se.
  final int transactionId;

  /// Od 0 do 1.
  final double score;
  final double amountScore;
  final double frequencyScore;
  final double timeScore;
  final double recipientScore;

  /// Skor i doprinosi za prikaz ("81 %").
  static String percent(double value) => '${(value * 100).round()} %';
}
