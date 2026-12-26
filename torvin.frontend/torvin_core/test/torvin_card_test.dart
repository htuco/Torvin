import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<void> pump(WidgetTester tester, {
    String? blockedLabel,
    CardNetwork? network,
    double width = 342,
    String holderName = 'Amra Hodžić',
  }) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: TorvinCard(
                  last4Digits: '4821',
                  holderName: holderName,
                  expiresAt: DateTime(2028, 5, 31),
                  skin: CardSkin.red,
                  typeName: 'Debitna',
                  currency: 'BAM',
                  network: network,
                  blockedLabel: blockedLabel,
                ),
              ),
            ),
          ),
        ),
      );

  Iterable<String> texts(WidgetTester tester) => tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '');

  Color base(WidgetTester tester) {
    final face = find.byWidgetPredicate(
      (widget) => widget is Container && widget.constraints == null && widget.foregroundDecoration != null,
    );
    return (tester.widget<Container>(face).decoration! as BoxDecoration).color!;
  }

  testWidgets('lice ima tip i valutu, maskiran broj, ime i rok', (tester) async {
    await pump(tester);

    expect(find.text('DEBITNA · BAM'), findsOneWidget);
    expect(find.text('•••• 4821'), findsOneWidget);
    expect(find.text('AMRA HODŽIĆ'), findsOneWidget);
    expect(find.text('05/28'), findsOneWidget);
    expect(base(tester), CardSkin.red.base);
    for (final text in texts(tester)) {
      expect(RegExp(r'\d{5,}').hasMatch(text.replaceAll(' ', '')), isFalse, reason: text);
    }
  });

  testWidgets('omjer je 1,586 na svakoj širini', (tester) async {
    for (final width in [300.0, 342.0]) {
      await pump(tester, width: width);

      final size = tester.getSize(find.byType(AspectRatio));
      expect(size.width / size.height, closeTo(TorvinCard.aspectRatio, 0.001));
    }
  });

  testWidgets('blokirana kartica je siva i ima oznaku s katancem', (tester) async {
    await pump(tester, blockedLabel: 'Blokirana');

    expect(find.byIcon(LucideIcons.lock), findsOneWidget);
    expect(find.text('Blokirana'), findsOneWidget);
    expect(base(tester), CardSkin.blocked.base);
  });

  testWidgets('logo mreže dolazi iz podataka, a čitač ekrana kaže mrežu; bez mreže ga nema', (tester) async {
    for (final network in CardNetwork.values) {
      await pump(tester, network: network);
      expect(tester.widget<CardNetworkLogo>(find.byType(CardNetworkLogo)).network, network);
      expect(find.bySemanticsLabel(RegExp('Debitna kartica ${network.apiName} •••• 4821')), findsOneWidget);
    }

    await pump(tester);
    expect(find.byType(CardNetworkLogo), findsNothing);
  });

  testWidgets('uz dugo ime na uskoj kartici logo je odvojen od datuma', (tester) async {
    for (final network in CardNetwork.values) {
      await pump(tester, network: network, width: 280, holderName: 'Aleksandra-Anastasija Hadžiselimović');
      await tester.pumpAndSettle();

      final gap = tester.getTopLeft(find.byType(CardNetworkLogo)).dx - tester.getTopRight(find.text('05/28')).dx;
      expect(gap, greaterThan(8));
      expect(tester.takeException(), isNull);
    }
  });
}
