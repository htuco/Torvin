import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:torvin_core/torvin_core.dart';

/// Red filtera na vrhu kartice tabele (2d): padding 16, filteri 12 jedan od drugog. Pretraga se širi
/// (`Expanded`), a padajuće liste i period imaju svoju širinu.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppConstants.spacingMD),
      child: Row(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(width: AppConstants.spacingRow),
            child,
          ],
        ],
      ),
    );
  }
}

/// Tekst filtera (14/400 placeholder, 14/500 izbor) i padding 12 unutar polja visine 40, kao u 2d.
const EdgeInsets _filterPadding = EdgeInsets.symmetric(horizontal: AppConstants.spacingRow);

/// Ikona lijevo u polju filtera: 12 od ivice i 8 od teksta, bez Materialovog kvadrata 48. Material 3 sam dodaje 4
/// između ikone i teksta (`prefixToInputGap`), pa je desno samo 4, kao u `TorvinTextField`.
Widget _leadingIcon(IconData icon, double size) => Padding(
      padding: const EdgeInsets.only(left: AppConstants.spacingRow, right: AppConstants.spacingXS),
      child: Icon(icon, size: size),
    );

/// X za brisanje u polju filtera: 14, 12 od desne ivice (2e).
Widget _clearButton(BuildContext context, {required String tooltip, required VoidCallback onPressed}) => Padding(
      padding: const EdgeInsets.only(right: AppConstants.spacingRow),
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(
          LucideIcons.x,
          size: AppConstants.filterTrailingIconSize,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        onPressed: onPressed,
      ),
    );

/// Pretraga tabele bez labele (2d): lupa lijevo, X desno briše tekst, a server se pita tek kad korisnik stane s
/// kucanjem. `onSearch` dobija tekst bez razmaka na krajevima, a prazan tekst znači "bez pretrage".
class FilterSearchField extends StatefulWidget {
  const FilterSearchField({
    super.key,
    required this.hint,
    required this.onSearch,
    this.controller,
    this.onSubmitted,
    this.iconSize = AppConstants.iconSize,
  });

  /// Koliko se čeka poslije zadnjeg slova.
  static const Duration delay = Duration(milliseconds: 300);

  /// Najduža pretraga, isto kao `MaxLength` na `BaseSearchObject.Fts`.
  static const int maxLength = 100;

  final String hint;
  final ValueChanged<String> onSearch;

  /// Zadaje ga ekran koji pretragu briše ("Ukloni filtere").
  final TextEditingController? controller;

  /// Enter u polju, za ekran koji filtere šalje dugmetom "Primijeni" (2g).
  final VoidCallback? onSubmitted;

  /// Lupa je 18 (2d), a u kartici filtera transakcija 16 (2g).
  final double iconSize;

  @override
  State<FilterSearchField> createState() => _FilterSearchFieldState();
}

class _FilterSearchFieldState extends State<FilterSearchField> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController();
  Timer? _debounce;

  /// X se prikazuje dok polje ima tekst, i kad ga ekran sam obriše.
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_syncClear);
  }

  void _syncClear() {
    if (_hasText != _controller.text.isNotEmpty) {
      // Ekran je obrisao tekst ("Ukloni filtere"), pa ni pretraga koja još čeka više ne važi
      if (_hasText) {
        _debounce?.cancel();
      }
      setState(() => _hasText = _controller.text.isNotEmpty);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_syncClear);
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(FilterSearchField.delay, () => widget.onSearch(value.trim()));
  }

  /// Brisanje je odmah, bez zakašnjenja, jer korisnik ne kuca.
  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return TextField(
      controller: _controller,
      onChanged: _onChanged,
      onSubmitted: (_) => widget.onSubmitted?.call(),
      textInputAction: TextInputAction.search,
      inputFormatters: [LengthLimitingTextInputFormatter(FilterSearchField.maxLength)],
      style: theme.textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: theme.textTheme.bodyMedium?.copyWith(color: muted),
        contentPadding: _filterPadding,
        prefixIcon: _leadingIcon(LucideIcons.search, widget.iconSize),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: _hasText ? _clearButton(context, tooltip: 'Obriši pretragu', onPressed: _clear) : null,
        suffixIconConstraints: const BoxConstraints(),
      ),
    );
  }
}

/// Padajuća lista filtera (2d "Svi statusi"): polje 40 fiksne širine, izbor 14/500 i strelica desno. Prva stavka je
/// obično "Svi …" s vrijednošću `null`, pa je `T` tada nullable tip.
class FilterDropdown<T> extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.width,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final double width;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      width: width,
      child: InputDecorator(
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(contentPadding: _filterPadding).applyDefaults(theme.inputDecorationTheme),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            items: items,
            isExpanded: true,
            isDense: true,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            icon: Icon(
              LucideIcons.chevronDown,
              size: AppConstants.filterTrailingIconSize,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            dropdownColor: theme.colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppConstants.radiusControl),
            onChanged: (value) => onChanged(value as T),
          ),
        ),
      ),
    );
  }
}

/// Period filtera: polje 40 s kalendarom, odabran period "dd.MM.yyyy – dd.MM.yyyy" ili "Svi datumi". Klik otvara
/// kalendar perioda, a X briše odabran period.
class FilterPeriodField extends StatelessWidget {
  const FilterPeriodField({super.key, required this.width, required this.period, required this.onChanged});

  /// Najraniji dan u kalendaru, kao na historiji transakcija mobilne.
  static final DateTime firstDay = DateTime(2020);

  static const String emptyLabel = 'Svi datumi';

  final double width;
  final DateTimeRange? period;
  final ValueChanged<DateTimeRange?> onChanged;

  Future<void> _choose(BuildContext context) async {
    final chosen = await showDateRangePicker(
      context: context,
      firstDate: firstDay,
      lastDate: DateTime.now(),
      initialDateRange: period,
      // Ručni unos datuma otvara mali dijalog s providnom pozadinom, pa je izbor samo kalendarom
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (chosen != null) {
      onChanged(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final period = this.period;

    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        onTap: () => _choose(context),
        child: InputDecorator(
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            contentPadding: _filterPadding,
            prefixIcon: _leadingIcon(LucideIcons.calendar, AppConstants.filterPeriodIconSize),
            prefixIconConstraints: const BoxConstraints(),
            suffixIcon: period == null
                ? null
                : _clearButton(context, tooltip: 'Obriši period', onPressed: () => onChanged(null)),
            suffixIconConstraints: const BoxConstraints(),
          ).applyDefaults(theme.inputDecorationTheme),
          child: Text(
            period == null
                ? emptyLabel
                : '${DateFormatter.date(period.start)} – ${DateFormatter.date(period.end)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            // Odabrani datumi su 14/400 kao u 2g, a "Svi datumi" 14/500 kao "Svi statusi"
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: period == null ? FontWeight.w500 : FontWeight.w400),
          ),
        ),
      ),
    );
  }
}
