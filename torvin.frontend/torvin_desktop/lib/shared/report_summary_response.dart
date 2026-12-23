import 'package:torvin_core/torvin_core.dart';

/// Pregled izvještaja prije generisanja (`TransactionReportSummaryResponse` i `CardReportSummaryResponse` na backendu):
/// broj stavki, zbirovi po grupama i ukupno po valuti (kursa nema).
class ReportSummaryResponse {
  const ReportSummaryResponse({required this.count, required this.maxRows, required this.groups, required this.totals});

  /// Transakcije: grupa je tip i status, a zbir iznos.
  factory ReportSummaryResponse.transactions(Map<String, dynamic> json) =>
      ReportSummaryResponse._fromJson(json, names: ('transactionTypeName', 'transactionStatusName'), amount: 'amount');

  /// Kartice: grupa je status i tip, a zbir balans.
  factory ReportSummaryResponse.cards(Map<String, dynamic> json) =>
      ReportSummaryResponse._fromJson(json, names: ('cardStatusName', 'cardTypeName'), amount: 'balance');

  factory ReportSummaryResponse._fromJson(
    Map<String, dynamic> json, {
    required (String, String) names,
    required String amount,
  }) => ReportSummaryResponse(
    count: json['count'] as int,
    maxRows: json['maxRows'] as int,
    groups: [
      for (final group in (json['groups'] as List).cast<Map<String, dynamic>>())
        (
          label: '${group[names.$1]} · ${group[names.$2]}',
          count: group['count'] as int,
          amount: (group[amount] as num).toDouble(),
          currencyCode: group['currencyCode'] as String,
        ),
    ],
    totals: [for (final item in json['totals'] as List) CurrencyBalanceResponse.fromJson(item as Map<String, dynamic>)],
  );

  final int count;

  /// Najviše redova koje server stavlja u jedan PDF.
  final int maxRows;
  final List<ReportGroup> groups;
  final List<CurrencyBalanceResponse> totals;

  /// Zbir po valutama ("96.412,70 BAM · 80,00 EUR").
  String get totalLabel =>
      [for (final total in totals) MoneyFormatter.format(total.total, currency: total.currencyCode)].join(' · ');

  /// Zašto se PDF ne može napraviti, ili `null` kad može. `empty` je poruka kad nema nijedne stavke.
  String? unavailableReason({required String empty}) {
    if (count == 0) {
      return empty;
    }
    return count > maxRows
        ? 'Izvještaj ima ${CountFormatter.format(count)} stavki, a najviše je '
              '${CountFormatter.format(maxRows)}. Suzite filtere.'
        : null;
  }
}

/// Zbir jedne grupe u jednoj valuti.
typedef ReportGroup = ({String label, int count, double amount, String currencyCode});
