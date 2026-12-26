import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';

/// Status korisnika, isto kao `UserStatus` na backendu. Izveden je iz blokade i potvrde emaila, a prelaze čuva
/// server (`UserStateMachine`): blokira se korisnik koji nije blokiran, a aktivira samo blokiran.
enum UserStatus {
  active('Active'),
  blocked('Blocked'),
  unverified('Unverified');

  const UserStatus(this.apiName);

  final String apiName;

  static UserStatus fromApi(String value) => values.firstWhere(
    (status) => status.apiName == value,
    orElse: () => throw FormatException('Nepoznat status korisnika: $value'),
  );

  String get label => switch (this) {
    UserStatus.active => 'Aktivan',
    UserStatus.blocked => 'Blokiran',
    UserStatus.unverified => 'Neverifikovan',
  };

  /// Stavka padajuće liste filtera, u množini kao u 2e ("Blokirani").
  String get filterLabel => switch (this) {
    UserStatus.active => 'Aktivni',
    UserStatus.blocked => 'Blokirani',
    UserStatus.unverified => 'Neverifikovani',
  };

  StatusTone get tone => switch (this) {
    UserStatus.active => StatusTone.success,
    UserStatus.blocked => StatusTone.error,
    UserStatus.unverified => StatusTone.warning,
  };
}

/// Red admin liste korisnika (`UserResponse` na backendu). ID se ne prikazuje, služi za detalj i akcije.
class UserResponse {
  const UserResponse({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phoneNumber,
    required this.status,
    required this.cardCount,
    required this.createdAt,
    required this.lastLoginAt,
    required this.photoUrl,
  });

  factory UserResponse.fromJson(Map<String, dynamic> json) => UserResponse(
    id: json['id'] as int,
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    email: json['email'] as String,
    phoneNumber: json['phoneNumber'] as String?,
    status: UserStatus.fromApi(json['status'] as String),
    cardCount: json['cardCount'] as int,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    photoUrl: json['photoUrl'] as String?,
    lastLoginAt: switch (json['lastLoginAt']) {
      final String value => DateTime.parse(value).toUtc(),
      _ => null,
    },
  );

  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String? phoneNumber;
  final UserStatus status;
  final int cardCount;
  final DateTime createdAt;

  /// Posljednja uspješna prijava; `null` kad se korisnik nikad nije prijavio.
  final DateTime? lastLoginAt;

  /// `null` kad korisnik nema profilnu sliku.
  final String? photoUrl;

  String get fullName => '$firstName $lastName';
}

/// Detalj korisnika za master-details (`UserDetailResponse` na backendu): profil, balans po valuti (kursa nema),
/// kartice i zadnje transakcije.
class UserDetailResponse {
  const UserDetailResponse({
    required this.user,
    required this.balances,
    required this.cards,
    required this.recentTransactions,
    this.isBlockedBySystemAdmin = false,
  });

  factory UserDetailResponse.fromJson(Map<String, dynamic> json) => UserDetailResponse(
    user: UserResponse.fromJson(json['user'] as Map<String, dynamic>),
    balances: [
      for (final item in json['balances'] as List) CurrencyBalanceResponse.fromJson(item as Map<String, dynamic>),
    ],
    cards: [for (final item in json['cards'] as List) CardResponse.fromJson(item as Map<String, dynamic>)],
    recentTransactions: [
      for (final item in json['recentTransactions'] as List)
        AdminTransactionResponse.fromJson(item as Map<String, dynamic>),
    ],
    isBlockedBySystemAdmin: json['isBlockedBySystemAdmin'] as bool? ?? false,
  );

  final UserResponse user;
  final List<CurrencyBalanceResponse> balances;
  final List<CardResponse> cards;
  final List<AdminTransactionResponse> recentTransactions;

  /// Korisnika je blokirao administrator sistema, pa ga običan administrator ne aktivira.
  final bool isBlockedBySystemAdmin;
}
