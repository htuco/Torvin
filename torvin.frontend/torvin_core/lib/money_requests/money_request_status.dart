import '../widgets/status_chip.dart';

/// Status zahtjeva za novac, isto kao `MoneyRequestStatus` na backendu. Prelaze čuva server
/// (`MoneyRequestStateMachine`): plaćen, odbijen i otkazan zahtjev su konačni.
enum MoneyRequestStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected'),
  paid('Paid'),
  cancelled('Cancelled');

  const MoneyRequestStatus(this.apiName);

  final String apiName;

  static MoneyRequestStatus fromApi(String value) => values.firstWhere(
    (status) => status.apiName == value,
    orElse: () => throw FormatException('Nepoznat status zahtjeva za novac: $value'),
  );
}

/// Naziv i ton statusa zahtjeva, isti u listi i u detaljima. API šalje samo kod statusa (enum).
extension MoneyRequestStatusAppearance on MoneyRequestStatus {
  String get label => switch (this) {
    MoneyRequestStatus.pending => 'Na čekanju',
    MoneyRequestStatus.accepted => 'Prihvaćen',
    MoneyRequestStatus.rejected => 'Odbijen',
    MoneyRequestStatus.paid => 'Plaćen',
    MoneyRequestStatus.cancelled => 'Otkazan',
  };

  /// Čeka odgovor ili plaćanje je upozorenje, plaćen uspjeh, odbijen greška, a otkazan neutralan.
  StatusTone get tone => switch (this) {
    MoneyRequestStatus.pending || MoneyRequestStatus.accepted => StatusTone.warning,
    MoneyRequestStatus.paid => StatusTone.success,
    MoneyRequestStatus.rejected => StatusTone.error,
    MoneyRequestStatus.cancelled => StatusTone.neutral,
  };
}
