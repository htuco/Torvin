import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<void> pump(WidgetTester tester, {String? blockedLabel, CardNetwork? network, double width = 342}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: TorvinCard(
                  last4Digits: '4821',
                  holderName: 'Amra Hodžić',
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

  testWidgets('natpis mreže dolazi iz podataka, a bez mreže ga nema', (tester) async {
    await pump(tester, network: CardNetwork.visa);
    expect(find.text('VISA'), findsOneWidget);

    await pump(tester);
    expect(find.text('VISA'), findsNothing);
  });
}
