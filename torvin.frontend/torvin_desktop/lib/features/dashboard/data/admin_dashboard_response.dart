import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';

/// Period prometa i grafikona, isto kao `AdminDashboardRange` na backendu. Dani su lokalni (Europe/Sarajevo),
/// zaključno s danas.
enum AdminDashboardRange {
  today('Today', 'Danas', 'danas', 'jučer'),
  last7Days('Last7Days', '7 dana', 'posljednjih 7 dana', 'prethodnih 7 dana'),
  last30Days('Last30Days', '30 dana', 'posljednjih 30 dana', 'prethodnih 30 dana');

  const AdminDashboardRange(this.apiName, this.label, this.period, this.previousPeriod);

  final String apiName;

  /// Natpis na prekidaču perioda.
  final String label;

  /// Period u naslovu grafikona ("Volumen transakcija · posljednjih 30 dana").
  final String period;

  /// Period s kojim se poredi promet ("−3,1 % u odnosu na prethodnih 30 dana").
  final String previousPeriod;
}

/// Jedan lokalni dan grafikona: uspješan promet u osnovnoj valuti i broj takvih transakcija.
class AdminDailyVolumeResponse {
  const AdminDailyVolumeResponse({required this.date, required this.amount, required this.count});

  factory AdminDailyVolumeResponse.fromJson(Map<String, dynamic> json) => AdminDailyVolumeResponse(
    // Backend šalje samo datum (DateOnly): kalendarski dan bez zone, pa se ne pretvara u lokalno vrijeme
    date: DateTime.parse(json['date'] as String),
    amount: (json['amount'] as num).toDouble(),
    count: json['count'] as int,
  );

  final DateTime date;
  final double amount;
  final int count;
}

/// Admin dashboard jednim pozivom (`AdminDashboardResponse` na backendu). Promet i grafikon su u osnovnoj valuti
/// (`turnoverCurrencyCode`), a promet ostalih valuta je napomena. Uz brojke ide vrijednost prethodnog perioda, a
/// promjenu u procentima računa prikaz.
class AdminDashboardResponse {
  const AdminDashboardResponse({
    required this.userCount,
    required this.newUsersThisMonth,
    required this.activeCardCount,
    required this.blockedCardCount,
    required this.transactionsToday,
    required this.transactionsYesterday,
    required this.transactionCount,
    required this.firstTransactionAt,
    required this.turnoverCurrencyCode,
    required this.turnover,
    required this.previousTurnover,
    required this.otherCurrencyTurnover,
    required this.volume,
    required this.recentTransactions,
    required this.pendingReversalCount,
    required this.unverifiedUserCount,
    required this.reportedCardCount,
  });

  factory AdminDashboardResponse.fromJson(Map<String, dynamic> json) => AdminDashboardResponse(
    userCount: json['userCount'] as int,
    newUsersThisMonth: json['newUsersThisMonth'] as int,
    activeCardCount: json['activeCardCount'] as int,
    blockedCardCount: json['blockedCardCount'] as int,
    transactionsToday: json['transactionsToday'] as int,
    transactionsYesterday: json['transactionsYesterday'] as int,
    transactionCount: json['transactionCount'] as int,
    firstTransactionAt: switch (json['firstTransactionAt']) {
      final String value => DateTime.parse(value).toUtc(),
      _ => null,
    },
    turnoverCurrencyCode: json['turnoverCurrencyCode'] as String,
    turnover: (json['turnover'] as num).toDouble(),
    previousTurnover: (json['previousTurnover'] as num).toDouble(),
    otherCurrencyTurnover: [
      for (final item in json['otherCurrencyTurnover'] as List)
        CurrencyBalanceResponse.fromJson(item as Map<String, dynamic>),
    ],
    volume: [
      for (final item in json['volume'] as List) AdminDailyVolumeResponse.fromJson(item as Map<String, dynamic>),
    ],
    recentTransactions: [
      for (final item in json['recentTransactions'] as List)
        AdminTransactionResponse.fromJson(item as Map<String, dynamic>),
    ],
    pendingReversalCount: json['pendingReversalCount'] as int,
    unverifiedUserCount: json['unverifiedUserCount'] as int,
    reportedCardCount: json['reportedCardCount'] as int,
  );

  final int userCount;
  final int newUsersThisMonth;
  final int activeCardCount;
  final int blockedCardCount;
  final int transactionsToday;
  final int transactionsYesterday;
  final int transactionCount;

  /// Prva transakcija u sistemu; `null` dok prometa nema.
  final DateTime? firstTransactionAt;
  final String turnoverCurrencyCode;
  final double turnover;
  final double previousTurnover;
  final List<CurrencyBalanceResponse> otherCurrencyTurnover;
  final List<AdminDailyVolumeResponse> volume;
  final List<AdminTransactionResponse> recentTransactions;
  final int pendingReversalCount;
  final int unverifiedUserCount;
  final int reportedCardCount;
}
