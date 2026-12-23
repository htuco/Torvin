import 'reference_kind.dart';

/// Zapis bilo kojeg šifarnika. Polje koje šifarnik nema je `null`.
class ReferenceItem {
  const ReferenceItem({required this.id, required this.name, this.code, this.description, this.symbol});

  factory ReferenceItem.fromJson(Map<String, dynamic> json) => ReferenceItem(
    id: json['id'] as int,
    name: json['name'] as String,
    code: json['code'] as String?,
    description: json['description'] as String?,
    symbol: json['symbol'] as String?,
  );

  final int id;
  final String name;
  final String? code;
  final String? description;
  final String? symbol;

  /// Kako se zapis zove u porukama: valuta po kodu ("CHF"), ostali po nazivu.
  String titleIn(ReferenceKind kind) => kind == ReferenceKind.currencies ? code! : name;
}

/// Vrijednosti iz forme, prije nego što zapis dobije ID.
typedef ReferenceDraft = ({String code, String name, String description, String symbol});
