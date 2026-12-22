import 'package:torvin_core/torvin_core.dart';

/// Pregled izvještaja prije generisanja (`TransactionReportSummaryResponse` na backendu): broj, zbirovi po tipu i statusu
/// i ukupno po valuti (kursa nema).
class TransactionReportSummaryResponse {
  const TransactionReportSummaryResponse({
    required this.count,
    required this.maxRows,
    required this.groups,
    required this.totals,
  });

  factory TransactionReportSummaryResponse.fromJson(Map<String, dynamic> json) => TransactionReportSummaryResponse(
    count: json['count'] as int,
    maxRows: json['maxRows'] as int,
    groups: [
      for (final item in json['groups'] as List) TransactionReportGroupResponse.fromJson(item as Map<String, dynamic>),
    ],
    totals: [for (final item in json['totals'] as List) CurrencyBalanceResponse.fromJson(item as Map<String, dynamic>)],
  );

  final int count;

  /// Najviše redova koje server stavlja u jedan PDF.
  final int maxRows;
  final List<TransactionReportGroupResponse> groups;
  final List<CurrencyBalanceResponse> totals;

  /// Zbir po valutama ("96.412,70 BAM · 80,00 EUR").
  String get totalLabel =>
      [for (final total in totals) MoneyFormatter.format(total.total, currency: total.currencyCode)].join(' · ');
}

/// Zbir jedne kombinacije tipa, statusa i valute.
class TransactionReportGroupResponse {
  const TransactionReportGroupResponse({
    required this.transactionTypeName,
    required this.transactionStatusName,
    required this.currencyCode,
    required this.count,
    required this.amount,
  });

  factory TransactionReportGroupResponse.fromJson(Map<String, dynamic> json) => TransactionReportGroupResponse(
    transactionTypeName: json['transactionTypeName'] as String,
    transactionStatusName: json['transactionStatusName'] as String,
    currencyCode: json['currencyCode'] as String,
    count: json['count'] as int,
    amount: (json['amount'] as num).toDouble(),
  );

  final String transactionTypeName;
  final String transactionStatusName;
  final String currencyCode;
  final int count;
  final double amount;
}
