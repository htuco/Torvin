import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:torvin_core/torvin_core.dart';

/// Period filtera za API. Period je po lokalnim danima, a kraj je isključiv na serveru, pa se šalje početak dana
/// poslije zadnjeg.
Map<String, Object?> periodQuery(DateTimeRange? period) => {
  if (period != null) ...{
    'dateFrom': DateFormatter.dayStartUtc(period.start),
    'dateTo': DateFormatter.dayStartUtc(DateTime(period.end.year, period.end.month, period.end.day + 1)),
  },
};
