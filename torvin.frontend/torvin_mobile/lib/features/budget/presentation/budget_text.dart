import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../data/budget_response.dart';

/// Stanje budžeta riječju i bojom, isto u listi i na Početnoj (1b: "Blizu limita" s tačkom u boji upozorenja).
extension BudgetStateText on BudgetState {
  String get label => switch (this) {
    BudgetState.ok => 'U okviru limita',
    BudgetState.near => 'Blizu limita',
    BudgetState.over => 'Preko limita',
  };

  StatusTone get tone => switch (this) {
    BudgetState.ok => StatusTone.success,
    BudgetState.near => StatusTone.warning,
    BudgetState.over => StatusTone.error,
  };

  /// Punjenje trake napretka: tačka tona stanja (1b: `#2E9E5B`, `#D69200`).
  Color barColor(BuildContext context) {
    final colors = context.torvinColors;
    return switch (this) {
      BudgetState.ok => colors.successDot,
      BudgetState.near => colors.warningDot,
      BudgetState.over => colors.errorDot,
    };
  }
}
