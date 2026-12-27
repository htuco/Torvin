import 'package:flutter/widgets.dart';
import 'package:torvin_core/torvin_core.dart';

/// Ikona kategorije po nazivu iz šifarnika. Kategorije uređuje admin, pa nova ili preimenovana dobija oznaku.
IconData categoryIcon(String name) => switch (name) {
  'Hrana' => LucideIcons.utensils,
  'Prijevoz' => LucideIcons.bus,
  'Režije' => LucideIcons.zap,
  'Zabava' => LucideIcons.ticket,
  'Zdravlje' => LucideIcons.heartPulse,
  'Kupovina' => LucideIcons.shoppingBag,
  _ => LucideIcons.tag,
};
