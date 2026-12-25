import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/amount_field.dart';
import '../../../app/widgets/filters.dart';
import '../../cards/data/card_providers.dart';
import '../data/transaction_providers.dart';

/// Dio sheeta filtera historije. Čip otvara jedan, a dugme "Filteri" sve.
enum TransactionFilterSection { period, card, amount }

/// Najraniji dan koji nudi izbor perioda.
final DateTime firstTransactionDay = DateTime(2020);

/// Brzi izbor perioda, računat od [today].
List<(String label, DateTimeRange range)> periodPresets(DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  DateTimeRange from(DateTime start, [DateTime? end]) => DateTimeRange(start: start, end: end ?? day);
  return [
    ('Danas', from(day)),
    ('7 dana', from(DateTime(day.year, day.month, day.day - 6))),
    ('30 dana', from(DateTime(day.year, day.month, day.day - 29))),
    ('Ovaj mjesec', from(DateTime(day.year, day.month))),
    // Dan 0 je zadnji dan prethodnog mjeseca
    ('Prošli mjesec', from(DateTime(day.year, day.month - 1), DateTime(day.year, day.month, 0))),
  ];
}

/// Vrijednost čipa: "Decembar 2026" za cijeli mjesec (tekući do danas), inače "01.12.2026 – 10.12.2026".
String periodLabel(DateTimeRange period, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final start = period.start;
  final end = period.end;
  final sameMonth = start.year == end.year && start.month == end.month;
  final lastDay = DateTime(start.year, start.month + 1, 0).day;
  final wholeMonth = start.day == 1 && (end.day == lastDay || DateUtils.isSameDay(end, now));
  return sameMonth && wholeMonth
      ? DateFormatter.monthYear(start.year, start.month)
      : '${DateFormatter.date(start)} – ${DateFormatter.date(end)}';
}

/// Vrijednost čipa iznosa, a `null` kad filter nije izabran.
String? amountLabel(int? from, int? to) {
  const text = MoneyFormatter.centsText;
  return switch ((from, to)) {
    (final from?, final to?) => '${text(from)} – ${text(to)}',
    (final from?, null) => 'od ${text(from)}',
    (null, final to?) => 'do ${text(to)}',
    _ => null,
  };
}

/// Sheet filtera historije. Vraća novi filter na "Primijeni" i "Očisti", a `null` kad korisnik zatvori.
Future<TransactionFilter?> showTransactionFilterSheet(
  BuildContext context, {
  required TransactionFilter initial,
  required Set<TransactionFilterSection> sections,
}) {
  var cleared = initial;
  if (sections.contains(TransactionFilterSection.period)) {
    cleared = cleared.withPeriod(null);
  }
  if (sections.contains(TransactionFilterSection.card)) {
    cleared = cleared.withCard(null);
  }
  if (sections.contains(TransactionFilterSection.amount)) {
    cleared = cleared.withAmount(null, null);
  }

  return showFilterSheet<TransactionFilter>(
    context,
    title: sections.length > 1
        ? 'Filteri'
        : switch (sections.single) {
            TransactionFilterSection.period => 'Period',
            TransactionFilterSection.card => 'Kartica',
            TransactionFilterSection.amount => 'Iznos',
          },
    initial: initial,
    cleared: cleared,
    builder: (_, filter, change) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppConstants.filterSheetGap,
      children: [
        if (sections.contains(TransactionFilterSection.period)) _PeriodSection(filter: filter, onChanged: change),
        if (sections.contains(TransactionFilterSection.card))
          _CardSection(filter: filter, onChanged: change, titled: sections.length > 1),
        if (sections.contains(TransactionFilterSection.amount)) _AmountSection(filter: filter, onChanged: change),
      ],
    ),
  );
}

class _PeriodSection extends StatelessWidget {
  const _PeriodSection({required this.filter, required this.onChanged});

  final TransactionFilter filter;
  final ValueChanged<TransactionFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final period = filter.period;

    final presets = periodPresets(today);
    // "Prilagođeno" je izabrano kad raspon nije nijedan od gotovih, a dodir otvara kalendar za početak
    final custom = period != null && presets.every((preset) => preset.$2 != period);

    Future<void> pickStart() async {
      final start = await showDatePicker(
        context: context,
        firstDate: firstTransactionDay,
        lastDate: today,
        initialDate: period?.start ?? today,
        initialEntryMode: DatePickerEntryMode.calendarOnly,
        barrierColor: Colors.transparent,
        builder: (_, child) => DialogBackdrop(child: child!),
      );
      if (start != null) {
        onChanged(filter.withPeriod(DateTimeRange(start: start, end: today)));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppConstants.filterSheetGap,
      children: [
        FilterPills<String>(
          options: [for (final (label, _) in presets) (label, label), ('Prilagođeno', 'Prilagođeno')],
          selected: custom ? 'Prilagođeno' : presets.where((preset) => preset.$2 == period).firstOrNull?.$1 ?? '',
          onSelected: (label) => label == 'Prilagođeno'
              ? pickStart()
              : onChanged(filter.withPeriod(presets.firstWhere((preset) => preset.$1 == label).$2)),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppConstants.spacingRow,
          children: [
            Expanded(
              child: DateField(
                // Novi ključ, da polje pokaže datum iz brzog izbora
                key: ValueKey(('from', period?.start)),
                label: 'Od',
                openAt: today,
                firstDate: firstTransactionDay,
                lastDate: today,
                initialValue: period?.start,
                // Kraj koji nije izabran je danas, a kad je početak poslije kraja, kraj ga prati
                onChanged: (start) => onChanged(
                  filter.withPeriod(
                    start == null
                        ? null
                        : DateTimeRange(
                            start: start,
                            end: period == null || period.end.isBefore(start) ? today : period.end,
                          ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: DateField(
                key: ValueKey(('to', period?.end)),
                label: 'Do',
                openAt: today,
                firstDate: period?.start ?? firstTransactionDay,
                lastDate: today,
                initialValue: period?.end,
                onChanged: (end) => onChanged(
                  filter.withPeriod(
                    end == null ? null : DateTimeRange(start: period?.start ?? firstTransactionDay, end: end),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CardSection extends ConsumerWidget {
  const _CardSection({required this.filter, required this.onChanged, required this.titled});

  /// Naslov grupe treba samo kad sheet ima više grupa.
  final bool titled;
  final TransactionFilter filter;
  final ValueChanged<TransactionFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(cardListProvider(noCardFilter)).value?.items ?? const <CardResponse>[];
    return FilterPills<int?>(
      title: titled ? 'Kartica' : null,
      options: [('Sve kartice', null), for (final card in cards) (card.label, card.id)],
      selected: filter.cardId,
      onSelected: (id) => onChanged(filter.withCard(id)),
    );
  }
}

class _AmountSection extends StatefulWidget {
  const _AmountSection({required this.filter, required this.onChanged});

  final TransactionFilter filter;
  final ValueChanged<TransactionFilter> onChanged;

  @override
  State<_AmountSection> createState() => _AmountSectionState();
}

class _AmountSectionState extends State<_AmountSection> {
  late final _from = TextEditingController(text: _text(widget.filter.amountFromCents));
  late final _to = TextEditingController(text: _text(widget.filter.amountToCents));

  static String _text(int? cents) => cents == null ? '' : MoneyFormatter.centsText(cents);

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _changed(String _) => widget.onChanged(
    widget.filter.withAmount(MoneyFormatter.parseCents(_from.text), MoneyFormatter.parseCents(_to.text)),
  );

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppConstants.spacingRow,
      children: [
        Expanded(
          child: AmountField(
            controller: _from,
            label: 'Iznos od',
            hint: 'npr. 50,00',
            validator: Validators.amount,
            onChanged: _changed,
          ),
        ),
        Expanded(
          child: AmountField(
            controller: _to,
            label: 'Iznos do',
            hint: 'npr. 200,00',
            validator: Validators.combine([
              Validators.amount,
              Validators.amountAtLeast(() => MoneyFormatter.parseCents(_from.text), Validators.amountRangeMessage),
            ]),
            onChanged: _changed,
          ),
        ),
      ],
    );
  }
}
