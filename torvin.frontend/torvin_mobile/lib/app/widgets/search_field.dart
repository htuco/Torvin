import 'dart:async';

import 'package:flutter/material.dart';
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

  /// Koliko se čeka poslije zadnjeg slova.
  static const Duration delay = Duration(milliseconds: 300);

  /// Najduža pretraga, isto kao `MaxLength` na `BaseSearchObject.Fts`.
  static const int maxLength = 100;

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

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController();
  Timer? _debounce;

  /// X se prikazuje dok polje ima tekst, i kad ga ekran sam obriše (npr. "Ukloni filtere").
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_syncClear);
  }

  void _syncClear() {
    // Ekran je obrisao tekst, pa ni pretraga koja još čeka više ne važi. Brisanje tastaturom poslije ovoga zakaže novu
    if (_controller.text.isEmpty) {
      _debounce?.cancel();
    }
    if (_hasText != _controller.text.isNotEmpty) {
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
    widget.onChanged?.call(value);
    _debounce?.cancel();
    _debounce = Timer(SearchField.delay, () => widget.onSearch(value.trim()));
  }

  /// Brisanje je odmah, bez zakašnjenja, jer korisnik ne kuca.
  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    widget.onChanged?.call('');
    widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.plain) {
      return _listField(context);
    }
    return TorvinTextField(
      controller: _controller,
      label: widget.label,
      hint: widget.hint,
      helper: widget.helper,
      textInputAction: TextInputAction.search,
      inputFormatters: [LengthLimitingTextInputFormatter(SearchField.maxLength)],
      autovalidateMode: AutovalidateMode.disabled,
      validator: widget.validator,
      forceErrorText: widget.forceErrorText,
      onChanged: _onChanged,
      prefix: const Icon(LucideIcons.search, size: AppConstants.iconSize),
      suffix: widget.suffix ?? (_hasText ? _clearButton(context) : null),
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
        controller: _controller,
        textInputAction: TextInputAction.search,
        inputFormatters: [LengthLimitingTextInputFormatter(SearchField.maxLength)],
        onChanged: _onChanged,
        decoration: InputDecoration(
          hintText: widget.hint,
          fillColor: scheme.surfaceContainer,
          prefixIcon: const Padding(
            padding: EdgeInsets.only(left: AppConstants.searchIconStart, right: AppConstants.searchIconGap),
            child: Icon(LucideIcons.search, size: AppConstants.iconSize),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: _hasText ? _clearButton(context) : null,
          border: border,
          enabledBorder: border,
          focusedBorder: border,
        ),
      ),
    );
  }
}
