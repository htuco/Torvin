import 'package:torvin_core/torvin_core.dart';

import '../data/standing_order_response.dart';

/// Naziv i ton statusa naloga, isti u listi i u detaljima. API šalje samo kod statusa (enum).
extension StandingOrderStatusAppearance on StandingOrderStatus {
  String get label => switch (this) {
    StandingOrderStatus.active => 'Aktivan',
    StandingOrderStatus.paused => 'Pauziran',
    StandingOrderStatus.cancelled => 'Otkazan',
    StandingOrderStatus.completed => 'Završen',
    StandingOrderStatus.failed => 'Neuspio',
  };

  /// Aktivan nalog radi (uspjeh), pauziran čeka korisnika (upozorenje), neuspio traži novi nalog (greška), a otkazan i
  /// završen su samo historija (neutralni).
  StatusTone get tone => switch (this) {
    StandingOrderStatus.active => StatusTone.success,
    StandingOrderStatus.paused => StatusTone.warning,
    StandingOrderStatus.failed => StatusTone.error,
    StandingOrderStatus.cancelled || StandingOrderStatus.completed => StatusTone.neutral,
  };
}

extension StandingOrderFrequencyAppearance on StandingOrderFrequency {
  String get label => switch (this) {
    StandingOrderFrequency.once => 'Jednokratno',
    StandingOrderFrequency.daily => 'Dnevno',
    StandingOrderFrequency.weekly => 'Sedmično',
    StandingOrderFrequency.monthly => 'Mjesečno',
  };
}

extension StandingOrderExecutionAppearance on StandingOrderExecutionResponse {
  String get label => succeeded ? 'Uspješno' : 'Neuspješno';

  StatusTone get tone => succeeded ? StatusTone.success : StatusTone.error;
}

/// "1 aktivan", "3 aktivna", "5 aktivnih" (pločica u Uslugama). Oblik zavisi od zadnje cifre, a 11–14 su uvijek
/// "aktivnih".
String activeOrdersLabel(int count) {
  final lastTwo = count % 100;
  final last = count % 10;
  final word = switch (last) {
    _ when lastTwo >= 11 && lastTwo <= 14 => 'aktivnih',
    1 => 'aktivan',
    2 || 3 || 4 => 'aktivna',
    _ => 'aktivnih',
  };
  return '$count $word';
}
