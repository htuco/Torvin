import 'dart:convert';

import 'package:torvin_core/torvin_core.dart';

/// Zapis audit traga (`AuditLogResponse` na backendu). Stare i nove vrijednosti su JSON samo s poljima koja je akcija
/// promijenila. Čitaju se polja koja ekrani prikazuju.
class AuditLogResponse {
  const AuditLogResponse({
    required this.id,
    required this.action,
    required this.entityType,
    required this.actorFirstName,
    required this.actorLastName,
    this.actorPhotoKey,
    required this.oldValues,
    required this.newValues,
    required this.description,
    required this.createdAt,
    this.isActorSystemAdmin = false,
  });

  factory AuditLogResponse.fromJson(Map<String, dynamic> json) => AuditLogResponse(
    id: json['id'] as int,
    action: json['action'] as String,
    entityType: json['entityType'] as String,
    actorFirstName: json['actorUserFirstName'] as String?,
    actorLastName: json['actorUserLastName'] as String?,
    actorPhotoKey: json['actorUserPhotoKey'] as String?,
    oldValues: _values(json['oldValues'] as String?),
    newValues: _values(json['newValues'] as String?),
    description: json['description'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    isActorSystemAdmin: json['actorUserRoleName'] == AppRoles.systemAdmin,
  );

  /// Označava odabran red. Ne prikazuje se.
  final int id;

  /// Kod akcije i vrsta zapisa; nazive daje `AuditLabels`.
  final String action;
  final String entityType;
  final String? actorFirstName;
  final String? actorLastName;
  final String? actorPhotoKey;
  final Map<String, dynamic> oldValues;
  final Map<String, dynamic> newValues;
  final String? description;
  final DateTime createdAt;
  final bool isActorSystemAdmin;

  /// Zapis bez korisnika je akcija sistema (npr. izvršenje trajnog naloga).
  bool get isSystem => actorFirstName == null;

  String get actor => isSystem ? 'Sistem' : '$actorFirstName $actorLastName';

  static Map<String, dynamic> _values(String? json) =>
      json == null ? const {} : jsonDecode(json) as Map<String, dynamic>;
}
