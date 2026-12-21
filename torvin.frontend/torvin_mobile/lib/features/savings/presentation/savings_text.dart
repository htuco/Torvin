import 'package:torvin_core/torvin_core.dart';

import '../data/savings_goal_response.dart';

/// Tekstovi napretka cilja, isti u listi, detaljima i na Početnoj.
extension SavingsGoalText on SavingsGoalResponse {
  String get amountText => MoneyFormatter.format(currentAmount, currency: currencyCode);

  String get targetText => MoneyFormatter.format(targetAmount, currency: currencyCode);

  /// "62 % od 2.000,00 BAM" (1b).
  String get progressText => '$percent % od $targetText';

  /// Rok riječima: "Još 160 dana, do 12.05.2027", "Rok sutra, …", "Rok je danas", "Rok … je prošao"; dostignut cilj i
  /// cilj bez roka nemaju rok.
  String? get deadlineText {
    final days = daysLeft;
    final date = deadline;
    if (isAchieved || days == null || date == null) {
      return null;
    }
    final when = DateFormatter.date(date);
    return switch (days) {
      < 0 => 'Rok $when je prošao',
      0 => 'Rok je danas',
      1 => 'Rok sutra, $when',
      _ => 'Još $days ${_days(days)}, do $when',
    };
  }

  /// "21 dan", ali "11 dana" i "22 dana".
  static String _days(int count) => count % 10 == 1 && count % 100 != 11 ? 'dan' : 'dana';
}
