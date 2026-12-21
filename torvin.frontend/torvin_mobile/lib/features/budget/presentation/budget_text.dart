import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../data/budget_response.dart';

/// Stanje budžeta riječju i bojom, isto u listi i na Početnoj (1b: "Blizu limita" s tačkom u boji upozorenja).
extension BudgetStateText on BudgetState {
  String get label => switch (this) {
    BudgetState.ok => 'U okviru limita',
    BudgetState.near => 'Blizu limita',
    BudgetState.over => 'Prekoračen limit',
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

/// "82 % od 500,00 BAM".
String budgetProgressText(int percent, double limit, String currencyCode) =>
    '$percent % od ${MoneyFormatter.format(limit, currency: currencyCode)}';
