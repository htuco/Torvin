import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

void main() {
  testWidgets('sidebar ima samo grupe s modulima koji rade, a aktivna stavka je puna primarna', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession());

    expect(find.text('PREGLED'), findsOneWidget);
    // Moduli iz ostalih grupa još ne rade, pa se grupe ne crtaju (nema onemogućenih stavki bez funkcije)
    expect(find.text('KORISNICI I KARTICE'), findsNothing);
    expect(find.text('SISTEM'), findsNothing);

    final active = tester.widget<Material>(
      find.ancestor(of: find.text('Dashboard').first, matching: find.byType(Material)).first,
    );
    final theme = Theme.of(tester.element(find.text('PREGLED')));
    expect(active.color, theme.colorScheme.primary);
  });

  testWidgets('top bar pokazuje modul u breadcrumbu, administratora i odjavu', (tester) async {
    final api = FakeApi({'POST /auth/logout': (_) => json(204, {})});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());

    // Naziv uz logo u sidebaru i početak breadcrumba
    expect(find.text('Torvin Admin'), findsNWidgets(2));
    // Stavka u sidebaru i breadcrumb
    expect(find.text('Dashboard'), findsNWidgets(2));
    expect(find.text('Admin Torvin'), findsOneWidget);
    expect(find.text('AT'), findsOneWidget);

    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();

    expect(find.text('Prijava za administratore'), findsOneWidget);
  });

  testWidgets('okvir na najužem prozoru (1280) i u tamnoj temi nema overflowa', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession());
    await tester.tap(find.byType(ThemeModeButton));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final scheme = Theme.of(tester.element(find.text('PREGLED'))).colorScheme;
    expect(scheme.brightness, Brightness.dark);

    // Avatar u tamnoj temi je krug u boji ivice sa svijetlim inicijalima (AdminTopBar2Dark)
    final avatar = tester.widget<Container>(find.ancestor(of: find.text('AT'), matching: find.byType(Container)).first);
    expect((avatar.decoration! as BoxDecoration).color, scheme.outline);
    expect(tester.widget<Text>(find.text('AT')).style!.color, scheme.onSurface);
  });
}
