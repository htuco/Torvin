import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

void main() {
  testWidgets('bez sesije prikazuje prijavu za administratore', (WidgetTester tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard');

    expect(find.text('Prijava za administratore'), findsOneWidget);
    expect(find.text('Prijavi se'), findsOneWidget);
  });
}
