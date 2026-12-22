import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';
import '../../../shared/filter_bar.dart';
import '../data/transaction_filter.dart';
import '../data/transaction_providers.dart';

/// Kartica filtera Transakcija (2g). Izmjene su nacrt dok administrator ne pritisne "Primijeni", jer iznos od–do prvo
/// prođe provjeru, a svaka primjena pored liste računa i zbir.
class TransactionFilterCard extends ConsumerStatefulWidget {
  const TransactionFilterCard({super.key});

  @override
  ConsumerState<TransactionFilterCard> createState() => _TransactionFilterCardState();
}

class _TransactionFilterCardState extends ConsumerState<TransactionFilterCard> {
  final _search = TextEditingController();
  final _amountFrom = TextEditingController();
  final _amountTo = TextEditingController();
  DateTimeRange? _period;
  int? _statusId;
  int? _typeId;
  String? _fromError;
  String? _toError;

  @override
  void initState() {
    super.initState();
    // Kartica se vrati poslije reda aktivnih filtera (2h), pa nastavlja od primijenjenih
    _show(ref.read(transactionViewProvider).filter);
  }

  @override
  void dispose() {
    _search.dispose();
    _amountFrom.dispose();
    _amountTo.dispose();
    super.dispose();
  }

  void _show(TransactionFilter filter) {
    String text(int? cents) => cents == null ? '' : MoneyFormatter.centsText(cents);

    _search.text = filter.fts;
    _amountFrom.text = text(filter.amountFromCents);
    _amountTo.text = text(filter.amountToCents);
    _period = filter.period;
    _statusId = filter.statusId;
    _typeId = filter.typeId;
    _fromError = null;
    _toError = null;
  }

  bool _validateAmounts() {
    setState(() {
      _fromError = Validators.amount(_amountFrom.text);
      _toError = Validators.combine([
        Validators.amount,
        Validators.amountAtLeast(() => MoneyFormatter.parseCents(_amountFrom.text), Validators.amountRangeMessage),
      ])(_amountTo.text);
    });
    return _fromError == null && _toError == null;
  }

  /// Greška nestaje čim se iznos ispravi, a nova se ne javlja usred kucanja.
  void _onAmountChanged() {
    if (_fromError != null || _toError != null) {
      _validateAmounts();
    }
  }

  void _apply() {
    if (!_validateAmounts()) {
      return;
    }
    _refreshHeader();

    ref
        .read(transactionViewProvider.notifier)
        .apply(
          TransactionFilter(
            period: _period,
            statusId: _statusId,
            typeId: _typeId,
            fts: _search.text.trim(),
            amountFromCents: MoneyFormatter.parseCents(_amountFrom.text),
            amountToCents: MoneyFormatter.parseCents(_amountTo.text),
          ),
        );
  }

  /// Broj u zaglavlju prati novu listu, a šifarnik koji nije učitan se čita ponovo.
  void _refreshHeader() {
    ref.invalidate(transactionCountProvider);
    if (ref.read(transactionStatusesProvider).hasError) {
      ref.invalidate(transactionStatusesProvider);
    }
    if (ref.read(transactionTypesProvider).hasError) {
      ref.invalidate(transactionTypesProvider);
    }
  }

  void _reset() {
    setState(() => _show(const TransactionFilter()));
    _refreshHeader();
    ref.read(transactionViewProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statuses = ref.watch(transactionStatusesProvider);
    final types = ref.watch(transactionTypesProvider);
    final referenceError = statuses.error ?? types.error;

    final search = _Labeled(
      label: 'Korisnik',
      child: FilterSearchField(
        controller: _search,
        hint: 'Ime ili referenca',
        iconSize: AppConstants.filterPeriodIconSize,
        // Tekst se čita iz polja tek na "Primijeni"
        onSearch: (_) {},
        onSubmitted: _apply,
      ),
    );
    final period = _Labeled(
      label: 'Period',
      child: FilterPeriodField(
        width: AppConstants.filterCardPeriodWidth,
        period: _period,
        onChanged: (period) => setState(() => _period = period),
      ),
    );
    final status = _Labeled(
      label: 'Status',
      child: _ReferenceDropdown(
        width: AppConstants.filterCardStatusWidth,
        value: _statusId,
        allLabel: 'Svi',
        items: [for (final item in statuses.value ?? const <TransactionStatusResponse>[]) (item.id, item.name)],
        onChanged: (id) => setState(() => _statusId = id),
      ),
    );
    final type = _Labeled(
      label: 'Tip',
      child: _ReferenceDropdown(
        width: AppConstants.filterCardTypeWidth,
        value: _typeId,
        allLabel: 'Svi tipovi',
        items: [for (final item in types.value ?? const <TransactionTypeResponse>[]) (item.id, item.name)],
        onChanged: (id) => setState(() => _typeId = id),
      ),
    );
    final amount = _Labeled(
      label: 'Iznos',
      child: Row(
        children: [
          Expanded(
            child: _AmountBox(
              controller: _amountFrom,
              hint: 'min',
              invalid: _fromError != null,
              onChanged: _onAmountChanged,
              onSubmitted: _apply,
            ),
          ),
          const SizedBox(width: AppConstants.filterLabelGap),
          Text('–', style: TextStyle(color: scheme.onSurfaceVariant)),
          const SizedBox(width: AppConstants.filterLabelGap),
          Expanded(
            child: _AmountBox(
              controller: _amountTo,
              hint: 'max',
              invalid: _toError != null,
              onChanged: _onAmountChanged,
              onSubmitted: _apply,
            ),
          ),
        ],
      ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(
          // Crno dugme iz 2g, da primarna ostane za "PDF izvještaj"
          style: FilledButton.styleFrom(
            backgroundColor: scheme.inverseSurface,
            foregroundColor: scheme.onInverseSurface,
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.adminActionPadding),
            overlayColor: Colors.transparent,
          ),
          onPressed: _apply,
          child: const Text('Primijeni'),
        ),
        const SizedBox(width: AppConstants.spacingSM),
        IconButton(
          tooltip: 'Poništi filtere',
          onPressed: _reset,
          style: IconButton.styleFrom(
            fixedSize: const Size.square(AppConstants.buttonHeightDesktop),
            minimumSize: const Size.square(AppConstants.buttonHeightDesktop),
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.radiusControl),
              side: BorderSide(color: scheme.outline),
            ),
          ),
          icon: Icon(LucideIcons.rotateCcw, size: AppConstants.iconSize, color: scheme.onSurface),
        ),
      ],
    );

    const gap = SizedBox(width: AppConstants.spacingRow);
    return PanelCard(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMD),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (constraints.maxWidth >= AppConstants.filterCardBreakpoint)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    period,
                    gap,
                    status,
                    gap,
                    type,
                    gap,
                    Expanded(child: search),
                    gap,
                    SizedBox(width: AppConstants.filterCardAmountWidth, child: amount),
                    gap,
                    actions,
                  ],
                )
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    period,
                    gap,
                    Expanded(child: search),
                  ],
                ),
                const SizedBox(height: AppConstants.spacingRow),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    status,
                    gap,
                    type,
                    gap,
                    Expanded(child: amount),
                    gap,
                    actions,
                  ],
                ),
              ],
              // Skup, da se ista greška oba polja ne ispiše dvaput
              for (final error in {?_fromError, ?_toError}) FieldNote(error: error),
              if (referenceError != null)
                FieldNote(
                  error:
                      'Statusi ili tipovi nisu učitani. ${ApiException.messageOf(referenceError)} '
                      'Za novi pokušaj pritisnite "Primijeni".',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Labela 12/16 iznad polja filtera (2g).
class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: AppConstants.filterLabelGap),
        child,
      ],
    );
  }
}

/// Izbor iz šifarnika: naziv je vidljiv, a vrijednost je ID. Dok se šifarnik učitava, ostaje samo "Svi".
class _ReferenceDropdown extends StatelessWidget {
  const _ReferenceDropdown({
    required this.width,
    required this.value,
    required this.allLabel,
    required this.items,
    required this.onChanged,
  });

  final double width;
  final int? value;
  final String allLabel;
  final List<(int, String)> items;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return FilterDropdown<int?>(
      width: width,
      value: items.any((item) => item.$1 == value) ? value : null,
      items: [
        DropdownMenuItem(child: Text(allLabel, maxLines: 1, overflow: TextOverflow.ellipsis)),
        for (final (id, name) in items)
          DropdownMenuItem(
            value: id,
            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Granica iznosa (2g): polje 40 bez labele. Poruka greške stoji ispod filtera, jer u polje od 77 ne stane.
class _AmountBox extends StatelessWidget {
  const _AmountBox({
    required this.controller,
    required this.hint,
    required this.invalid,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final bool invalid;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  static final _allowed = FilteringTextInputFormatter.allow(RegExp('[0-9.,]'));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inputs = theme.inputDecorationTheme;

    return TextField(
      controller: controller,
      inputFormatters: [_allowed],
      onChanged: (_) => onChanged(),
      onSubmitted: (_) => onSubmitted(),
      style: theme.textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingRow),
        enabledBorder: invalid ? inputs.errorBorder : null,
        focusedBorder: invalid ? inputs.focusedErrorBorder : null,
      ),
    );
  }
}
