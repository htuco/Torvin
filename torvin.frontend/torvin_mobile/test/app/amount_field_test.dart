import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/amount_field.dart';

void main() {
  testWidgets('valuta stoji u sredini polja, a ne uz gornju ivicu (primjedba 9)', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Form(
          child: AmountField(controller: controller, label: 'Iznos', currency: 'BAM', validator: (_) => null),
        ),
      ),
    ));

    expect(tester.getCenter(find.text('BAM')).dy, closeTo(tester.getCenter(find.byType(TextField)).dy, 0.5));
  });
}
