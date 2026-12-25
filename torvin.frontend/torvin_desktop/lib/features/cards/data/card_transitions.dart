import 'package:torvin_core/torvin_core.dart';

/// Statusi koje administrator može izabrati, isto kao `CardStateMachine.AdminTransitions` na backendu. Isteklu karticu
/// postavlja sistem, a administrator je može samo zatvoriti. Ovdje se samo
/// sužava izbor u dijalogu, a konačnu odluku i poruku daje server.
abstract final class CardTransitions {
  static const Map<String, List<String>> _admin = {
    // Karticu na čekanju aktivira samo vlasnik kodom iz emaila
    CardStatusCodes.pending: [CardStatusCodes.closed],
    CardStatusCodes.active: [
      CardStatusCodes.blocked,
      CardStatusCodes.lost,
      CardStatusCodes.stolen,
      CardStatusCodes.closed,
    ],
    CardStatusCodes.blocked: [
      CardStatusCodes.active,
      CardStatusCodes.lost,
      CardStatusCodes.stolen,
      CardStatusCodes.closed,
    ],
    CardStatusCodes.lost: [CardStatusCodes.closed],
    CardStatusCodes.stolen: [CardStatusCodes.closed],
    CardStatusCodes.expired: [CardStatusCodes.closed],
  };

  static List<String> from(String statusCode) => _admin[statusCode] ?? const [];

  /// Izgubljena, ukradena i zatvorena kartica se ne vraća u upotrebu. Istekla isto, ali se ne može izabrati.
  static bool isFinal(String statusCode) =>
      statusCode == CardStatusCodes.lost ||
      statusCode == CardStatusCodes.stolen ||
      statusCode == CardStatusCodes.closed;
}
