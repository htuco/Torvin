import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

Map<String, dynamic> reversalJson({
  String status = 'Rejected',
  String? decisionReason = 'Primalac je potvrdio uplatu.',
}) => {
  'id': 3,
  'transactionId': 1,
  'transactionReferenceNumber': 'TRV-261120-0001',
  'amount': 120.0000,
  'currencyCode': 'BAM',
  'requestedByUserId': 4,
  'requestedByFirstName': 'Amra',
  'requestedByLastName': 'Hodžić',
  'reason': 'Greškom sam poslala pogrešan iznos.',
  'status': status,
  'decisionReason': decisionReason,
  'createdAt': '2026-11-21T10:00:00Z',
  'decidedAt': '2026-11-22T08:30:00Z',
  'correctiveTransactionId': null,
};

void main() {
  test('zahtjev za poništenje iz JSON-a: status, razlozi i datumi u UTC', () {
    final reversal = ReversalRequestResponse.fromJson(reversalJson());

    expect(reversal.status, ReversalRequestStatus.rejected);
    expect(reversal.amount, 120);
    expect(reversal.reason, 'Greškom sam poslala pogrešan iznos.');
    expect(reversal.decisionReason, 'Primalac je potvrdio uplatu.');
    expect(reversal.createdAt, DateTime.utc(2026, 11, 21, 10));
    expect(reversal.decidedAt, DateTime.utc(2026, 11, 22, 8, 30));
    expect(reversal.correctiveTransactionId, isNull);
  });

  test('zahtjev na čekanju nema odluke', () {
    final json = reversalJson(status: 'Pending', decisionReason: null)..['decidedAt'] = null;
    final reversal = ReversalRequestResponse.fromJson(json);

    expect(reversal.status, ReversalRequestStatus.pending);
    expect(reversal.decisionReason, isNull);
    expect(reversal.decidedAt, isNull);
  });

  test('nepoznat status je greška formata, a ne tihi podrazumijevani status', () {
    expect(() => ReversalRequestResponse.fromJson(reversalJson(status: 'Unknown')), throwsFormatException);
  });

  test('svaki status ima naziv i ton chipa', () {
    expect(ReversalRequestStatus.values.map((status) => status.label), [
      'Na čekanju',
      'Odobren',
      'Odbijen',
      'Otkazan',
    ]);
    expect(ReversalRequestStatus.values.map((status) => status.tone), [
      StatusTone.warning,
      StatusTone.success,
      StatusTone.error,
      StatusTone.neutral,
    ]);
  });
}
