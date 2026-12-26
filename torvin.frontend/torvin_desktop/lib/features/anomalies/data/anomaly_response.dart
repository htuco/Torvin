import 'package:torvin_core/torvin_core.dart';

/// Ishod pregleda (`AnomalyReviewOutcome` na backendu).
enum AnomalyOutcome {
  cleared('Cleared', 'U redu', StatusTone.success),
  suspicious('Suspicious', 'Sumnjivo', StatusTone.error);

  const AnomalyOutcome(this.apiName, this.label, this.tone);

  final String apiName;
  final String label;
  final StatusTone tone;
}

/// Skor anomalije i doprinos svakog signala (`AnomalyResponse` na backendu). Zbir doprinosa je skor, a računa ga Worker.
class AnomalyResponse {
  const AnomalyResponse({
    required this.id,
    required this.transactionId,
    required this.referenceNumber,
    required this.senderUserId,
    required this.senderCardId,
    required this.sender,
    required this.receiver,
    this.senderPhotoKey,
    this.receiverPhotoKey,
    this.reviewedByPhotoKey,
    required this.amount,
    required this.currencyCode,
    required this.transactionCreatedAt,
    required this.isAnomaly,
    required this.score,
    required this.amountScore,
    required this.frequencyScore,
    required this.timeScore,
    required this.recipientScore,
    required this.outcome,
    required this.reviewNote,
    required this.reviewedAt,
    required this.reviewedBy,
    this.isReviewerSystemAdmin = false,
  });

  factory AnomalyResponse.fromJson(Map<String, dynamic> json) => AnomalyResponse(
    id: json['id'] as int,
    transactionId: json['transactionId'] as int,
    referenceNumber: json['referenceNumber'] as String,
    senderUserId: json['senderUserId'] as int,
    senderCardId: json['senderCardId'] as int?,
    sender: '${json['senderFirstName']} ${json['senderLastName']}',
    receiver: '${json['receiverFirstName']} ${json['receiverLastName']}',
    senderPhotoKey: json['senderPhotoKey'] as String?,
    receiverPhotoKey: json['receiverPhotoKey'] as String?,
    reviewedByPhotoKey: json['reviewedByPhotoKey'] as String?,
    amount: (json['amount'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    transactionCreatedAt: DateTime.parse(json['transactionCreatedAt'] as String).toUtc(),
    isAnomaly: json['isAnomaly'] as bool,
    score: (json['score'] as num).toDouble(),
    amountScore: (json['amountScore'] as num).toDouble(),
    frequencyScore: (json['frequencyScore'] as num).toDouble(),
    timeScore: (json['timeScore'] as num).toDouble(),
    recipientScore: (json['recipientScore'] as num).toDouble(),
    outcome: AnomalyOutcome.values.where((value) => value.apiName == json['reviewOutcome']).firstOrNull,
    reviewNote: json['reviewNote'] as String?,
    reviewedAt: switch (json['reviewedAt']) {
      final String value => DateTime.parse(value).toUtc(),
      _ => null,
    },
    reviewedBy: json['reviewedByFirstName'] == null
        ? null
        : '${json['reviewedByFirstName']} ${json['reviewedByLastName']}',
    isReviewerSystemAdmin: json['isReviewerSystemAdmin'] as bool? ?? false,
  );

  /// Šalje se uz ishod pregleda. Ne prikazuje se.
  final int id;

  /// Veže anomaliju za transakciju. Ne prikazuje se.
  final int transactionId;
  final String referenceNumber;

  /// Otvara profil pošiljaoca. Ne prikazuje se.
  final int senderUserId;

  /// Otvara karticu s koje je novac otišao. Ne prikazuje se.
  final int? senderCardId;
  final String sender;
  final String receiver;
  final String? senderPhotoKey;
  final String? receiverPhotoKey;
  final String? reviewedByPhotoKey;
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

  /// Bez ishoda označena transakcija čeka pregled.
  final AnomalyOutcome? outcome;
  final String? reviewNote;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  final bool isReviewerSystemAdmin;

  /// Šta pregled kaže o transakciji. Ispod praga se ne pregleda.
  (String, StatusTone) get review => switch (outcome) {
    final outcome? => (outcome.label, outcome.tone),
    null when isAnomaly => ('Čeka pregled', StatusTone.warning),
    null => ('Ispod praga', StatusTone.neutral),
  };

  /// Skor i doprinosi za prikaz ("81 %").
  static String percent(double value) => '${(value * 100).round()} %';
}
