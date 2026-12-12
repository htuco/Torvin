import 'package:intl/intl.dart';

/// Broj zapisa kao u dizajnu: tačka za hiljade, bez decimala (`3.482`, paginacija i brojači admina).
class CountFormatter {
  CountFormatter._();

  static final NumberFormat _number = NumberFormat('#,##0', 'en_US');

  // en_US daje 3,482, a kod nas je 3.482
  static String format(int value) => _number.format(value).replaceAll(',', '.');
}
