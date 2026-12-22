/// Tip kartice iz šifarnika ("Debitna", "Prepaid").
class CardTypeResponse {
  const CardTypeResponse({required this.id, required this.name});

  factory CardTypeResponse.fromJson(Map<String, dynamic> json) =>
      CardTypeResponse(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;
}

/// Status kartice iz šifarnika. Naziv mijenja admin, a logika se veže za `code`.
class CardStatusResponse {
  const CardStatusResponse({required this.id, required this.code, required this.name});

  factory CardStatusResponse.fromJson(Map<String, dynamic> json) =>
      CardStatusResponse(id: json['id'] as int, code: json['code'] as String, name: json['name'] as String);

  final int id;
  final String code;
  final String name;
}

/// Valuta iz šifarnika ("BAM", "Konvertibilna marka").
class CurrencyResponse {
  const CurrencyResponse({required this.id, required this.code, required this.name});

  factory CurrencyResponse.fromJson(Map<String, dynamic> json) =>
      CurrencyResponse(id: json['id'] as int, code: json['code'] as String, name: json['name'] as String);

  final int id;
  final String code;
  final String name;
}

/// Kategorija transakcije iz šifarnika ("Hrana", "Zabava"). Šifarnik uređuje admin.
class TransactionCategoryResponse {
  const TransactionCategoryResponse({required this.id, required this.name});

  factory TransactionCategoryResponse.fromJson(Map<String, dynamic> json) =>
      TransactionCategoryResponse(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;
}

/// Tip transakcije iz šifarnika ("Interni transfer", "Trajni nalog"), za filter admina.
class TransactionTypeResponse {
  const TransactionTypeResponse({required this.id, required this.name});

  factory TransactionTypeResponse.fromJson(Map<String, dynamic> json) =>
      TransactionTypeResponse(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;
}

/// Status transakcije iz šifarnika ("Izvršena", "Neuspjela"), za filter admina.
class TransactionStatusResponse {
  const TransactionStatusResponse({required this.id, required this.name});

  factory TransactionStatusResponse.fromJson(Map<String, dynamic> json) =>
      TransactionStatusResponse(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;
}
