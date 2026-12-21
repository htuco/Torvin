import 'package:torvin_core/torvin_core.dart';

import '../../budget/data/budget_response.dart';
import '../../savings/data/savings_goal_response.dart';

/// Zbir balansa svih mojih kartica u jednoj valuti (`CurrencyBalanceResponse` na backendu). Zbir računa server.
class CurrencyBalanceResponse {
  const CurrencyBalanceResponse({required this.currencyCode, required this.total});

  factory CurrencyBalanceResponse.fromJson(Map<String, dynamic> json) => CurrencyBalanceResponse(
        currencyCode: json['currencyCode'] as String,
        total: (json['total'] as num).toDouble(),
      );

  final String currencyCode;
  final double total;
}

/// Početna jednim pozivom (`DashboardResponse` na backendu). Prvi balans je u valuti podrazumijevane kartice, a
/// kartice su otvorene, s podrazumijevanom prvom. `topSavingsGoal` je aktivan cilj najbliži iznosu, za karticu
/// "Štednja" (1b), a `null` kad aktivnog cilja nema. `monthBudget` je zbir budžeta tekućeg mjeseca u valuti prvog
/// balansa, za karticu "Budžet", a `null` kad u toj valuti budžeta nema.
class DashboardResponse {
  const DashboardResponse({
    required this.balances,
    required this.cards,
    required this.recentTransactions,
    required this.topSavingsGoal,
    required this.monthBudget,
  });

  factory DashboardResponse.fromJson(Map<String, dynamic> json) => DashboardResponse(
        balances: [
          for (final item in json['balances'] as List) CurrencyBalanceResponse.fromJson(item as Map<String, dynamic>),
        ],
        cards: [for (final item in json['cards'] as List) CardResponse.fromJson(item as Map<String, dynamic>)],
        recentTransactions: [
          for (final item in json['recentTransactions'] as List)
            TransactionResponse.fromJson(item as Map<String, dynamic>),
        ],
        topSavingsGoal: json['topSavingsGoal'] == null
            ? null
            : SavingsGoalResponse.fromJson(json['topSavingsGoal'] as Map<String, dynamic>),
        monthBudget: json['monthBudget'] == null
            ? null
            : DashboardBudgetResponse.fromJson(json['monthBudget'] as Map<String, dynamic>),
      );

  final List<CurrencyBalanceResponse> balances;
  final List<CardResponse> cards;
  final List<TransactionResponse> recentTransactions;
  final SavingsGoalResponse? topSavingsGoal;
  final DashboardBudgetResponse? monthBudget;

  /// Korisnik bez ijedne kartice, ni zatvorene ni prijavljene (svaka kartica daje red balansa).
  bool get isNewUser => balances.isEmpty;
}
