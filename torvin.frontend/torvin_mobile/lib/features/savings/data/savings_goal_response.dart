/// Cilj štednje (`SavingsGoalResponse` na backendu). Napredak računa server: procenat je zaokružen nadolje i najviše 100,
/// a `daysLeft` je negativan kad je rok prošao.
class SavingsGoalResponse {
  const SavingsGoalResponse({
    required this.id,
    required this.name,
    required this.targetAmount,
    required this.currentAmount,
    required this.remainingAmount,
    required this.percent,
    required this.currencyCode,
    required this.deadline,
    required this.daysLeft,
    required this.achievedAt,
  });

  factory SavingsGoalResponse.fromJson(Map<String, dynamic> json) => SavingsGoalResponse(
    id: json['id'] as int,
    name: json['name'] as String,
    targetAmount: (json['targetAmount'] as num).toDouble(),
    currentAmount: (json['currentAmount'] as num).toDouble(),
    remainingAmount: (json['remainingAmount'] as num).toDouble(),
    percent: json['percent'] as int,
    currencyCode: json['currencyCode'] as String,
    deadline: json['deadline'] == null ? null : DateTime.parse(json['deadline'] as String),
    daysLeft: json['daysLeft'] as int?,
    achievedAt: json['achievedAt'] == null ? null : DateTime.parse(json['achievedAt'] as String).toUtc(),
  );

  final int id;
  final String name;
  final double targetAmount;
  final double currentAmount;
  final double remainingAmount;
  final int percent;
  final String currencyCode;

  /// Kalendarski dan bez vremena.
  final DateTime? deadline;
  final int? daysLeft;

  /// Kad je cilj prvi put dostigao iznos.
  final DateTime? achievedAt;

  bool get isAchieved => achievedAt != null;
}

enum SavingsMovementType {
  deposit('Deposit'),
  withdrawal('Withdrawal');

  const SavingsMovementType(this.apiName);

  final String apiName;

  static SavingsMovementType fromApi(String value) => values.firstWhere(
    (type) => type.apiName == value,
    orElse: () => throw FormatException('Nepoznata vrsta kretanja štednje: $value'),
  );
}

/// Jedna uplata ili povlačenje (`SavingsMovementResponse` na backendu): kartica samo zadnjim ciframa i nazivom.
class SavingsMovementResponse {
  const SavingsMovementResponse({
    required this.type,
    required this.amount,
    required this.cardName,
    required this.cardLast4,
    required this.createdAt,
  });

  factory SavingsMovementResponse.fromJson(Map<String, dynamic> json) => SavingsMovementResponse(
    type: SavingsMovementType.fromApi(json['type'] as String),
    amount: (json['amount'] as num).toDouble(),
    cardName: json['cardName'] as String?,
    cardLast4: json['cardLast4'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
  );

  final SavingsMovementType type;
  final double amount;
  final String? cardName;
  final String cardLast4;
  final DateTime createdAt;

  bool get isDeposit => type == SavingsMovementType.deposit;

  /// "Glavna •••• 4821".
  String get cardLabel => [?cardName, '•••• $cardLast4'].join(' ');
}
