import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:torvin_core/torvin_core.dart';

/// Polje pretrage: pretraga kreće tek kad korisnik stane s kucanjem, da svako slovo ne bude novi zahtjev.
/// `onSearch` dobija tekst bez razmaka na krajevima, a prazan tekst znači "bez pretrage". Polje se provjerava tek
/// pri slanju forme, jer bi greška dok korisnik kuca bila lažna. Lupa je lijevo, a X desno briše tekst (1o, 1r).
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.label,
    required this.hint,
    required this.onSearch,
    this.controller,
    this.helper,
    this.validator,
    this.forceErrorText,
    this.suffix,
    this.onChanged,
  }) : plain = false;

  /// Pretraga liste (dizajn v3 §6): visina 48 na sivoj podlozi bez ivice i bez labele iznad polja.
  const SearchField.list({super.key, required this.hint, required this.onSearch, this.controller})
    : plain = true,
      label = 'Pretraga',
      helper = null,
      validator = null,
      forceErrorText = null,
      suffix = null,
      onChanged = null;

  final bool plain;

  final String label;
  final String hint;
  final ValueChanged<String> onSearch;

  /// Zadaje ga ekran koji pretragu briše (npr. "Ukloni filtere") ili čuva tekst dok je polje sakriveno.
  final TextEditingController? controller;
  final String? helper;
  final FormFieldValidator<String>? validator;
  final String? forceErrorText;

  /// Desno umjesto X za brisanje (npr. dugme za QR kod).
  final Widget? suffix;

  /// Odmah pri svakoj izmjeni, prije zakašnjenja (npr. brisanje stare greške).
  final ValueChanged<String>? onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> with SearchDebounce {
  @override
  TextEditingController? get givenController => widget.controller;

  @override
  void search(String text) => widget.onSearch(text);

  void _onChanged(String value) {
    widget.onChanged?.call(value);
    searchLater(value);
  }

  void _clear() {
    widget.onChanged?.call('');
    clearSearch();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.plain) {
      return _listField(context);
    }
    return TorvinTextField(
      controller: controller,
      label: widget.label,
      hint: widget.hint,
      helper: widget.helper,
      textInputAction: TextInputAction.search,
      inputFormatters: [LengthLimitingTextInputFormatter(SearchDebounce.maxLength)],
      autovalidateMode: AutovalidateMode.disabled,
      validator: widget.validator,
      forceErrorText: widget.forceErrorText,
      onChanged: _onChanged,
      prefix: const Icon(LucideIcons.search, size: AppConstants.iconSize),
      suffix: widget.suffix ?? (hasText ? _clearButton(context) : null),
    );
  }

  Widget _clearButton(BuildContext context) => IconButton(
    tooltip: 'Obriši pretragu',
    icon: Icon(LucideIcons.x, size: AppConstants.iconSize, color: Theme.of(context).colorScheme.onSurfaceVariant),
    onPressed: _clear,
  );

  Widget _listField(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppConstants.radiusControl),
      borderSide: BorderSide.none,
    );
    return Semantics(
      label: widget.label,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        inputFormatters: [LengthLimitingTextInputFormatter(SearchDebounce.maxLength)],
        onChanged: _onChanged,
        decoration: InputDecoration(
          hintText: widget.hint,
          fillColor: scheme.surfaceContainer,
          prefixIcon: const Padding(
            padding: EdgeInsets.only(left: AppConstants.searchIconStart, right: AppConstants.searchIconGap),
            child: Icon(LucideIcons.search, size: AppConstants.iconSize),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: hasText ? _clearButton(context) : null,
          border: border,
          enabledBorder: border,
          focusedBorder: border,
        ),
      ),
    );
  }
}
