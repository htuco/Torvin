import 'package:torvin_core/torvin_core.dart';

/// Šifarnik koji administrator uređuje. Tabela, forma i poruke čitaju samo ovaj opis, pa je novi šifarnik jedan red.
enum ReferenceKind {
  cardTypes(
    path: '/card-types',
    label: 'Tipovi kartica',
    singular: 'Tip kartice',
    accusative: 'tip kartice',
    nameExample: 'Poklon kartica',
    descriptionExample: 'Kartica za poklon, s jednom uplatom',
  ),
  cardStatuses(
    path: '/card-statuses',
    label: 'Statusi kartica',
    singular: 'Status kartice',
    accusative: 'status kartice',
    nameExample: 'Suspendovana',
    codeExample: 'Suspended',
    descriptionExample: 'Kartica ne radi dok traje provjera',
    systemCodes: {
      CardStatusCodes.pending,
      CardStatusCodes.active,
      CardStatusCodes.blocked,
      CardStatusCodes.lost,
      CardStatusCodes.stolen,
      CardStatusCodes.closed,
      CardStatusCodes.expired,
    },
  ),
  currencies(
    path: '/currencies',
    label: 'Valute',
    singular: 'Valuta',
    accusative: 'valutu',
    feminine: true,
    nameExample: 'Švicarski franak',
    codeExample: 'CHF',
    hasSymbol: true,
  ),
  transactionTypes(
    path: '/transaction-types',
    label: 'Tipovi transakcija',
    singular: 'Tip transakcije',
    accusative: 'tip transakcije',
    nameExample: 'Povrat novca',
    codeExample: 'Cashback',
    systemCodes: {
      TransactionTypeCodes.transfer,
      TransactionTypeCodes.correction,
      TransactionTypeCodes.standingOrder,
      TransactionTypeCodes.moneyRequest,
      TransactionTypeCodes.ownCardTransfer,
      TransactionTypeCodes.topUp,
    },
  ),
  transactionStatuses(
    path: '/transaction-statuses',
    label: 'Statusi transakcija',
    singular: 'Status transakcije',
    accusative: 'status transakcije',
    nameExample: 'Zadržana',
    codeExample: 'OnHold',
    systemCodes: {TransactionStatusCodes.completed, TransactionStatusCodes.failed, TransactionStatusCodes.reversed},
  ),
  transactionCategories(
    path: '/transaction-categories',
    label: 'Kategorije',
    singular: 'Kategorija',
    accusative: 'kategoriju',
    feminine: true,
    nameExample: 'Putovanja',
    descriptionExample: 'Karte, hoteli i izleti',
  ),

  roles(
    path: '/roles',
    label: 'Uloge',
    singular: 'Uloga',
    accusative: 'ulogu',
    feminine: true,
    nameExample: 'Revizor',
    nameMaxLength: 20,
    // Uloga nema kod, pa se sistemska prepozna po nazivu
    systemCodes: {AppRoles.admin, AppRoles.user, AppRoles.systemAdmin},
  );

  const ReferenceKind({
    required this.path,
    required this.label,
    required this.singular,
    required this.accusative,
    required this.nameExample,
    this.feminine = false,
    this.codeExample,
    this.descriptionExample,
    this.systemCodes = const {},
    this.hasSymbol = false,
    this.nameMaxLength = 50,
  });

  final String path;

  /// Naziv taba.
  final String label;
  final String singular;
  final String accusative;

  /// Rod naziva, za "dodana" i "obrisana".
  final bool feminine;
  final String nameExample;

  /// `null` kad šifarnik nema kod.
  final String? codeExample;

  /// `null` kad šifarnik nema opis.
  final String? descriptionExample;

  /// Kodovi na koje se veže logika, isto kao `*Codes.All` na backendu. Server ih nikad ne briše.
  final Set<String> systemCodes;
  final bool hasSymbol;

  /// Granica iz requesta na backendu.
  final int nameMaxLength;

  bool get hasCode => codeExample != null;

  /// Uloge imaju opis iz aplikacije, a ne iz baze.
  bool get showsDescription => hasDescription || this == roles;

  bool isSystem({required String name, required String? code}) => systemCodes.contains(this == roles ? name : code);

  bool get hasDescription => descriptionExample != null;

  String get codeRequiredMessage => this == currencies ? 'Kod valute je obavezan.' : 'Kod je obavezan.';

  String get codeHelper => this == currencies
      ? 'Tri velika slova po ISO 4217. Poslije se ne mijenja.'
      : 'Od 2 do 30 slova bez razmaka. Poslije se ne mijenja.';

  String? Function(String?) get codeFormat =>
      this == currencies ? Validators.currencyCode : Validators.referenceCode(codeExample!);
}
