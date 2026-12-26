import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/audit/data/audit_labels.dart';
import 'package:torvin_desktop/features/audit/data/audit_log_response.dart';

AuditLogResponse _log(String entityType, {String? oldValues, String? newValues, String? actor}) =>
    AuditLogResponse.fromJson({
      'id': 1,
      'action': 'StandingOrderUpdated',
      'entityType': entityType,
      'actorUserFirstName': actor,
      'actorUserLastName': actor == null ? null : 'Torvin',
      'oldValues': oldValues,
      'newValues': newValues,
      'description': null,
      'createdAt': '2026-05-04T10:00:00Z',
    });

void main() {
  test('izmjena naloga pokazuje samo promijenjena polja, bez ID-a kartice', () {
    final log = _log(
      'StandingOrder',
      oldValues: '{"SourceCardId":9,"Amount":300.0000,"Frequency":"Monthly","StartDate":"2026-01-05","EndDate":null,"Note":"Stan"}',
      newValues: '{"SourceCardId":12,"Amount":350.5000,"Frequency":"Weekly","StartDate":"2026-01-05","EndDate":"2026-12-31","Note":"Stan"}',
    );

    expect(AuditLabels.changes(log), [
      (field: 'Kartica', oldValue: '—', newValue: 'Promijenjena'),
      (field: 'Iznos', oldValue: '300,00', newValue: '350,50'),
      (field: 'Učestalost', oldValue: 'Mjesečno', newValue: 'Sedmično'),
      (field: 'Kraj', oldValue: '—', newValue: '31.12.2026'),
    ]);
  });

  test('šifarnik, obavijest i profil imaju nazive polja, a vrijeme objave je lokalno', () {
    expect(
      AuditLabels.changes(_log('Currency', newValues: '{"Code":"CHF","Name":"Franak","Symbol":"Fr"}')).map((c) => c.field),
      ['Kod', 'Naziv', 'Simbol'],
    );
    final news = AuditLabels.changes(
      _log(
        'News',
        oldValues: '{"Title":"Staro","PublishedAt":"2026-05-04T10:00:00Z"}',
        newValues: '{"Title":"Novo","PublishedAt":"2026-05-05T10:00:00Z"}',
      ),
    );
    expect(news.first, (field: 'Naslov', oldValue: 'Staro', newValue: 'Novo'));
    // Očekivano se računa istim formatom, jer CI ne radi u našoj vremenskoj zoni
    String local(int day) => DateFormatter.dateTimeComma(DateTime.utc(2026, 5, day, 10));
    expect(news.last, (field: 'Objava', oldValue: local(4), newValue: local(5)));
    expect(AuditLabels.entityType('News'), 'Obavijest');
  });

  test('zapis bez starih vrijednosti i bez aktera', () {
    final log = _log('ReversalRequest', newValues: '{"Status":"Pending"}');

    expect(log.actor, 'Sistem');
    expect(AuditLabels.changes(log), [(field: 'Status', oldValue: '—', newValue: 'Na čekanju')]);
  });

  test('status se čita po vrsti zapisa, a status kartice iz šifarnika', () {
    List<AuditChange> changes(String type, String code) =>
        AuditLabels.changes(_log(type, newValues: '{"Status":"$code"}'), cardStatuses: {'Blocked': 'Blokirana'});

    expect(changes('Card', 'Blocked').single.newValue, 'Blokirana');
    expect(changes('MoneyRequest', 'Paid').single.newValue, 'Plaćen');
    expect(changes('StandingOrder', 'Paused').single.newValue, 'Pauziran');
    expect(changes('ReversalRequest', 'Approved').single.newValue, 'Odobren');
  });

  test('balans zapisan kao tekst i kao broj ima isti oblik', () {
    final transaction = _log(
      'Transaction',
      oldValues: '{"FromCardBalance":"1245.00"}',
      newValues: '{"FromCardBalance":"1145.50"}',
    );
    final savings = _log('SavingsGoal', oldValues: '{"CardBalance":1245.0}', newValues: '{"CardBalance":1145.5}');

    expect(AuditLabels.changes(transaction).single, (
      field: 'Balans pošiljaoca',
      oldValue: '1.245,00',
      newValue: '1.145,50',
    ));
    expect(AuditLabels.changes(savings).single, (field: 'Balans kartice', oldValue: '1.245,00', newValue: '1.145,50'));
  });

  test('blokada korisnika, nepoznato polje i nepoznat kod ostaju čitljivi, a ID se preskače', () {
    final log = _log(
      'User',
      oldValues: '{"IsActive":true}',
      newValues: '{"IsActive":false,"City":"Mostar","RoleId":2}',
    );

    expect(AuditLabels.changes(log), [
      (field: 'Status računa', oldValue: 'Aktivan', newValue: 'Blokiran'),
      (field: 'City', oldValue: '—', newValue: 'Mostar'),
    ]);
    expect(AuditLabels.action('NewAction'), 'NewAction');
    expect(AuditLabels.changes(_log('Card', newValues: '{"Status":"Frozen"}')).single.newValue, 'Frozen');
  });
}
