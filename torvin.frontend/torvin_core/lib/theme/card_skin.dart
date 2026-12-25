import 'package:flutter/painting.dart';

/// Boje lica kartice po varijanti (dizajn v3 §2). Iste su u svijetloj i tamnoj temi, jer je kartica predmet, a ne
/// površina ekrana. Providnost motiva i odsjaja je dio crteža iz dizajna.
class CardSkin {
  const CardSkin({required this.base, required this.motif, required this.secondary, required this.glow});

  final Color base;

  /// Veliki "T" u pozadini.
  final Color motif;

  /// Tip, ime i datum.
  final Color secondary;

  /// Radijalni odsjaj gore lijevo.
  final Color glow;

  static const CardSkin red = CardSkin(
    base: Color(0xFFE7000B),
    motif: Color(0x29000000),
    secondary: Color(0xFFFFE0E0),
    glow: Color(0x38FFFFFF),
  );

  static const CardSkin graphite = CardSkin(
    base: Color(0xFF18181B),
    motif: Color(0xE6E7000B),
    secondary: Color(0xFFA1A1A1),
    glow: Color(0x14FFFFFF),
  );

  static const CardSkin slate = CardSkin(
    base: Color(0xFF45556C),
    motif: Color(0x12FFFFFF),
    secondary: Color(0xFFD4DBE6),
    glow: Color(0x24FFFFFF),
  );

  static const CardSkin blocked = CardSkin(
    base: Color(0xFF8A96A8),
    motif: Color(0x14FFFFFF),
    secondary: Color(0xFFEEF1F5),
    glow: Color(0x1AFFFFFF),
  );

  /// Glavni tekst i znak na svakoj varijanti.
  static const Color ink = Color(0xFFFDFDFD);

  /// Unutrašnja ivica kartice.
  static const Color edge = Color(0x24FFFFFF);

  static const List<Color> chip = [Color(0xFFF6DE9C), Color(0xFFD9B25C), Color(0xFFBE9241)];
  static const Color chipLine = Color(0x59503200);
  static const Color chipEdge = Color(0x40503200);
  static const Color miniEdge = Color(0x26FFFFFF);

  static const Color blockedVeil = Color(0x4728303C);
  static const Color blockedPill = Color(0xF2FFFFFF);
  static const Color blockedPillText = Color(0xFF0A0A0A);
}
