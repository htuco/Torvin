import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/shared/image_file.dart';
import 'package:torvin_desktop/features/news/presentation/time_field.dart';

import '../support/fake_api.dart';

/// Najmanji ispravan PNG (1×1).
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _FakePicker extends ImageFilePicker {
  _FakePicker(this.bytes, {this.name = 'slika.png'});

  final Uint8List bytes;
  final String name;

  @override
  Future<ImageFile?> pick() async => ImageFilePicker.read(bytes, name);
}

Map<String, dynamic> _news({bool published = true, String? publishedAt, String title = 'Planirano održavanje'}) => {
  'id': 3,
  'title': title,
  'content': 'Aplikacija neće biti dostupna.',
  'imageUrl': '/news/3/image?v=1',
  'publishedAt': publishedAt ?? (published ? '2026-05-04T10:00:00Z' : '2099-05-04T10:00:00Z'),
  'isPublished': published,
  'authorName': 'Admin Torvin',
};

FakeApi _api({bool published = true, Map<String, http.Response Function(http.Request)> routes = const {}}) => FakeApi({
  'GET /admin/news': (request) =>
      page([_news(published: published)], totalCount: 23, page: int.parse(request.url.queryParameters['page']!)),
  'GET /admin/news/3': (_) => json(200, _news(published: published)),
  'GET /news/3/image': (_) => http.Response.bytes(_png, 200),
  ...routes,
});

Future<void> _open(
  WidgetTester tester,
  FakeApi api, {
  ImageFilePicker? picker,
  Size size = const Size(1280, 800),
}) async {
  await pumpAdminAt(
    tester,
    api,
    '/news',
    session: adminSession(),
    size: size,
    overrides: [if (picker != null) imageFilePickerProvider.overrideWithValue(picker)],
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<Map<String, String>> _lists(FakeApi api) => [
  for (final request in api.sent('GET', '/admin/news'))
    if (request.url.queryParameters['pageSize'] == '10') request.url.queryParameters,
];

Finder _field(String label) =>
    find.descendant(of: find.widgetWithText(TorvinTextField, label), matching: find.byType(TextField));

Finder _confirm(String label) => find.widgetWithText(FilledButton, label);

String _body(http.Request request) => utf8.decode(request.bodyBytes, allowMalformed: true);

/// Vrijednost polja multipart forme: poslije zaglavlja dijela i praznog reda.
String? _part(http.Request request, String name) =>
    RegExp('name="$name"(?:\r\n[^\r\n]+)*\r\n\r\n([^\r]*)\r\n').firstMatch(_body(request))?.group(1);

Future<void> _fill(WidgetTester tester) async {
  await tester.enterText(_field('Naslov'), 'Novi termin');
  await tester.enterText(_field('Tekst'), 'Tekst obavijesti');
}

void main() {
  testWidgets('tabela ima sliku i status, a filteri idu na server i vraćaju prvu stranicu', (tester) async {
    final api = _api();
    await _open(tester, api);

    expect(find.text('23 ukupno'), findsOneWidget);
    expect(find.text('Planirano održavanje'), findsOneWidget);
    expect(find.text('Objavljena'), findsOneWidget);
    expect(api.sent('GET', '/news/3/image').single.headers['Authorization'], 'Bearer token-admin');

    await _tap(tester, find.text('2'));
    await _tap(tester, find.byType(DropdownButton<bool?>));
    await _tap(tester, find.text('Zakazane').last);
    await tester.enterText(find.byType(TextField), 'održ');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(_lists(api).last, {'page': '1', 'pageSize': '10', 'isPublished': 'false', 'fts': 'održ'});
  });

  testWidgets('X s unesenim podacima pita i ne šalje ništa', (tester) async {
    final api = _api();
    await _open(tester, api);
    await _tap(tester, find.text('Nova obavijest'));
    await _fill(tester);
    await tester.pump();
    await _tap(tester, find.byTooltip('Zatvori'));
    expect(find.text('Odbaciti izmjene?'), findsOneWidget);
    await _tap(tester, find.text('Odbaci'));
    expect(find.byType(TorvinDialog), findsNothing);
    expect(api.sent('POST', '/admin/news'), isEmpty);
  });

  testWidgets('objava odmah šalje sliku po sadržaju i nema datuma', (tester) async {
    final api = _api(routes: {'POST /admin/news': (_) => json(201, _news(title: 'Novi termin'))});
    await _open(tester, api, picker: _FakePicker(_png, name: 'slika.jpg'));
    await _tap(tester, find.text('2'));
    await _tap(tester, find.text('Nova obavijest'));

    await _tap(tester, _confirm('Objavi'));
    expect(find.text('Slika je obavezna.'), findsOneWidget);
    expect(find.text('Naslov je obavezan.'), findsOneWidget);
    expect(find.text('Tekst je obavezan.'), findsOneWidget);
    expect(api.sent('POST', '/admin/news'), isEmpty);

    await _tap(tester, find.text('Izaberi sliku'));
    expect(find.text('Slika je obavezna.'), findsNothing);
    await _fill(tester);
    await _tap(tester, _confirm('Objavi'));

    final request = api.sent('POST', '/admin/news').single;
    expect(_part(request, 'title'), 'Novi termin');
    expect(_part(request, 'content'), 'Tekst obavijesti');
    expect(_body(request), isNot(contains('publishedAt')));
    expect(_body(request), contains('filename="slika.jpg"'));
    expect(_body(request).toLowerCase(), contains('content-type: image/png'));
    expect(find.text('Obavijest „Novi termin“ je objavljena. Korisnici dobijaju notifikaciju uskoro.'), findsOneWidget);
    expect(_lists(api).last['page'], '1');
  });

  testWidgets('tekst s ekstenzijom slike daje grešku bez slanja', (tester) async {
    final api = _api();
    await _open(tester, api, picker: _FakePicker(Uint8List.fromList('nije slika'.codeUnits)));
    await _tap(tester, find.text('Nova obavijest'));
    await _tap(tester, find.text('Izaberi sliku'));
    expect(find.text(ImageFilePicker.invalidMessage), findsOneWidget);

    await _fill(tester);
    await _tap(tester, _confirm('Objavi'));
    expect(find.text(ImageFilePicker.invalidMessage), findsOneWidget);
    expect(api.sent('POST', '/admin/news'), isEmpty);
  });

  testWidgets('zakazivanje traži datum i vrijeme', (tester) async {
    await _open(tester, _api(), picker: _FakePicker(_png));
    await _tap(tester, find.text('Nova obavijest'));
    await _tap(tester, find.text('Zakaži'));
    await _tap(tester, _confirm('Zakaži'));

    expect(find.text('Datum objave je obavezan.'), findsOneWidget);
    expect(find.text('Vrijeme objave je obavezno.'), findsOneWidget);

    // Kalendar i sat su na bosanskom i otvaraju se iznad forme
    await _tap(tester, find.byType(DateField));
    expect(find.text('Otkaži'), findsOneWidget);
    await _tap(tester, find.text('Otkaži'));
    await _tap(tester, find.byType(TimeField));
    expect(find.byType(TimePickerDialog), findsOneWidget);
  });

  testWidgets('izmjena zakazane šalje isti termin u UTC, a stara slika ostaje', (tester) async {
    final soon = DateTime.now().toUtc().add(const Duration(days: 30));
    final termin = DateTime.utc(soon.year, soon.month, soon.day, 8, 30);
    final news = _news(published: false, publishedAt: termin.toIso8601String());
    final api = _api(
      routes: {'GET /admin/news/3': (_) => json(200, news), 'PUT /admin/news/3': (_) => json(200, news)},
    );
    await _open(tester, api);
    await _tap(tester, find.text('Planirano održavanje'));
    await _tap(tester, find.text('Uredi'));
    await _tap(tester, _confirm('Sačuvaj'));

    final request = api.sent('PUT', '/admin/news/3').single;
    expect(_part(request, 'publishedAt'), termin.toIso8601String());
    expect(_body(request), isNot(contains('filename')));
    expect(find.text('Izmjene su sačuvane: Planirano održavanje.'), findsOneWidget);
  });

  testWidgets('nova zakazana šalje lokalni termin kao UTC, a greška servera stoji ispod datuma', (tester) async {
    const message = 'Objava se može zakazati najviše godinu dana unaprijed.';
    var fail = true;
    final api = _api(
      routes: {
        'POST /admin/news': (_) => fail
            ? json(400, {
                'message': 'Podaci nisu ispravni.',
                'errors': {
                  'publishedAt': [message],
                },
              })
            : json(201, _news(published: false, title: 'Novi termin')),
      },
    );
    await _open(tester, api, picker: _FakePicker(_png));
    await _tap(tester, find.text('Nova obavijest'));
    await _tap(tester, find.text('Izaberi sliku'));
    await _fill(tester);
    await _tap(tester, find.text('Zakaži'));

    final day = DateUtils.addDaysToDate(DateUtils.dateOnly(DateTime.now()), 3);
    await _tap(tester, find.byType(DateField));
    Navigator.of(tester.element(find.byType(DatePickerDialog))).pop(day);
    await tester.pumpAndSettle();
    await _tap(tester, find.byType(TimeField));
    Navigator.of(tester.element(find.byType(TimePickerDialog))).pop(const TimeOfDay(hour: 9, minute: 5));
    await tester.pumpAndSettle();
    expect(find.text('09:05'), findsOneWidget);

    await _tap(tester, _confirm('Zakaži'));
    expect(find.text(message), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Objavi odmah'));
    await _tap(tester, find.text('Zakaži').first);
    await _tap(tester, _confirm('Zakaži'));
    expect(
      _part(api.sent('POST', '/admin/news').last, 'publishedAt'),
      DateTime(day.year, day.month, day.day, 9, 5).toUtc().toIso8601String(),
    );
    expect(find.textContaining('je zakazana za'), findsOneWidget);
  });

  testWidgets('prošlo vrijeme današnje objave daje grešku ispod vremena', (tester) async {
    await _open(tester, _api(), picker: _FakePicker(_png));
    await _tap(tester, find.text('Nova obavijest'));
    await _tap(tester, find.text('Zakaži'));
    await _tap(tester, find.byType(DateField));
    Navigator.of(tester.element(find.byType(DatePickerDialog))).pop(DateUtils.dateOnly(DateTime.now()));
    await tester.pumpAndSettle();
    await _tap(tester, find.byType(TimeField));
    Navigator.of(tester.element(find.byType(TimePickerDialog))).pop(const TimeOfDay(hour: 0, minute: 0));
    await tester.pumpAndSettle();
    await _tap(tester, _confirm('Zakaži'));

    expect(find.text('Vrijeme objave mora biti u budućnosti.'), findsOneWidget);
  });

  testWidgets('zakazana objavljena dok je panel otvoren uređuje se kao objavljena', (tester) async {
    final published = _news(publishedAt: '2026-05-04T10:00:00Z');
    var reads = 0;
    final api = _api(
      published: false,
      routes: {
        'GET /admin/news/3': (_) => json(200, reads++ == 0 ? _news(published: false) : published),
        'PUT /admin/news/3': (_) => json(200, published),
      },
    );
    await _open(tester, api);
    await _tap(tester, find.text('Planirano održavanje'));
    await _tap(tester, find.text('Uredi'));
    expect(find.text('Datum objave se ne mijenja kad je obavijest već objavljena.'), findsOneWidget);

    await _tap(tester, _confirm('Sačuvaj'));
    expect(_body(api.sent('PUT', '/admin/news/3').single), isNot(contains('publishedAt')));
    expect(find.text('Izmjene su sačuvane: Planirano održavanje.'), findsOneWidget);
  });

  testWidgets('objavljenoj se datum ne mijenja i ne šalje', (tester) async {
    final api = _api(routes: {'PUT /admin/news/3': (_) => json(200, _news())});
    await _open(tester, api);
    await _tap(tester, find.text('Planirano održavanje'));
    await _tap(tester, find.text('Uredi'));

    expect(find.text('Datum objave se ne mijenja kad je obavijest već objavljena.'), findsOneWidget);
    expect(find.text('Objavi odmah'), findsNothing);
    await _tap(tester, _confirm('Sačuvaj'));
    expect(_body(api.sent('PUT', '/admin/news/3').single), isNot(contains('publishedAt')));
  });

  testWidgets('greška servera za sliku stoji ispod slike', (tester) async {
    const message = 'Slika je prevelika. Najveća dozvoljena veličina je 2 MB.';
    final api = _api(
      routes: {
        'POST /admin/news': (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'image': [message],
          },
        }),
      },
    );
    await _open(tester, api, picker: _FakePicker(_png));
    await _tap(tester, find.text('Nova obavijest'));
    await _tap(tester, find.text('Izaberi sliku'));
    await _fill(tester);
    await _tap(tester, _confirm('Objavi'));
    expect(find.text(message), findsOneWidget);

    await _tap(tester, find.text('Promijeni sliku'));
    expect(find.text(message), findsNothing);
  });

  testWidgets('brisanje traži potvrdu, zatvara panel i osvježi listu', (tester) async {
    final api = _api(routes: {'DELETE /admin/news/3': (_) => http.Response('', 204)});
    await _open(tester, api);
    await _tap(tester, find.text('Planirano održavanje'));
    expect(find.text('Aplikacija neće biti dostupna.'), findsOneWidget);
    await _tap(tester, find.text('Obriši'));
    expect(api.sent('DELETE', '/admin/news/3'), isEmpty);

    await _tap(tester, _confirm('Obriši'));
    expect(find.text('Obavijest „Planirano održavanje“ je obrisana.'), findsOneWidget);
    expect(find.text('Aplikacija neće biti dostupna.'), findsNothing);
    expect(_lists(api), hasLength(2));
  });

  testWidgets('prazna lista i greška liste imaju svoj tekst', (tester) async {
    var fail = true;
    final api = _api(
      routes: {
        'GET /admin/news': (_) => fail ? json(503, {'message': 'Servis nije dostupan.'}) : page([]),
      },
    );
    await _open(tester, api);
    expect(find.text('Servis nije dostupan.'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Još nema obavijesti'), findsOneWidget);
  });

  testWidgets('na 1280×720 i u tamnoj temi nema overflowa, ni s panelom i formom', (tester) async {
    await _open(tester, _api(published: false), size: const Size(1280, 720));
    await _tap(tester, find.byType(ThemeModeButton));
    await _tap(tester, find.text('Planirano održavanje'));
    await _tap(tester, find.text('Uredi'));

    expect(tester.takeException(), isNull);
  });

  test('tip slike je iz bajtova', () {
    Uint8List bytes(List<int> values) => Uint8List.fromList(values);
    expect(ImageFile.contentTypeOf(_png), 'image/png');
    expect(ImageFile.contentTypeOf(bytes([0xFF, 0xD8, 0xFF, 0xE0])), 'image/jpeg');
    expect(ImageFile.contentTypeOf(bytes([...'RIFF'.codeUnits, 1, 2, 3, 4, ...'WEBP'.codeUnits])), 'image/webp');
    expect(ImageFile.contentTypeOf(bytes([...'RIFF'.codeUnits, 1, 2, 3, 4, ...'WAVE'.codeUnits])), isNull);
    expect(ImageFile.contentTypeOf(bytes([])), isNull);
  });
}
