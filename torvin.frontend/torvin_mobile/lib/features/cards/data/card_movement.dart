import 'package:torvin_core/torvin_core.dart';

import '../../savings/data/savings_goal_response.dart';

/// Red historije kartice (`CardMovementResponse` na backendu): transakcija ili štednja.
sealed class CardMovement {
  const CardMovement();

  factory CardMovement.fromJson(Map<String, dynamic> json) => switch (json) {
    {'transaction': final Map<String, dynamic> transaction} => CardTransaction(TransactionResponse.fromJson(transaction)),
    {'savings': final Map<String, dynamic> savings} => CardSavings.fromJson(savings),
    _ => throw const FormatException('Red historije nema ni transakciju ni štednju.'),
  };
}

class CardTransaction extends CardMovement {
  const CardTransaction(this.transaction);

  final TransactionResponse transaction;
}

/// Uplata na cilj štednje s ove kartice ili povlačenje na nju.
class CardSavings extends CardMovement {
  const CardSavings({
    required this.savingsGoalId,
    required this.goalName,
    required this.type,
    required this.amount,
    required this.currencyCode,
    required this.createdAt,
  });

  factory CardSavings.fromJson(Map<String, dynamic> json) => CardSavings(
    savingsGoalId: json['savingsGoalId'] as int?,
    goalName: json['goalName'] as String,
    type: SavingsMovementType.fromApi(json['type'] as String),
    amount: (json['amount'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
  );

  /// `null` kad je cilj obrisan, pa nema šta da se otvori.
  final int? savingsGoalId;
  final String goalName;
  final SavingsMovementType type;
  final double amount;
  final String currencyCode;
  final DateTime createdAt;

  /// Iz pogleda kartice: uplata na cilj je odliv, povlačenje priliv.
  double get signedAmount => type == SavingsMovementType.deposit ? -amount : amount;
}
