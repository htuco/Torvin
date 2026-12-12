import 'package:flutter/material.dart';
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

  BoxDecoration iconBox(WidgetTester tester) => tester
      .widget<Container>(find.ancestor(of: find.byType(Icon), matching: find.byType(Container)).first)
      .decoration! as BoxDecoration;

  testWidgets('poslana je neutralna, a primljena zelena, u obje teme (1b, 1o)', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final colors = theme.extension<TorvinColors>()!;

      await pump(tester, 'Sent', theme);
      expect(iconBox(tester).color, theme.colorScheme.surfaceContainerHigh);
      expect(tester.widget<Icon>(find.byType(Icon)).color, theme.colorScheme.onSurface);

      await pump(tester, 'Received', theme);
      expect(iconBox(tester).color, colors.successTint);
      expect(tester.widget<Icon>(find.byType(Icon)).color, colors.successText);
    }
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
    expect(find.byIcon(LucideIcons.arrowUpRight), findsOneWidget);
  });
}
