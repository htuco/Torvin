import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Standard filtera za sve liste (dizajn v3 §6). Redoslijed je uvijek pretraga, segmenti, čipovi, sažetak, a dio koji
/// lista ne treba se izostavlja.

/// Imenica uz broj: "1 transakcija", "3 transakcije", "5 transakcija" (i 11–14).
String countText(int count, String one, String few, String many) {
  final lastTwo = count % 100;
  final last = count % 10;
  if (last == 1 && lastTwo != 11) {
    return '$count $one';
  }
  return '$count ${last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14) ? few : many}';
}

/// Segmenti za 2–4 međusobno isključive opcije, preko cijele širine.
class TorvinSegmented<T> extends StatelessWidget {
  const TorvinSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
  });

  final List<(String label, T value)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  /// Nula unutar sadržaja koji već ima bočni razmak ekrana (historija na detaljima).
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: padding,
      child: Container(
        padding: const EdgeInsets.all(AppConstants.segmentInset),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        ),
        child: Row(
          spacing: AppConstants.segmentGap,
          children: [
            for (final (label, value) in options)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: value == selected,
                  child: GestureDetector(
                    onTap: value == selected ? null : () => onSelected(value),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: AppConstants.segmentHeight,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value == selected ? scheme.surfaceContainerLowest : null,
                        borderRadius: BorderRadius.circular(AppConstants.segmentRadius),
                        boxShadow: value == selected ? const [AppConstants.segmentShadow] : null,
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: value == selected ? FontWeight.w600 : FontWeight.w500,
                          color: value == selected ? scheme.onSurface : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Red čipova preko cijele širine ekrana, koji se skrola vodoravno.
class TorvinFilterRow extends StatelessWidget {
  const TorvinFilterRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
      child: Row(spacing: AppConstants.spacingSM, children: children),
    );
  }
}

/// Dugme "Filteri", uvijek prvo u redu: otvara sheet sa svim filterima, a bedž broji uključene.
class TorvinFilterButton extends StatelessWidget {
  const TorvinFilterButton({super.key, required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.inverseSurface,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        hoverColor: Colors.transparent,
        child: Container(
          height: AppConstants.filterChipHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.filterChipStart),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppConstants.chipGap,
            children: [
              Icon(LucideIcons.slidersVertical, size: AppConstants.filterIconSize, color: scheme.onInverseSurface),
              Text(
                'Filteri',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onInverseSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (count > 0)
                Container(
                  constraints: const BoxConstraints(minWidth: AppConstants.filterBadgeSize),
                  height: AppConstants.filterBadgeSize,
                  padding: const EdgeInsets.symmetric(horizontal: AppConstants.tabBadgePadding),
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      '$count',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Čip jednog filtera. Prazan ima naziv i strelicu i otvara sheet tog filtera. Uključen ([value]) prikazuje izabranu
/// vrijednost i X, koji briše filter bez otvaranja.
class TorvinFilterChip extends StatelessWidget {
  const TorvinFilterChip({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onPressed,
    required this.onClear,
    this.clearTooltip,
  });

  final String label;
  final String? value;

  /// Naziv filtera u "Ukloni filter …", kad se razlikuje od natpisa praznog čipa.
  final String? clearTooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final value = this.value;
    final active = value != null;
    final foreground = active ? scheme.onPrimaryContainer : scheme.onSurface;

    return Material(
      color: active ? scheme.primaryContainer : scheme.surfaceContainerLowest,
      shape: StadiumBorder(side: BorderSide(color: active ? context.torvinColors.errorBorder : scheme.outline)),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: Container(
          height: AppConstants.filterChipHeight,
          padding: EdgeInsets.only(
            left: AppConstants.filterChipStart,
            right: active ? 0 : AppConstants.filterChipEnd,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppConstants.chipGap,
            children: [
              Icon(icon, size: AppConstants.filterIconSize, color: active ? foreground : context.torvinColors.neutralChip),
              Text(
                value ?? label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: foreground,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              if (active)
                Tooltip(
                  message: 'Ukloni filter ${clearTooltip ?? label}',
                  child: InkResponse(
                    onTap: onClear,
                    // Dodiruje se cijeli desni dio čipa, a ne samo krug 22, koji je premali za prst
                    child: Container(
                      height: AppConstants.filterChipHeight,
                      padding: const EdgeInsets.only(right: AppConstants.filterClearInset),
                      alignment: Alignment.center,
                      child: Container(
                        width: AppConstants.filterClearSize,
                        height: AppConstants.filterClearSize,
                        decoration: BoxDecoration(color: context.torvinColors.filterClear, shape: BoxShape.circle),
                        child: Icon(LucideIcons.x, size: AppConstants.filterClearIconSize, color: foreground),
                      ),
                    ),
                  ),
                )
              else
                Icon(
                  LucideIcons.chevronDown,
                  size: AppConstants.filterIconSize,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Koliko je stavki nađeno i "Očisti filtere". Prikazuje se samo kad je bar jedan filter uključen.
class TorvinFilterSummary extends StatelessWidget {
  const TorvinFilterSummary({super.key, required this.text, required this.onClear});

  final String text;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppConstants.spacingLG, AppConstants.spacingMD, AppConstants.spacingLG, 0),
      child: Row(
        children: [
          Expanded(child: Text(text, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
          TextButton(
            onPressed: onClear,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              textStyle: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            child: const Text('Očisti filtere'),
          ),
        ],
      ),
    );
  }
}

/// Otvara sheet filtera. Vraća novu vrijednost na "Primijeni", [cleared] na "Očisti", a `null` kad korisnik zatvori.
Future<T?> showFilterSheet<T>(
  BuildContext context, {
  required String title,
  required T initial,
  required T cleared,
  required Widget Function(BuildContext context, T value, ValueChanged<T> onChanged) builder,
}) => showTorvinSheet<T>(
  context,
  builder: (_) => _TorvinFilterSheet<T>(title: title, initial: initial, cleared: cleared, builder: builder),
);

class _TorvinFilterSheet<T> extends StatefulWidget {
  const _TorvinFilterSheet({required this.title, required this.initial, required this.cleared, required this.builder});

  final String title;
  final T initial;
  final T cleared;
  final Widget Function(BuildContext context, T value, ValueChanged<T> onChanged) builder;

  @override
  State<_TorvinFilterSheet<T>> createState() => _TorvinFilterSheetState<T>();
}

class _TorvinFilterSheetState<T> extends State<_TorvinFilterSheet<T>> {
  final _formKey = GlobalKey<FormState>();
  late T _value = widget.initial;

  void _apply() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: AppConstants.sheetTitleSize,
                    height: AppConstants.sheetTitleLineHeight / AppConstants.sheetTitleSize,
                  ),
                ),
              ),
              TorvinCloseButton(onPressed: () => Navigator.of(context).pop()),
            ],
          ),
          const SizedBox(height: AppConstants.filterSheetGap),
          widget.builder(context, _value, (value) => setState(() => _value = value)),
          const SizedBox(height: AppConstants.filterSheetGap),
          Row(
            spacing: AppConstants.spacingRow,
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(widget.cleared),
                  child: const Text('Očisti'),
                ),
              ),
              Expanded(child: FilledButton(onPressed: _apply, child: const Text('Primijeni'))),
            ],
          ),
        ],
      ),
    );
  }
}

/// Brzi izbori u sheetu (status, valuta, period): jedna odabrana pilula s kvačicom.
class FilterPills<V> extends StatelessWidget {
  const FilterPills({super.key, this.title, required this.options, required this.selected, required this.onSelected});

  /// Naslov grupe, kad sheet ima više filtera.
  final String? title;
  final List<(String label, V value)> options;
  final V selected;
  final ValueChanged<V> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = this.title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          Text(title, style: FieldNote.labelStyle(theme)),
          const SizedBox(height: AppConstants.spacingSM),
        ],
        Wrap(
          spacing: AppConstants.spacingSM,
          runSpacing: AppConstants.spacingSM,
          children: [
            for (final (label, value) in options)
              Semantics(
                button: true,
                selected: value == selected,
                child: Material(
                  color: value == selected ? scheme.primaryContainer : scheme.surfaceContainerLowest,
                  shape: StadiumBorder(side: BorderSide(color: value == selected ? scheme.primary : scheme.outline)),
                  child: InkWell(
                    onTap: () => onSelected(value),
                    customBorder: const StadiumBorder(),
                    child: Container(
                      height: AppConstants.filterPillHeight,
                      padding: const EdgeInsets.symmetric(horizontal: AppConstants.filterChipPadding),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppConstants.chipGap,
                        children: [
                          if (value == selected)
                            Icon(
                              LucideIcons.check,
                              size: AppConstants.fieldNoteIconSize,
                              color: scheme.onPrimaryContainer,
                            ),
                          Text(
                            label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: value == selected ? scheme.onPrimaryContainer : scheme.onSurface,
                              fontWeight: value == selected ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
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
