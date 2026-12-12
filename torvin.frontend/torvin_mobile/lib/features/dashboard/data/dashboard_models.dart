import 'package:torvin_core/torvin_core.dart';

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
/// kartice su otvorene, s podrazumijevanom prvom.
class DashboardResponse {
  const DashboardResponse({required this.balances, required this.cards, required this.recentTransactions});

  factory DashboardResponse.fromJson(Map<String, dynamic> json) => DashboardResponse(
        balances: [
          for (final item in json['balances'] as List) CurrencyBalanceResponse.fromJson(item as Map<String, dynamic>),
        ],
        cards: [for (final item in json['cards'] as List) CardResponse.fromJson(item as Map<String, dynamic>)],
        recentTransactions: [
          for (final item in json['recentTransactions'] as List)
            TransactionResponse.fromJson(item as Map<String, dynamic>),
        ],
      );

  final List<CurrencyBalanceResponse> balances;
  final List<CardResponse> cards;
  final List<TransactionResponse> recentTransactions;

  /// Korisnik bez ijedne kartice, ni zatvorene ni prijavljene (svaka kartica daje red balansa).
  bool get isNewUser => balances.isEmpty;
}
