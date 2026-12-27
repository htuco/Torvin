import 'package:torvin_core/torvin_core.dart';

/// Red liste administratora (`AdministratorResponse` na backendu). ID se ne prikazuje, služi za akcije.
class AdministratorResponse {
  const AdministratorResponse({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.photoKey,
    required this.username,
    required this.email,
    required this.isActive,
    required this.isSystemAdmin,
    required this.mustChangePassword,
    required this.createdAt,
    required this.lastLoginAt,
  });

  factory AdministratorResponse.fromJson(Map<String, dynamic> json) => AdministratorResponse(
    id: json['id'] as int,
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    photoKey: json['photoKey'] as String?,
    username: json['username'] as String,
    email: json['email'] as String,
    isActive: json['isActive'] as bool,
    isSystemAdmin: json['isSystemAdmin'] as bool,
    mustChangePassword: json['mustChangePassword'] as bool,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    lastLoginAt: switch (json['lastLoginAt']) {
      final String value => DateTime.parse(value).toUtc(),
      _ => null,
    },
  );

  final int id;
  final String firstName;
  final String lastName;
  final String? photoKey;
  final String username;
  final String email;
  final bool isActive;
  final bool isSystemAdmin;

  /// Privremena lozinka još nije zamijenjena.
  final bool mustChangePassword;
  final DateTime createdAt;

  /// `null` kad se administrator nikad nije prijavio.
  final DateTime? lastLoginAt;

  String get fullName => '$firstName $lastName';

  ({String label, StatusTone tone}) get status => !isActive
      ? (label: 'Deaktiviran', tone: StatusTone.error)
      : mustChangePassword
      ? (label: 'Privremena lozinka', tone: StatusTone.warning)
      : (label: 'Aktivan', tone: StatusTone.success);
}

/// Odgovor na dodavanje i na novu lozinku. Lozinka se kasnije ne može pročitati ni sa servera.
class AdministratorPasswordResponse {
  const AdministratorPasswordResponse({required this.administrator, required this.temporaryPassword});

  factory AdministratorPasswordResponse.fromJson(Map<String, dynamic> json) => AdministratorPasswordResponse(
    administrator: AdministratorResponse.fromJson(json['administrator'] as Map<String, dynamic>),
    temporaryPassword: json['temporaryPassword'] as String,
  );

  final AdministratorResponse administrator;
  final String temporaryPassword;
}

/// Podaci novog administratora. Lozinku pravi server.
typedef AdministratorDraft = ({String firstName, String lastName, String username, String email});
