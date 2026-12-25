/// Potrošnja u odnosu na limit, isto kao `BudgetState` na backendu: "blizu" je od 80 % do limita, "prekoračen" preko.
enum BudgetState {
  ok('Ok'),
  near('Near'),
  over('Over');

  const BudgetState(this.apiName);

  final String apiName;

  /// Postotak od kojeg je budžet "blizu limita", isto kao `BudgetMath.NearPercent` na serveru.
  static const int nearPercent = 80;

  /// Stanje zbira više budžeta, istim pravilom kojim server računa jedan budžet. Iznosi su u feninzima.
  static BudgetState of(int spent, int limit) =>
      spent > limit ? over : (spent * 100 >= limit * nearPercent ? near : ok);

  static BudgetState fromApi(String value) => values.firstWhere(
    (state) => state.apiName == value,
    orElse: () => throw FormatException('Nepoznato stanje budžeta: $value'),
  );
}

/// Mjesečni budžet jedne kategorije (`BudgetResponse` na backendu). Potrošnju, procenat (nadolje, može preći 100) i
/// stanje računa server.
class BudgetResponse {
  const BudgetResponse({
    required this.id,
    required this.categoryName,
    required this.currencyCode,
    required this.year,
    required this.month,
    required this.limitAmount,
    required this.spentAmount,
    required this.percent,
    required this.state,
  });

  factory BudgetResponse.fromJson(Map<String, dynamic> json) => BudgetResponse(
    id: json['id'] as int,
    categoryName: json['transactionCategoryName'] as String,
    currencyCode: json['currencyCode'] as String,
    year: json['year'] as int,
    month: json['month'] as int,
    limitAmount: (json['limitAmount'] as num).toDouble(),
    spentAmount: (json['spentAmount'] as num).toDouble(),
    percent: json['percent'] as int,
    state: BudgetState.fromApi(json['state'] as String),
  );

  final int id;
  final String categoryName;
  final String currencyCode;
  final int year;
  final int month;
  final double limitAmount;
  final double spentAmount;
  final int percent;
  final BudgetState state;
}

/// Zbir budžeta tekućeg mjeseca u valuti podrazumijevane kartice (`DashboardBudgetResponse`), za karticu "Budžet" na
/// Početnoj (1b). Stanje je iz zbira, istim pravilom kao za jedan budžet.
class DashboardBudgetResponse {
  const DashboardBudgetResponse({
    required this.currencyCode,
    required this.month,
    required this.spentAmount,
    required this.percent,
    required this.state,
  });

  factory DashboardBudgetResponse.fromJson(Map<String, dynamic> json) => DashboardBudgetResponse(
    currencyCode: json['currencyCode'] as String,
    month: json['month'] as int,
    spentAmount: (json['spentAmount'] as num).toDouble(),
    percent: json['percent'] as int,
    state: BudgetState.fromApi(json['state'] as String),
  );

  final String currencyCode;

  /// Mjesec 1–12 za naslov "Budžet · Maj".
  final int month;
  final double spentAmount;
  final int percent;
  final BudgetState state;
}
