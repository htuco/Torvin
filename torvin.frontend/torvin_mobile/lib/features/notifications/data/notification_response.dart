/// Vrsta notifikacije, isto kao `NotificationType` na backendu. Od vrste zavisi na šta pokazuje `relatedEntityId`.
enum NotificationType {
  transactionReceived('TransactionReceived'),
  transactionReversed('TransactionReversed'),
  moneyRequest('MoneyRequest'),
  standingOrderExecuted('StandingOrderExecuted'),
  budgetWarning('BudgetWarning'),
  savingsGoalReached('SavingsGoalReached'),
  cardBlocked('CardBlocked'),
  anomaly('Anomaly'),
  system('System'),
  transactionSent('TransactionSent'),
  cardStatusChanged('CardStatusChanged');

  const NotificationType(this.apiName);

  final String apiName;

  static NotificationType fromApi(String value) => values.firstWhere(
        (type) => type.apiName == value,
        orElse: () => throw FormatException('Nepoznata vrsta notifikacije: $value'),
      );
}

/// Notifikacija iz odgovora `/notifications` (`NotificationResponse` na backendu).
class NotificationResponse {
  const NotificationResponse({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    required this.readAt,
    required this.relatedEntityId,
    required this.createdAt,
  });

  factory NotificationResponse.fromJson(Map<String, dynamic> json) => NotificationResponse(
        id: json['id'] as int,
        type: NotificationType.fromApi(json['type'] as String),
        title: json['title'] as String,
        message: json['message'] as String,
        isRead: json['isRead'] as bool,
        readAt: json['readAt'] == null ? null : DateTime.parse(json['readAt'] as String).toUtc(),
        relatedEntityId: json['relatedEntityId'] as int?,
        createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
      );

  final int id;
  final NotificationType type;
  final String title;
  final String message;
  final bool isRead;
  final DateTime? readAt;

  /// Zapis na koji se notifikacija odnosi (transakcija, kartica, zahtjev...). Ne prikazuje se.
  final int? relatedEntityId;
  final DateTime createdAt;
}
