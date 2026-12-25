import '../theme/card_skin.dart';
import '../widgets/status_chip.dart';
import 'card_status_codes.dart';

/// Kako kartica izgleda: varijanta po tipu i ton statusa. Isto pravilo za mobilnu i desktop.
abstract final class CardAppearance {
  /// Tipovi iz baze nemaju boju, pa se varijanta bira po ID-u tipa redom kroz tri (1 Debitna → crvena,
  /// 2 Prepaid → grafit, 3 Poslovna → slate). Novi tip dobija sljedeću u krugu.
  static CardSkin skin(int cardTypeId) {
    const skins = [CardSkin.red, CardSkin.graphite, CardSkin.slate];
    return skins[(cardTypeId - 1) % skins.length];
  }

  static StatusTone tone(String statusCode) => switch (statusCode) {
        CardStatusCodes.active => StatusTone.success,
        CardStatusCodes.pending => StatusTone.warning,
        CardStatusCodes.closed => StatusTone.neutral,
        _ => StatusTone.error,
      };

  /// Kartica koja se ne može koristiti je siva s oznakom. Kartica na čekanju to nije, jer se aktivira kodom.
  static bool isLocked(String statusCode) =>
      statusCode != CardStatusCodes.active && statusCode != CardStatusCodes.pending;
}
