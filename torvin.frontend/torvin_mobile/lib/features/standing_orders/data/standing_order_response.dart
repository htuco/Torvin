/// Status trajnog naloga, isto kao `StandingOrderStatus` na backendu. Prelaze čuva server
/// (`StandingOrderStateMachine`): otkazan, završen i neuspio nalog su konačni.
enum StandingOrderStatus {
  active('Active'),
  paused('Paused'),
  cancelled('Cancelled'),
  completed('Completed'),
  failed('Failed');

  const StandingOrderStatus(this.apiName);

  final String apiName;

  static StandingOrderStatus fromApi(String value) => values.firstWhere(
    (status) => status.apiName == value,
    orElse: () => throw FormatException('Nepoznat status trajnog naloga: $value'),
  );

  /// Iznos, kartica i termini se mijenjaju dok nalog još može biti izvršen (`StandingOrderStateMachine.CanEdit`).
  bool get canEdit => this == active || this == paused;
}

/// Koliko često se nalog izvršava, isto kao `StandingOrderFrequency` na backendu.
enum StandingOrderFrequency {
  once('Once'),
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly');

  const StandingOrderFrequency(this.apiName);

  final String apiName;

  static StandingOrderFrequency fromApi(String value) => values.firstWhere(
    (frequency) => frequency.apiName == value,
    orElse: () => throw FormatException('Nepoznata učestalost trajnog naloga: $value'),
  );
}

enum StandingOrderExecutionStatus {
  succeeded('Succeeded'),
  failed('Failed');

  const StandingOrderExecutionStatus(this.apiName);

  final String apiName;

  static StandingOrderExecutionStatus fromApi(String value) => values.firstWhere(
    (status) => status.apiName == value,
    orElse: () => throw FormatException('Nepoznat ishod izvršenja naloga: $value'),
  );
}

/// Datum bez vremena (`DateOnly` na backendu, "2026-04-30").
DateTime _date(String value) => DateTime.parse(value);

/// Datum za API: "2026-04-30".
String apiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Moj trajni nalog (`StandingOrderResponse` na backendu). Valuta je valuta izvorne kartice, a sljedeće izvršenje
/// postoji samo dok je nalog aktivan.
class StandingOrderResponse {
  const StandingOrderResponse({
    required this.id,
    required this.sourceCardId,
    required this.sourceCardName,
    required this.sourceCardLast4,
    required this.currencyCode,
    required this.recipientUserId,
    required this.recipientFirstName,
    required this.recipientLastName,
    required this.amount,
    required this.note,
    required this.frequency,
    required this.startDate,
    required this.endDate,
    required this.nextExecutionAt,
    required this.status,
    required this.createdAt,
  });

  factory StandingOrderResponse.fromJson(Map<String, dynamic> json) => StandingOrderResponse(
    id: json['id'] as int,
    sourceCardId: json['sourceCardId'] as int,
    sourceCardName: json['sourceCardName'] as String?,
    sourceCardLast4: json['sourceCardLast4'] as String,
    currencyCode: json['currencyCode'] as String,
    recipientUserId: json['recipientUserId'] as int,
    recipientFirstName: json['recipientFirstName'] as String,
    recipientLastName: json['recipientLastName'] as String,
    amount: (json['amount'] as num).toDouble(),
    note: json['note'] as String?,
    frequency: StandingOrderFrequency.fromApi(json['frequency'] as String),
    startDate: _date(json['startDate'] as String),
    endDate: json['endDate'] == null ? null : _date(json['endDate'] as String),
    nextExecutionAt: json['nextExecutionAt'] == null ? null : DateTime.parse(json['nextExecutionAt'] as String).toUtc(),
    status: StandingOrderStatus.fromApi(json['status'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
  );

  final int id;

  /// Ne prikazuje se, nego bira karticu u formi izmjene.
  final int sourceCardId;
  final String? sourceCardName;
  final String sourceCardLast4;
  final String currencyCode;

  /// Ne prikazuje se.
  final int recipientUserId;
  final String recipientFirstName;
  final String recipientLastName;
  final double amount;
  final String? note;
  final StandingOrderFrequency frequency;

  /// Lokalni kalendarski dani, bez vremena.
  final DateTime startDate;
  final DateTime? endDate;

  /// UTC trenutak sljedećeg izvršenja (08:00 po lokalnom vremenu).
  final DateTime? nextExecutionAt;
  final StandingOrderStatus status;
  final DateTime createdAt;

  String get recipientName => '$recipientFirstName $recipientLastName';

  /// "Glavna •••• 4821", kao kartica u historiji.
  String get cardLabel => [?sourceCardName, '•••• $sourceCardLast4'].join(' ');
}

/// Jedan pokušaj izvršenja: termin, redni broj pokušaja tog termina i ishod. Uspjeh pokazuje na transakciju, a
/// neuspjeh ima razlog.
class StandingOrderExecutionResponse {
  const StandingOrderExecutionResponse({
    required this.id,
    required this.scheduledFor,
    required this.attemptNumber,
    required this.status,
    required this.failureReason,
    required this.transactionId,
    required this.createdAt,
  });

  factory StandingOrderExecutionResponse.fromJson(Map<String, dynamic> json) => StandingOrderExecutionResponse(
    id: json['id'] as int,
    scheduledFor: DateTime.parse(json['scheduledFor'] as String).toUtc(),
    attemptNumber: json['attemptNumber'] as int,
    status: StandingOrderExecutionStatus.fromApi(json['status'] as String),
    failureReason: json['failureReason'] as String?,
    transactionId: json['transactionId'] as int?,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
  );

  final int id;
  final DateTime scheduledFor;
  final int attemptNumber;
  final StandingOrderExecutionStatus status;
  final String? failureReason;

  /// Transakcija uspješnog pokušaja. Ne prikazuje se, nego vodi na detalje transakcije.
  final int? transactionId;

  /// Kad je pokušaj stvarno izvršen.
  final DateTime createdAt;

  bool get succeeded => status == StandingOrderExecutionStatus.succeeded;
}
