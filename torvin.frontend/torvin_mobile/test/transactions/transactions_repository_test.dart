import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/transactions/data/transactions_repository.dart';

import '../support/fake_api.dart';

void main() {
  test('period ide kao početak prvog dana i početak dana poslije zadnjeg, oba lokalna i u UTC-u', () async {
    final api = FakeApi({'GET /transactions': (_) => json(200, page([]))});
    final repository = TransactionsRepository(
      ApiClient(httpClient: api.client, readToken: () async => 'token', onUnauthorized: () {}),
    );

    await repository.getPage(page: 1, dateFrom: DateTime(2026, 12, 3), dateTo: DateTime(2026, 12, 31));

    final query = api.sent('GET', '/transactions').single.url.queryParameters;
    expect(DateTime.parse(query['dateFrom']!), DateTime(2026, 12, 3).toUtc());
    // Zadnji dan je uključiv: kraj je ponoć poslije njega, i preko kraja mjeseca i godine
    expect(DateTime.parse(query['dateTo']!), DateTime(2027, 1, 1).toUtc());
    expect(query['dateFrom'], endsWith('Z'));
  });
}
