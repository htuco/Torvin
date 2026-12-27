import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/auth/presentation/admin_auth_frame.dart';

import '../support/fake_api.dart';

void main() {
  const wrongTitle = 'Pogrešni podaci za prijavu.';
  final login = find.widgetWithText(TorvinTextField, 'Korisničko ime ili email');
  final password = find.widgetWithText(TorvinTextField, 'Lozinka');

  String textIn(WidgetTester tester, Finder field) => tester
      .widget<EditableText>(find.descendant(of: field, matching: find.byType(EditableText)))
      .controller
      .text;

  InputDecoration decorationOf(WidgetTester tester, Finder field) =>
      tester.widget<InputDecorator>(find.descendant(of: field, matching: find.byType(InputDecorator))).decoration;

  Future<void> signIn(WidgetTester tester, http.Response response, {Size size = const Size(1440, 900)}) async {
    await pumpAdminAt(tester, FakeApi({'POST /auth/login': (_) => response}), '/dashboard', size: size);
    await tester.enterText(login, 'lejla.mujic');
    await tester.enterText(password, 'pogresna12');
    await tester.ensureVisible(find.text('Prijavi se'));
    await tester.tap(find.text('Prijavi se'));
    await tester.pumpAndSettle();
  }

  testWidgets('pogrešni podaci: okvir iznad polja, korisničko ime ostaje, a lozinka se briše', (tester) async {
    await signIn(tester, json(400, {'message': 'Pogrešno korisničko ime ili lozinka.'}));

    final error = find.byType(AdminAuthError);
    expect(find.descendant(of: error, matching: find.textContaining(wrongTitle)), findsOneWidget);
    expect(tester.getBottomLeft(error).dy, lessThan(tester.getTopLeft(login).dy));
    expect(textIn(tester, login), 'lejla.mujic');
    expect(textIn(tester, password), isEmpty);
    // Polje je crveno, ali se ne žali da je prazno
    expect(find.text('Lozinka je obavezna.'), findsNothing);
    final border = decorationOf(tester, password).enabledBorder! as OutlineInputBorder;
    expect(border.borderSide.color, AdminAuthStyle.primary);

    await tester.enterText(password, 'nova');
    await tester.pump();
    expect(error, findsNothing);
  });

  testWidgets('poslije pogrešnih podataka fokus je na lozinki, a ponovni klik bez unosa traži lozinku', (tester) async {
    await signIn(tester, json(400, {'message': 'x'}));

    final input = tester.widget<EditableText>(find.descendant(of: password, matching: find.byType(EditableText)));
    expect(input.focusNode.hasFocus, isTrue);

    await tester.tap(find.text('Prijavi se'));
    await tester.pumpAndSettle();
    expect(find.text('Lozinka je obavezna.'), findsOneWidget);
  });

  testWidgets('validacija sa servera stoji ispod polja i ne tumači se kao pogrešni podaci', (tester) async {
    await signIn(
      tester,
      json(400, {
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'login': ['Neispravno korisničko ime.'],
        },
      }),
    );

    expect(find.descendant(of: login, matching: find.text('Neispravno korisničko ime.')), findsOneWidget);
    expect(find.textContaining(wrongTitle), findsNothing);
    expect(textIn(tester, password), 'pogresna12');
  });

  testWidgets('dok prijava traje dugme zadržava boju teksta i šalje samo jedan zahtjev', (tester) async {
    final response = Completer<http.Response>();
    final api = FakeApi({'POST /auth/login': (_) => response.future});
    await pumpAdminAt(tester, api, '/dashboard');
    await tester.enterText(login, 'lejla.mujic');
    await tester.enterText(password, 'pogresna12');

    Color colorOf() => DefaultTextStyle.of(tester.element(find.text('Prijavi se'))).style.color!;
    expect(DefaultTextStyle.of(tester.element(find.text('Prijavi se'))).style.fontSize, 15);
    expect(colorOf(), AdminAuthStyle.text);

    await tester.tap(find.text('Prijavi se'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(colorOf(), AdminAuthStyle.text);
    await tester.tap(find.text('Prijavi se'));
    await tester.pump();
    expect(api.sent('POST', '/auth/login'), hasLength(1));

    response.complete(json(400, {'message': 'x'}));
    await tester.pumpAndSettle();
  });

  testWidgets('tekst u polju počinje 16 od ivice, i s fokusom', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard');

    double inset() =>
        tester.getTopLeft(find.descendant(of: login, matching: find.byType(EditableText))).dx -
        tester.getTopLeft(find.descendant(of: login, matching: find.byType(TextField))).dx;
    expect(inset(), 16);

    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(inset(), 16);
  });

  testWidgets('druga greška pokazuje razlog sa servera, a lozinka ostaje', (tester) async {
    await signIn(tester, json(403, {'message': 'Račun je blokiran.'}));

    expect(find.textContaining('Račun je blokiran.'), findsOneWidget);
    expect(find.textContaining(wrongTitle), findsNothing);
    expect(textIn(tester, password), 'pogresna12');
  });

  testWidgets('ekran je taman i kad je aplikacija u svijetloj temi, a polja nemaju primjer unosa', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard');

    expect(decorationOf(tester, login).hintText, isNull);
    expect(decorationOf(tester, password).hintText, isNull);

    expect(Theme.of(tester.element(login)).brightness, Brightness.dark);
  });

  for (final (size, panel) in [
    (const Size(1440, 900), 540.0),
    (const Size(1100, 700), 540.0),
    (const Size(1000, 700), 480.0),
  ]) {
    testWidgets('panel je $panel na prozoru ${size.width.toInt()}, a forma 380 po njegovoj sredini', (tester) async {
      await pumpAdminAt(tester, FakeApi({}), '/dashboard', size: size);

      final field = tester.getRect(login);
      expect(field.width, 380);
      expect(field.center.dx, moreOrLessEquals(size.width - panel / 2, epsilon: 1));
    });
  }

  testWidgets('na niskom prozoru se forma skrola do dugmeta', (tester) async {
    await signIn(tester, json(400, {'message': 'x'}), size: const Size(1100, 360));

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Prijavi se'));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text('Prijavi se')).dy, lessThan(360));
  });
}
