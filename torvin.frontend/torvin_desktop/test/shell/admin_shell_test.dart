import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

void main() {
  testWidgets('sidebar ima sve grupe modula, a aktivna stavka ima tihu podlogu i crvenu ikonu', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession());

    for (final group in ['Pregled', 'Korisnici i kartice', 'Promet', 'Sistem']) {
      expect(find.text(group), findsOneWidget);
    }
    final item = find.ancestor(of: find.text('Dashboard').first, matching: find.byType(Material)).first;
    final theme = Theme.of(tester.element(find.text('Pregled')));
    expect(tester.widget<Material>(item).color, theme.colorScheme.surfaceContainerHigh);
    final icon = find.descendant(of: item, matching: find.byType(Icon));
    expect(tester.widget<Icon>(icon).color, theme.colorScheme.primary);
  });

  testWidgets('korisnički blok pokazuje administratora, a iz njegovog menija se odjavljuje', (tester) async {
    final api = FakeApi({'POST /auth/logout': (_) => json(204, {})});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());

    // Stavka u meniju i naslov ekrana; breadcrumba nema
    expect(find.text('Dashboard'), findsNWidgets(2));
    expect(find.text('Admin Torvin'), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('AT'), findsOneWidget);
    expect(find.text('Odjava'), findsNothing);

    await tester.tap(find.byTooltip('Korisnički meni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();

    expect(find.text('Prijava za administratore'), findsOneWidget);
  });

  testWidgets('okvir na najužem prozoru (1280) i u tamnoj temi nema overflowa, s tamnim tokenima v3', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession());
    await tester.tap(find.byType(ThemeModeButton));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final scheme = Theme.of(tester.element(find.text('Pregled'))).colorScheme;
    expect(scheme.brightness, Brightness.dark);
    expect(scheme.surface, const Color(0xFF0B0B0D));
    expect(scheme.outline, const Color(0xFF232327));
  });

  testWidgets('na visini 720 se do zadnje stavke menija dolazi skrolom, a logo ostaje', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession(), size: const Size(1280, 720));
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Audit trag'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audit trag'));
    await tester.pumpAndSettle();

    expect(find.text('Audit trag'), findsNWidgets(2)); // stavka i naslov
    expect(tester.getTopLeft(find.text('Torvin')).dy, greaterThan(0));
  });

  testWidgets('Poništenja imaju badge broja zahtjeva na čekanju', (tester) async {
    final api = FakeApi({'GET /admin/reversal-requests': (_) => pendingCount(4)});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());

    expect(find.text('Poništenja'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    final query = api.sent('GET', '/admin/reversal-requests').single.url.queryParameters;
    expect(query['status'], 'Pending');
    expect(query['pageSize'], '1');
  });

  testWidgets('badge se ne crta kad nema zahtjeva na čekanju', (tester) async {
    final api = FakeApi({'GET /admin/reversal-requests': (_) => pendingCount(0)});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());

    expect(find.text('Poništenja'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });
}
