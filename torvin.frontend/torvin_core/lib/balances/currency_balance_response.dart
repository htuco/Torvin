/// Zbir balansa svih kartica jednog korisnika u jednoj valuti (`CurrencyBalanceResponse` na backendu). Zbir računa
/// server. Koriste ga Početna na mobilnoj i detalj korisnika na desktopu.
class CurrencyBalanceResponse {
  const CurrencyBalanceResponse({required this.currencyCode, required this.total});

  factory CurrencyBalanceResponse.fromJson(Map<String, dynamic> json) => CurrencyBalanceResponse(
        currencyCode: json['currencyCode'] as String,
        total: (json['total'] as num).toDouble(),
      );

  final String currencyCode;
  final double total;
}
