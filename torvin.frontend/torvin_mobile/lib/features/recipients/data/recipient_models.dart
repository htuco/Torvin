import 'package:torvin_core/torvin_core.dart';

/// Korisnik iz pretrage primalaca (`RecipientResponse` na backendu). Email se ne vraća.
class RecipientResponse {
  const RecipientResponse({
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.username,
    this.photoKey,
  });

  factory RecipientResponse.fromJson(Map<String, dynamic> json) => RecipientResponse(
        userId: json['userId'] as int,
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        username: json['username'] as String,
        photoKey: json['photoKey'] as String?,
      );

  final int userId;
  final String firstName;
  final String lastName;
  final String username;

  /// Ključ slike, `null` kad korisnik nema sliku.
  final String? photoKey;
}

/// Sačuvan primalac prijavljenog korisnika (`FavoriteRecipientResponse` na backendu).
class FavoriteRecipientResponse {
  const FavoriteRecipientResponse({
    required this.id,
    required this.recipientUserId,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.nickname,
    this.photoKey,
  });

  factory FavoriteRecipientResponse.fromJson(Map<String, dynamic> json) => FavoriteRecipientResponse(
        id: json['id'] as int,
        recipientUserId: json['recipientUserId'] as int,
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        username: json['username'] as String,
        nickname: json['nickname'] as String?,
        photoKey: json['photoKey'] as String?,
      );

  final int id;
  final int recipientUserId;
  final String firstName;
  final String lastName;
  final String username;
  final String? nickname;

  /// Ključ slike, `null` kad primalac nema sliku.
  final String? photoKey;

  String get fullName => '$firstName $lastName';

  /// Nadimak kad postoji, inače ime i prezime.
  String get displayName => nickname ?? fullName;

  /// Ime ispod avatara u redu omiljenih (1k): nadimak, a bez njega ime i početno slovo prezimena ("Marko P.").
  String get shortName => nickname ?? (lastName.isEmpty ? firstName : '$firstName ${lastName[0]}.');
}

/// Primalac iz skeniranog QR koda (`ReceiveCodeRecipientResponse` na backendu). Kartica je samo maskirana.
class ReceiveCodeRecipientResponse {
  const ReceiveCodeRecipientResponse({
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.network,
    required this.last4Digits,
    required this.currencyCode,
    required this.amount,
    this.photoKey,
  });

  factory ReceiveCodeRecipientResponse.fromJson(Map<String, dynamic> json) => ReceiveCodeRecipientResponse(
        userId: json['userId'] as int,
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        username: json['username'] as String,
        network: CardNetwork.fromApi(json['network'] as String),
        last4Digits: json['last4Digits'] as String,
        currencyCode: json['currencyCode'] as String,
        amount: (json['amount'] as num?)?.toDouble(),
        photoKey: json['photoKey'] as String?,
      );

  final int userId;
  final String firstName;
  final String lastName;
  final String username;
  final CardNetwork network;
  final String last4Digits;
  final String currencyCode;

  /// Iznos koji je primalac zadao u kodu, ako ga je zadao.
  final double? amount;
  final String? photoKey;
}

/// Izabran primalac u formi nove transakcije, bez obzira odakle je došao (pretraga, omiljeni ili QR). Novac ide po
/// `userId`, a server bira primaočevu karticu.
class Recipient {
  const Recipient({
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.username,
    this.nickname,
    this.photoKey,
    this.cardLabel,
    this.currencyCode,
  });

  factory Recipient.fromSearch(RecipientResponse recipient) => Recipient(
        userId: recipient.userId,
        firstName: recipient.firstName,
        lastName: recipient.lastName,
        username: recipient.username,
        photoKey: recipient.photoKey,
      );

  /// `nickname` je onaj koji trenutno važi, jer se na kontakt kartici mogao promijeniti prije slanja.
  factory Recipient.withNickname(FavoriteRecipientResponse favorite, String? nickname) => Recipient(
        userId: favorite.recipientUserId,
        firstName: favorite.firstName,
        lastName: favorite.lastName,
        username: favorite.username,
        nickname: nickname,
        photoKey: favorite.photoKey,
      );

  factory Recipient.fromFavorite(FavoriteRecipientResponse favorite) =>
      Recipient.withNickname(favorite, favorite.nickname);

  factory Recipient.fromCode(ReceiveCodeRecipientResponse code) => Recipient(
        userId: code.userId,
        firstName: code.firstName,
        lastName: code.lastName,
        username: code.username,
        photoKey: code.photoKey,
        // Naziv mreže je isti kao na kartici (Visa, Mastercard)
        cardLabel: '${code.network.apiName} ${CardResponse.mask(code.last4Digits)}',
        currencyCode: code.currencyCode,
      );

  final int userId;
  final String firstName;
  final String lastName;
  final String username;
  final String? nickname;

  final String? photoKey;

  /// Kartica iz QR koda ("Visa •••• 1234"). Iz pretrage i omiljenih se kartica ne zna.
  final String? cardLabel;

  /// Valuta kartice iz QR koda.
  final String? currencyCode;

  String get fullName => '$firstName $lastName';
}
