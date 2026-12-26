import 'package:torvin_core/torvin_core.dart';

/// Transakcija iz pogleda administratora (`AdminTransactionResponse` na backendu): obje strane, jer admin nije
/// učesnik. Čitaju se polja koja ekrani prikazuju, a ID-evi korisnika služe samo da se odredi smjer u detalju korisnika.
class AdminTransactionResponse {
  const AdminTransactionResponse({
    required this.id,
    required this.referenceNumber,
    required this.amount,
    required this.currencyCode,
    required this.transactionTypeCode,
    required this.transactionTypeName,
    required this.transactionStatusCode,
    required this.transactionStatusName,
    required this.senderUserId,
    required this.senderFirstName,
    required this.senderLastName,
    this.senderPhotoKey,
    required this.receiverUserId,
    required this.receiverFirstName,
    required this.receiverLastName,
    this.receiverPhotoKey,
    required this.createdAt,
    this.transactionCategoryName,
    this.note,
    this.senderCardId,
    this.senderCardLast4,
    this.receiverCardLast4,
    this.anomalyScore,
  });

  factory AdminTransactionResponse.fromJson(Map<String, dynamic> json) => AdminTransactionResponse(
    id: json['id'] as int,
    referenceNumber: json['referenceNumber'] as String,
    amount: (json['amount'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    transactionTypeCode: json['transactionTypeCode'] as String,
    transactionTypeName: json['transactionTypeName'] as String,
    transactionStatusCode: json['transactionStatusCode'] as String,
    transactionStatusName: json['transactionStatusName'] as String,
    senderUserId: json['senderUserId'] as int,
    senderFirstName: json['senderFirstName'] as String,
    senderLastName: json['senderLastName'] as String,
    senderPhotoKey: json['senderPhotoKey'] as String?,
    receiverUserId: json['receiverUserId'] as int,
    receiverFirstName: json['receiverFirstName'] as String,
    receiverLastName: json['receiverLastName'] as String,
    receiverPhotoKey: json['receiverPhotoKey'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    transactionCategoryName: json['transactionCategoryName'] as String?,
    note: json['note'] as String?,
    senderCardId: json['senderCardId'] as int?,
    senderCardLast4: json['senderCardLast4'] as String?,
    receiverCardLast4: json['receiverCardLast4'] as String?,
    anomalyScore: (json['anomalyScore'] as num?)?.toDouble(),
  );

  final int id;
  final String referenceNumber;
  final double amount;
  final String currencyCode;
  final String transactionTypeCode;
  final String transactionTypeName;
  final String transactionStatusCode;
  final String transactionStatusName;
  final int senderUserId;
  final String senderFirstName;
  final String senderLastName;
  final String? senderPhotoKey;
  final int receiverUserId;
  final String receiverFirstName;
  final String receiverLastName;
  final String? receiverPhotoKey;
  final DateTime createdAt;
  final String? transactionCategoryName;
  final String? note;

  /// Samo za smjer u detalju kartice.
  final int? senderCardId;
  final String? senderCardLast4;
  final String? receiverCardLast4;

  /// Skor (0–1) samo kad je transakcija označena kao anomalija, inače `null`.
  final double? anomalyScore;

  bool get isAnomaly => anomalyScore != null;

  /// Dopuna administratora: vlasnik kartice je upisan i kao pošiljalac, a kartice pošiljaoca nema.
  bool get isTopUp => transactionTypeCode == TransactionTypeCodes.topUp;

  String get sender => isTopUp ? 'Administrator' : '$senderFirstName $senderLastName';

  String get receiver => '$receiverFirstName $receiverLastName';

  /// "Ime Prezime · •••• 1234", a bez kartice samo ime.
  String get senderWithCard => _withCard(sender, senderCardLast4);

  String get receiverWithCard => _withCard(receiver, receiverCardLast4);

  static String _withCard(String name, String? last4) => last4 == null ? name : '$name · ${CardResponse.mask(last4)}';
}
