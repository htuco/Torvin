import 'package:material_ui/material_ui.dart';

extension BottomInset on EdgeInsets {
  /// Razmak skrola uvećan za ono što stoji preko dna ekrana: dock na tabovima, a van njih sistemski rub. Lista s
  /// vlastitim `padding` to sama ne dobija.
  EdgeInsets withBottomInset(BuildContext context) => copyWith(bottom: bottom + MediaQuery.paddingOf(context).bottom);
}
