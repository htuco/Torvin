import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/transactions/presentation/transaction_tile.dart';

import '../support/fake_api.dart';

void main() {
  // MaterialApp animira promjenu teme, pa se boje čitaju tek kad animacija završi
  Future<void> pump(WidgetTester tester, String direction, ThemeData theme) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        body: TransactionTile(
          transaction: TransactionResponse.fromJson(transactionJson(direction: direction)),
          onTap: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  BoxDecoration avatar(WidgetTester tester) => tester
      .widget<Container>(find.ancestor(of: find.text('MP'), matching: find.byType(Container)).first)
      .decoration! as BoxDecoration;

  testWidgets('bez kategorije su inicijali, a smjer daju boja i predznak, u obje teme (v3 §1)', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final colors = theme.extension<TorvinColors>()!;

      await pump(tester, 'Sent', theme);
      expect(avatar(tester).color, theme.colorScheme.surfaceContainerHigh);
      expect(tester.widget<Text>(find.text('${MoneyFormatter.minus}120,00 BAM')).style!.color, colors.errorText);

      await pump(tester, 'Received', theme);
      expect(avatar(tester).color, colors.successTint);
      expect(tester.widget<Text>(find.text('+120,00 BAM')).style!.color, colors.successText);
    }
  });

  testWidgets('kategorija se vidi ikonom, a nova koju admin doda dobija oznaku', (tester) async {
    for (final (name, icon) in [('Zdravlje', LucideIcons.heartPulse), ('Putovanja', LucideIcons.tag)]) {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: TransactionTile(
            transaction: TransactionResponse.fromJson(transactionJson()
              ..['transactionCategoryId'] = 5
              ..['transactionCategoryName'] = name),
            onTap: () {},
          ),
        ),
      ));

      expect(find.byIcon(icon), findsOneWidget);
      expect(find.text('MP'), findsNothing);
    }
  });

  testWidgets('na 360 px uz veliki iznos ime i druga linija ostaju u jednom redu', (tester) async {
    // Pravi font, jer je testni (kvadratni znakovi) puno širi od Intera
    final inter = FontLoader(AppTheme.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      final bytes = File('../torvin_core/assets/fonts/Inter-$weight.ttf').readAsBytesSync();
      inter.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await inter.load();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
          child: TransactionTile(
            transaction: TransactionResponse.fromJson(transactionJson()..['amount'] = 123456.78),
            date: TransactionTileDate.time,
            onTap: () {},
          ),
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text('Marko Petrović')).height, AppConstants.listRowLineHeight);
    expect(tester.getSize(find.textContaining('••••')).height, 18);
  });

  testWidgets('naslov i iznos su 15 s visinom reda 20', (tester) async {
    await pump(tester, 'Sent', AppTheme.lightTheme);

    final title = tester.widget<Text>(find.text('Marko Petrović')).style!;
    expect(title.fontSize! * title.height!, AppConstants.listRowLineHeight);
    final amount = tester.widget<Text>(find.text('${MoneyFormatter.minus}120,00 BAM')).style!;
    expect(amount.fontSize! * amount.height!, AppConstants.listRowLineHeight);
  });

  testWidgets('status je tačka i riječ u istom redu s vremenom, a ne chip ispod (1o)', (tester) async {
    final reversed = transactionJson()
      ..['transactionStatusCode'] = 'Reversed'
      ..['transactionStatusName'] = 'Poništena';
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TransactionTile(
          transaction: TransactionResponse.fromJson(reversed),
          date: TransactionTileDate.time,
          onTap: () {},
        ),
      ),
    ));

    expect(find.byType(StatusChip), findsNothing);
    final status = find.widgetWithText(StatusLabel, 'Poništena');
    expect(status, findsOneWidget);
    final time = tester.getRect(find.textContaining(DateFormatter.time(DateTime.parse('2026-11-20T09:15:00Z'))));
    expect(tester.getRect(status).center.dy, closeTo(time.center.dy, 1));
    expect(tester.getRect(status).left - time.right, AppConstants.spacingSM);
  });

  testWidgets('izvršena transakcija nema status u redu', (tester) async {
    await pump(tester, 'Sent', AppTheme.lightTheme);

    expect(find.byType(StatusLabel), findsNothing);
  });

  testWidgets('dopuna je priliv s nazivom tipa, a bez inicijala', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TransactionTile(
          transaction: TransactionResponse.fromJson(
            transactionJson(direction: 'Received', typeCode: 'TopUp', typeName: 'Dopuna'),
          ),
          onTap: () {},
        ),
      ),
    ));

    expect(find.text('Dopuna'), findsOneWidget);
    expect(find.text('Marko Petrović'), findsNothing);
    expect(find.text('MP'), findsNothing);
    expect(find.text('+120,00 BAM'), findsOneWidget);
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);
  });

  testWidgets('prenos između mojih kartica: naziv tipa, a van historije kartice bez predznaka i s ikonom prenosa',
      (tester) async {
    final own = TransactionResponse.fromJson(
      transactionJson(typeCode: 'OwnCardTransfer', typeName: 'Prenos između mojih kartica'),
    );
    Future<void> pumpOwn({required bool inCardHistory}) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: TransactionTile(transaction: own, onTap: () {}, inCardHistory: inCardHistory)),
        ));

    await pumpOwn(inCardHistory: false);
    expect(find.text('Prenos između mojih kartica'), findsOneWidget);
    expect(find.text('Marko Petrović'), findsNothing);
    expect(find.text('120,00 BAM'), findsOneWidget);
    expect(find.byIcon(LucideIcons.arrowLeftRight), findsOneWidget);

    await pumpOwn(inCardHistory: true);
    expect(find.text('−120,00 BAM'), findsOneWidget);
  });
}
