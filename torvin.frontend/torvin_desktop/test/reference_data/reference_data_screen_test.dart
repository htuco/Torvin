import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/shared/data_table_card.dart';

import '../support/fake_api.dart';

const _chf = {'id': 4, 'code': 'CHF', 'name': 'Švicarski franak', 'symbol': 'Fr'};
const _food = {'id': 1, 'name': 'Hrana', 'description': 'Namirnice'};
const _type = {'id': 1, 'name': 'Standardna', 'description': null};

FakeApi _api([Map<String, http.Response Function(http.Request)> routes = const {}]) => FakeApi({
  'GET /card-types': (_) => page([_type]),
  'GET /card-statuses': (_) => page([
    {'id': 1, 'code': 'Active', 'name': 'Aktivna', 'description': 'Kartica u upotrebi'},
  ]),
  'GET /currencies': (_) => page([_chf]),
  'GET /transaction-types': (_) => page([
    {'id': 1, 'code': 'Transfer', 'name': 'Transfer'},
  ]),
  'GET /transaction-statuses': (_) => page([
    {'id': 1, 'code': 'Completed', 'name': 'Završena'},
  ]),
  'GET /transaction-categories': (_) => page([_food]),
  ...routes,
});

Future<void> _open(WidgetTester tester, FakeApi api, {String? tab, Size size = const Size(1280, 800)}) async {
  await pumpAdminAt(tester, api, '/reference-data', session: adminSession(), size: size);
  if (tab != null) {
    await _tap(tester, find.text(tab));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// Polje u dijalogu po labeli ("Opis" ima i "(opciono)").
Finder _field(String label) => find.descendant(
  of: find.ancestor(
    of: find.textContaining(RegExp('^$label( \\(opciono\\))?\$'), findRichText: true),
    matching: find.byType(TorvinTextField),
  ),
  matching: find.byType(TextField),
);

Finder _confirm(String label) => find.widgetWithText(FilledButton, label);

Map<String, dynamic> _body(http.Request request) => jsonDecode(request.body) as Map<String, dynamic>;

void main() {
  testWidgets('svaki tab čita svoju rutu, najnovije prvo, i ima svoje kolone', (tester) async {
    final api = _api();
    await _open(tester, api);

    const tabs = {
      'Tipovi kartica': ('/card-types', ['Naziv', 'Opis', 'Akcije']),
      'Statusi kartica': ('/card-statuses', ['Naziv', 'Kod', 'Opis', 'Akcije']),
      'Valute': ('/currencies', ['Naziv', 'Kod', 'Simbol', 'Akcije']),
      'Tipovi transakcija': ('/transaction-types', ['Naziv', 'Kod', 'Akcije']),
      'Statusi transakcija': ('/transaction-statuses', ['Naziv', 'Kod', 'Akcije']),
      'Kategorije': ('/transaction-categories', ['Naziv', 'Opis', 'Akcije']),
      'Uloge': ('/roles', ['Naziv', 'Opis', 'Akcije']),
    };
    for (final MapEntry(key: tab, value: (path, columns)) in tabs.entries) {
      await _tap(tester, find.text(tab));

      expect(api.sent('GET', path).last.url.queryParameters, {'page': '1', 'pageSize': '10', 'newestFirst': 'true'});
      final table = tester.widget<DataTableCard<Object?>>(find.byWidgetPredicate((widget) => widget is DataTableCard));
      expect([for (final column in table.columns) column.label], columns, reason: tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('sistemska uloga se ne mijenja ni ne briše, a dodana može oboje', (tester) async {
    final api = _api({
      'GET /roles': (_) => page([
        {'id': 4, 'name': 'Revizor'},
        {'id': 1, 'name': 'Admin'},
      ]),
    });
    await _open(tester, api, tab: 'Uloge');

    expect(find.text(AppRoles.description(AppRoles.admin)!), findsOneWidget);
    expect(find.byTooltip('Uredi'), findsOneWidget);
    expect(find.byTooltip('Obriši'), findsOneWidget);
    expect(find.byTooltip('Sistemska uloga se ne može mijenjati.'), findsOneWidget);
    expect(find.byTooltip('Sistemski zapis se ne može obrisati.'), findsOneWidget);

    await _tap(tester, find.text('Dodaj ulogu'));
    expect(_field('Opis'), findsNothing);
  });

  testWidgets('promjena taba briše pretragu, i onu koja još čeka', (tester) async {
    final api = _api();
    await _open(tester, api);
    await _search(tester, 'Stan');
    expect(api.sent('GET', '/card-types').last.url.queryParameters['fts'], 'Stan');

    await tester.enterText(find.byType(TextField), 'Standard');
    await _tap(tester, find.text('Valute'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(api.sent('GET', '/currencies').single.url.queryParameters, isNot(contains('fts')));
    expect(find.text('Standard'), findsNothing);
  });

  testWidgets('dodavanje provjerava polja, očisti pretragu i vrati prvu stranicu', (tester) async {
    final api = _api({
      'GET /currencies': (request) =>
          page([_chf], totalCount: 23, page: int.parse(request.url.queryParameters['page']!)),
      'POST /currencies': (_) => json(201, _chf),
    });
    await _open(tester, api, tab: 'Valute');
    await _search(tester, 'fra');
    await _tap(tester, find.text('2'));
    await _tap(tester, find.text('Dodaj valutu'));

    await _tap(tester, _confirm('Dodaj'));
    expect(find.text('Kod valute je obavezan.'), findsOneWidget);
    expect(find.text('Naziv je obavezan.'), findsOneWidget);
    expect(find.text('Simbol je obavezan.'), findsOneWidget);

    await tester.enterText(_field('Kod'), 'chf');
    await tester.enterText(_field('Naziv'), ' Švicarski franak ');
    await tester.enterText(_field('Simbol'), 'Fr');
    await _tap(tester, _confirm('Dodaj'));
    expect(find.text(Validators.currencyCodeMessage), findsOneWidget);
    expect(api.sent('POST', '/currencies'), isEmpty);

    await tester.enterText(_field('Kod'), 'CHF');
    await _tap(tester, _confirm('Dodaj'));

    expect(_body(api.sent('POST', '/currencies').single), {'code': 'CHF', 'name': 'Švicarski franak', 'symbol': 'Fr'});
    expect(find.text('Valuta CHF je dodana.'), findsOneWidget);
    expect(api.sent('GET', '/currencies').last.url.queryParameters, {
      'page': '1',
      'pageSize': '10',
      'newestFirst': 'true',
    });
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });

  testWidgets('X s unesenim podacima pita i ne šalje ništa', (tester) async {
    final api = _api();
    await _open(tester, api, tab: 'Valute');
    await _tap(tester, find.text('Dodaj valutu'));
    await tester.enterText(_field('Kod'), 'CHF');
    await tester.pump();
    await _tap(tester, find.byTooltip('Zatvori'));
    expect(find.text('Odbaciti izmjene?'), findsOneWidget);
    await _tap(tester, find.text('Odbaci'));
    expect(find.byType(TorvinDialog), findsNothing);
    expect(api.sent('POST', '/currencies'), isEmpty);
  });

  testWidgets('zauzet kod ostaje u dijalogu s porukom servera', (tester) async {
    final api = _api({
      'POST /transaction-types': (_) => json(400, {'message': 'Tip transakcije s kodom Transfer već postoji.'}),
    });
    await _open(tester, api, tab: 'Tipovi transakcija');
    await _tap(tester, find.text('Dodaj tip transakcije'));
    await tester.enterText(_field('Kod'), 'Transfer');
    await tester.enterText(_field('Naziv'), 'Transfer');
    await _tap(tester, _confirm('Dodaj'));

    expect(find.textContaining('Tip transakcije s kodom Transfer već postoji.', findRichText: true), findsOneWidget);
    expect(_confirm('Pokušaj ponovo'), findsOneWidget);
  });

  testWidgets('pri izmjeni je kod zaključan, a ostala polja ostaju u zahtjevu', (tester) async {
    final api = _api({'PUT /currencies/4': (_) => json(200, _chf)});
    await _open(tester, api, tab: 'Valute');
    await _tap(tester, find.byTooltip('Uredi'));

    expect(tester.widget<TextField>(_field('Kod')).enabled, isFalse);
    expect(find.text('Kod je stalan i ne mijenja se.'), findsOneWidget);
    await tester.enterText(_field('Naziv'), 'Franak');
    await _tap(tester, _confirm('Sačuvaj'));

    expect(_body(api.sent('PUT', '/currencies/4').single), {'name': 'Franak', 'symbol': 'Fr'});
    expect(find.text('Izmjene su sačuvane: CHF.'), findsOneWidget);
  });

  testWidgets('izmjena naziva čuva opis, a obrisan opis se šalje kao null', (tester) async {
    final api = _api({'PUT /transaction-categories/1': (_) => json(200, _food)});
    await _open(tester, api, tab: 'Kategorije');

    await _tap(tester, find.byTooltip('Uredi'));
    await tester.enterText(_field('Naziv'), 'Hrana i piće');
    await _tap(tester, _confirm('Sačuvaj'));
    await _tap(tester, find.byTooltip('Uredi'));
    await tester.enterText(_field('Opis'), '  ');
    await _tap(tester, _confirm('Sačuvaj'));

    expect(
      [for (final request in api.sent('PUT', '/transaction-categories/1')) _body(request)],
      [
        {'name': 'Hrana i piće', 'description': 'Namirnice'},
        {'name': 'Hrana', 'description': null},
      ],
    );
  });

  testWidgets('zapis u upotrebi se ne briše, a razlog servera stoji u dijalogu', (tester) async {
    const reason = 'Valuta CHF se koristi i ne može se obrisati (kartice: 3).';
    final api = _api({
      'DELETE /currencies/4': (_) => json(400, {'message': reason}),
    });
    await _open(tester, api, tab: 'Valute');
    await _tap(tester, find.byTooltip('Obriši'));
    expect(find.text('Obrisati valutu CHF?'), findsOneWidget);

    await _tap(tester, _confirm('Obriši'));
    expect(find.textContaining(reason, findRichText: true), findsOneWidget);

    await _tap(tester, find.byTooltip('Zatvori'));
    expect(api.sent('GET', '/currencies'), hasLength(2)); // lista se ponovo učita
    expect(find.text('CHF'), findsOneWidget);
  });

  testWidgets('sistemski zapis se ne može obrisati, a zapis s novim kodom može', (tester) async {
    final api = _api({
      'GET /card-statuses': (_) => page([
        {'id': 8, 'code': 'Suspended', 'name': 'Suspendovana', 'description': null},
        {'id': 1, 'code': 'Active', 'name': 'Aktivna', 'description': null},
      ]),
    });
    await _open(tester, api, tab: 'Statusi kartica');

    final buttons = tester.widgetList<IconButton>(find.widgetWithIcon(IconButton, LucideIcons.trash2)).toList();
    expect((buttons[0].onPressed == null, buttons[0].tooltip), (false, 'Obriši'));
    expect((buttons[1].onPressed == null, buttons[1].tooltip), (true, 'Sistemski zapis se ne može obrisati.'));
  });

  testWidgets('razmak na kraju ne računa se u dužinu', (tester) async {
    final api = _api({'POST /card-types': (_) => json(201, _type)});
    await _open(tester, api);
    await _tap(tester, find.text('Dodaj tip kartice'));

    await tester.enterText(_field('Naziv'), '${'a' * 51} ');
    await _tap(tester, _confirm('Dodaj'));
    expect(find.text('Naziv može imati najviše 50 znakova.'), findsOneWidget);

    await tester.enterText(_field('Naziv'), '${'a' * 50} ');
    await _tap(tester, _confirm('Dodaj'));
    expect(_body(api.sent('POST', '/card-types').single), {'name': 'a' * 50, 'description': null});
  });

  testWidgets('na užem prozoru se tabovi skrolaju bez overflowa', (tester) async {
    await _open(tester, _api(), size: const Size(1000, 720));
    expect(tester.takeException(), isNull);
  });

  testWidgets('brisanje zadnjeg reda stranice vraća na prethodnu', (tester) async {
    var deleted = false;
    final api = _api({
      'GET /transaction-categories': (request) {
        final number = int.parse(request.url.queryParameters['page']!);
        return page([if (number == 1 || !deleted) _food], totalCount: deleted ? 10 : 11, page: number);
      },
      'DELETE /transaction-categories/1': (_) {
        deleted = true;
        return http.Response('', 204);
      },
    });
    await _open(tester, api, tab: 'Kategorije');
    await _tap(tester, find.text('2'));
    await _tap(tester, find.byTooltip('Obriši'));
    await _tap(tester, _confirm('Obriši'));

    expect(find.text('Kategorija Hrana je obrisana.'), findsOneWidget);
    expect(api.sent('GET', '/transaction-categories').last.url.queryParameters['page'], '1');
    expect(find.text('Prikazano 1–10 od 10'), findsOneWidget);
  });

  testWidgets('pretraga bez rezultata nudi uklanjanje, a prazan šifarnik dodavanje', (tester) async {
    final api = _api({'GET /card-types': (_) => page([])});
    await _open(tester, api);
    expect(find.text('Šifarnik je prazan'), findsOneWidget);
    expect(find.text('Dodaj tip kartice'), findsNWidgets(2)); // zaglavlje i prazno stanje

    await _search(tester, 'xyz');
    expect(find.text('Nema zapisa za ovu pretragu'), findsOneWidget);
    await _tap(tester, find.text('Ukloni filtere'));
    expect(find.text('Šifarnik je prazan'), findsOneWidget);
  });

  testWidgets('greška liste ima poruku servera i ponovni pokušaj', (tester) async {
    var fail = true;
    final api = _api({
      'GET /card-types': (_) => fail ? json(503, {'message': 'Servis nije dostupan.'}) : page([_type]),
    });
    await _open(tester, api);
    expect(find.text('Servis nije dostupan.'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Standardna'), findsOneWidget);
  });

  testWidgets('na 1280×720 i u tamnoj temi nema overflowa, ni s otvorenom formom', (tester) async {
    await _open(tester, _api(), tab: 'Statusi kartica', size: const Size(1280, 720));
    await _tap(tester, find.byType(ThemeModeButton));
    await _tap(tester, find.byTooltip('Uredi'));

    expect(tester.takeException(), isNull);
  });
}
