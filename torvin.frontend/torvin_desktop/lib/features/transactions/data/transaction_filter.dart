import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/period_query.dart';

/// Primijenjeni filteri transakcija. Isti objekat pravi upit za listu, zbir i PDF, pa izvještaj sadrži tačno prikazani
/// skup.
class TransactionFilter {
  const TransactionFilter({
    this.period,
    this.statusId,
    this.typeId,
    this.fts = '',
    this.amountFromCents,
    this.amountToCents,
  });

  final DateTimeRange? period;

  /// ID-evi iz šifarnika; `null` su svi statusi i svi tipovi.
  final int? statusId;
  final int? typeId;
  final String fts;
  final int? amountFromCents;
  final int? amountToCents;

  bool get isEmpty =>
      period == null &&
      statusId == null &&
      typeId == null &&
      fts.isEmpty &&
      amountFromCents == null &&
      amountToCents == null;

  TransactionFilter withoutPeriod() => _copy(period: null);

  TransactionFilter withoutStatus() => _copy(statusId: null);

  TransactionFilter withoutType() => _copy(typeId: null);

  TransactionFilter withoutSearch() => _copy(fts: '');

  TransactionFilter withoutAmountFrom() => _copy(amountFromCents: null);

  TransactionFilter withoutAmountTo() => _copy(amountToCents: null);

  static const Object _same = Object();

  /// `_same` znači "ostavi", jer je `null` ovdje vrijednost ("bez filtera").
  TransactionFilter _copy({
    Object? period = _same,
    Object? statusId = _same,
    Object? typeId = _same,
    String? fts,
    Object? amountFromCents = _same,
    Object? amountToCents = _same,
  }) => TransactionFilter(
    period: identical(period, _same) ? this.period : period as DateTimeRange?,
    statusId: identical(statusId, _same) ? this.statusId : statusId as int?,
    typeId: identical(typeId, _same) ? this.typeId : typeId as int?,
    fts: fts ?? this.fts,
    amountFromCents: identical(amountFromCents, _same) ? this.amountFromCents : amountFromCents as int?,
    amountToCents: identical(amountToCents, _same) ? this.amountToCents : amountToCents as int?,
  );

  /// Parametri za server.
  Map<String, Object?> get query {
    final from = amountFromCents;
    final to = amountToCents;
    return {
      ...periodQuery(period),
      'transactionStatusId': statusId,
      'transactionTypeId': typeId,
      'fts': fts.isEmpty ? null : fts,
      'amountFrom': from == null ? null : MoneyFormatter.fromCents(from),
      'amountTo': to == null ? null : MoneyFormatter.fromCents(to),
    };
  }
}
