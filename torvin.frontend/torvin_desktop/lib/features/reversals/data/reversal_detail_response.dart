import 'package:torvin_core/torvin_core.dart';

/// Originalna transakcija u detaljima zahtjeva za poništenje (`ReversalTransactionResponse` na backendu), s obje
/// strane: ko je poslao i ko je primio. ID-evi transakcije i učesnika se ne čitaju, jer se na ekranu ne prikazuju,
/// a za podršku je broj reference.
class ReversalTransactionResponse {
  const ReversalTransactionResponse({
    required this.referenceNumber,
    required this.amount,
    required this.currencyCode,
    required this.transactionTypeName,
    required this.transactionStatusName,
    required this.note,
    required this.senderFirstName,
    required this.senderLastName,
    this.senderPhotoKey,
    required this.senderCardLast4,
    required this.receiverFirstName,
    required this.receiverLastName,
    this.receiverPhotoKey,
    required this.receiverCardLast4,
    required this.createdAt,
  });

  factory ReversalTransactionResponse.fromJson(Map<String, dynamic> json) => ReversalTransactionResponse(
    referenceNumber: json['referenceNumber'] as String,
    amount: (json['amount'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    transactionTypeName: json['transactionTypeName'] as String,
    transactionStatusName: json['transactionStatusName'] as String,
    note: json['note'] as String?,
    senderFirstName: json['senderFirstName'] as String,
    senderLastName: json['senderLastName'] as String,
    senderPhotoKey: json['senderPhotoKey'] as String?,
    senderCardLast4: json['senderCardLast4'] as String?,
    receiverFirstName: json['receiverFirstName'] as String,
    receiverLastName: json['receiverLastName'] as String,
    receiverPhotoKey: json['receiverPhotoKey'] as String?,
    receiverCardLast4: json['receiverCardLast4'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
  );

  final String referenceNumber;
  final double amount;
  final String currencyCode;
  final String transactionTypeName;
  final String transactionStatusName;
  final String? note;
  final String senderFirstName;
  final String senderLastName;
  final String? senderPhotoKey;

  /// Zadnje 4 cifre kartice; `null` kad strana nema karticu (npr. uplata sistema).
  final String? senderCardLast4;
  final String receiverFirstName;
  final String receiverLastName;
  final String? receiverPhotoKey;
  final String? receiverCardLast4;
  final DateTime createdAt;

  /// "Ime Prezime · •••• 1234", a bez kartice samo ime.
  String get sender => _participant(senderFirstName, senderLastName, senderCardLast4);

  String get receiver => _participant(receiverFirstName, receiverLastName, receiverCardLast4);

  static String _participant(String firstName, String lastName, String? cardLast4) =>
      cardLast4 == null ? '$firstName $lastName' : '$firstName $lastName · •••• $cardLast4';
}

/// Detalji zahtjeva za poništenje za administratora (`ReversalRequestDetailResponse`): zahtjev, originalna
/// transakcija, a kad je odlučen i ko je odlučio i broj korektivne transakcije.
class ReversalRequestDetailResponse {
  const ReversalRequestDetailResponse({
    required this.request,
    required this.originalTransaction,
    required this.correctiveTransactionReferenceNumber,
    required this.decidedByFirstName,
    required this.decidedByLastName,
    this.decidedByPhotoKey,
    this.isDeciderSystemAdmin = false,
  });

  factory ReversalRequestDetailResponse.fromJson(Map<String, dynamic> json) => ReversalRequestDetailResponse(
    request: ReversalRequestResponse.fromJson(json['request'] as Map<String, dynamic>),
    originalTransaction: ReversalTransactionResponse.fromJson(json['originalTransaction'] as Map<String, dynamic>),
    correctiveTransactionReferenceNumber: json['correctiveTransactionReferenceNumber'] as String?,
    decidedByFirstName: json['decidedByFirstName'] as String?,
    decidedByLastName: json['decidedByLastName'] as String?,
    decidedByPhotoKey: json['decidedByPhotoKey'] as String?,
    isDeciderSystemAdmin: json['isDeciderSystemAdmin'] as bool? ?? false,
  );

  final ReversalRequestResponse request;
  final ReversalTransactionResponse originalTransaction;

  /// Broj reference transakcije kojom je novac vraćen, kad je zahtjev odobren.
  final String? correctiveTransactionReferenceNumber;
  final String? decidedByFirstName;
  final String? decidedByLastName;
  final String? decidedByPhotoKey;
  final bool isDeciderSystemAdmin;

  /// Ime administratora koji je odlučio; `null` dok zahtjev čeka ili kad ga je podnosilac otkazao.
  String? get decidedBy => decidedByFirstName == null ? null : '$decidedByFirstName $decidedByLastName';
}
