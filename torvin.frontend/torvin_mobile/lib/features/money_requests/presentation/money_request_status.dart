import 'package:torvin_core/torvin_core.dart';

import '../data/money_request_response.dart';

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
