import 'package:torvin_core/torvin_core.dart';

import '../../anomalies/data/anomaly_response.dart';
import 'audit_log_response.dart';

/// Jedna promijenjena vrijednost iz audit zapisa, spremna za prikaz.
typedef AuditChange = ({String field, String oldValue, String newValue});

/// Nazivi akcija, vrsta zapisa i polja audit traga. Server šalje kodove (`AuditActions`) i JSON vrijednosti.
abstract final class AuditLabels {
  static const String none = '—';

  static const Map<String, String> actions = {
    'CardCreated': 'Kartica dodana',
    'MoneyRequestCreated': 'Zahtjev poslan',
    'StandingOrderCreated': 'Nalog zakazan',
    'SavingsGoalCreated': 'Cilj štednje dodan',
    'CardBlocked': 'Kartica blokirana',
    'CardStatusChanged': 'Status kartice',
    'TransactionCompleted': 'Transakcija izvršena',
    'CardTopUp': 'Dopuna kartice',
    'MoneyRequestStatusChanged': 'Status zahtjeva',
    'ReversalRequested': 'Poništenje zatraženo',
    'ReversalCancelled': 'Poništenje otkazano',
    'ReversalApproved': 'Poništenje odobreno',
    'ReversalRejected': 'Poništenje odbijeno',
    'StandingOrderStatusChanged': 'Status naloga',
    'StandingOrderUpdated': 'Nalog izmijenjen',
    'CardDefaultChanged': 'Primarna kartica',
    'SavingsDeposit': 'Uplata na štednju',
    'SavingsWithdrawal': 'Povlačenje štednje',
    // Isti kod za korisnika i za administratora
    'UserDeactivated': 'Račun blokiran',
    'UserActivated': 'Račun aktiviran',
    'UserRegistered': 'Račun registrovan',
    'ProfileUpdated': 'Profil izmijenjen',
    'PasswordChanged': 'Lozinka promijenjena',
    'PasswordReset': 'Lozinka resetovana',
    'AdministratorCreated': 'Administrator dodan',
    'AdministratorPasswordReset': 'Nova lozinka admina',
    'AnomalyReviewed': 'Anomalija pregledana',
    'NewsCreated': 'Obavijest dodana',
    'NewsUpdated': 'Obavijest izmijenjena',
    'NewsDeleted': 'Obavijest obrisana',
    'ReferenceCreated': 'Šifarnik: dodavanje',
    'ReferenceUpdated': 'Šifarnik: izmjena',
    'ReferenceDeleted': 'Šifarnik: brisanje',
  };

  static const String card = 'Card';

  static const Map<String, String> entityTypes = {
    card: 'Kartica',
    'User': 'Korisnik',
    'Transaction': 'Transakcija',
    'MoneyRequest': 'Zahtjev za novac',
    'ReversalRequest': 'Poništenje',
    'StandingOrder': 'Trajni nalog',
    'SavingsGoal': 'Cilj štednje',
    'TransactionAnomaly': 'Anomalija',
    'News': 'Obavijest',
    'Role': 'Uloga',
    'CardType': 'Tip kartice',
    'CardStatus': 'Status kartice',
    'Currency': 'Valuta',
    'TransactionType': 'Tip transakcije',
    'TransactionStatus': 'Status transakcije',
    'TransactionCategory': 'Kategorija',
  };

  static const Map<String, String> _fields = {
    'Status': 'Status',
    'IsActive': 'Status računa',
    'FirstName': 'Ime',
    'LastName': 'Prezime',
    'PhoneNumber': 'Telefon',
    'Title': 'Naslov',
    'PublishedAt': 'Objava',
    'Code': 'Kod',
    'Name': 'Naziv',
    'Symbol': 'Simbol',
    'Description': 'Opis',
    'Username': 'Korisničko ime',
    'Email': 'E-mail',
    'Role': 'Uloga',
    'FromCardBalance': 'Balans pošiljaoca',
    'ToCardBalance': 'Balans primaoca',
    'CardBalance': 'Balans kartice',
    'SavingsAmount': 'Ušteđeno',
    'Amount': 'Iznos',
    'TargetAmount': 'Ciljni iznos',
    'Frequency': 'Učestalost',
    'StartDate': 'Početak',
    'EndDate': 'Kraj',
    'Note': 'Napomena',
    'RejectionReason': 'Razlog odbijanja',
    'CancellationReason': 'Razlog otkazivanja',
    'DecisionReason': 'Obrazloženje',
    'ReviewOutcome': 'Ishod pregleda',
    'ReviewNote': 'Napomena',
  };

  /// Kod koji ova verzija ne poznaje prikaže se kakav jeste, da zapis ne nestane iz traga.
  static String action(String code) => actions[code] ?? code;

  static String entityType(String code) => entityTypes[code] ?? code;

  /// Samo polja čija se vrijednost promijenila. ID se ne prikazuje, a promjena kartice naloga se samo navede.
  /// `cardStatuses` su nazivi statusa kartice iz šifarnika, po kodu.
  static List<AuditChange> changes(AuditLogResponse log, {Map<String, String> cardStatuses = const {}}) {
    final AuditLogResponse(:oldValues, :newValues, :entityType) = log;
    String text(String field, Object? value) => _text(entityType, field, value, cardStatuses);

    return [
      for (final field in {...oldValues.keys, ...newValues.keys})
        if (oldValues[field] != newValues[field])
          if (field == 'SourceCardId')
            (field: 'Kartica', oldValue: none, newValue: 'Promijenjena')
          else if (!field.endsWith('Id'))
            (
              field: _fields[field] ?? field,
              oldValue: text(field, oldValues[field]),
              newValue: text(field, newValues[field]),
            ),
    ];
  }

  static String _text(String entityType, String field, Object? value, Map<String, String> cardStatuses) {
    if (value == null) {
      return none;
    }
    return switch (field) {
          'Status' => _status(entityType, '$value', cardStatuses),
          'ReviewOutcome' => AnomalyOutcome.values.where((item) => item.apiName == value).firstOrNull?.label,
          'Role' => value == AppRoles.admin ? 'Administrator' : null,
          'IsActive' => value == true ? 'Aktivan' : 'Blokiran',
          'Frequency' => StandingOrderFrequency.values.where((item) => item.apiName == value).firstOrNull?.label,
          'PublishedAt' => switch (DateTime.tryParse('$value')) {
            final at? => DateFormatter.dateTimeComma(at),
            null => null,
          },
          'StartDate' || 'EndDate' => switch (DateTime.tryParse('$value')) {
            final date? => DateFormatter.date(date),
            null => null,
          },
          // Balans transakcije je u zapisu tekst ("1245.00"), a štednje broj. Valuta nije zapisana.
          'FromCardBalance' || 'ToCardBalance' || 'CardBalance' || 'SavingsAmount' || 'TargetAmount' || 'Amount' => switch (num.tryParse(
            '$value',
          )) {
            final amount? => MoneyFormatter.amountText(amount),
            null => null,
          },
          _ => null,
        } ??
        '$value';
  }

  static String? _status(String entityType, String code, Map<String, String> cardStatuses) => switch (entityType) {
    card => cardStatuses[code],
    'MoneyRequest' => MoneyRequestStatus.values.where((status) => status.apiName == code).firstOrNull?.label,
    'ReversalRequest' => ReversalRequestStatus.values.where((status) => status.apiName == code).firstOrNull?.label,
    'StandingOrder' => StandingOrderStatus.values.where((status) => status.apiName == code).firstOrNull?.label,
    _ => null,
  };
}
