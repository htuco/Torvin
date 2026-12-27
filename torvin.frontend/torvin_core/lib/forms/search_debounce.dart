import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Ponašanje polja pretrage u obje aplikacije: pretraga kreće tek kad korisnik stane s kucanjem, da svako slovo ne
/// bude novi zahtjev, a brisanje ide odmah. Izgled polja je svoj u svakoj aplikaciji.
mixin SearchDebounce<T extends StatefulWidget> on State<T> {
  /// Koliko se čeka poslije zadnjeg slova.
  static const Duration delay = Duration(milliseconds: 300);

  /// Najduža pretraga, isto kao `MaxLength` na `BaseSearchObject.Fts`.
  static const int maxLength = 100;

  /// Zadaje ga ekran koji pretragu briše ("Ukloni filtere"), inače `null`.
  TextEditingController? get givenController;

  /// Tekst bez razmaka na krajevima; prazan znači "bez pretrage".
  void search(String text);

  late final TextEditingController controller = givenController ?? TextEditingController();
  Timer? _debounce;

  /// X se prikazuje dok polje ima tekst, i kad ga ekran sam obriše.
  bool hasText = false;

  @override
  void initState() {
    super.initState();
    hasText = controller.text.isNotEmpty;
    controller.addListener(_syncClear);
  }

  void _syncClear() {
    if (hasText != controller.text.isNotEmpty) {
      // Ekran je obrisao tekst, pa ni pretraga koja još čeka više ne važi. Brisanje tastaturom poslije ovoga zakaže novu
      if (hasText) {
        _debounce?.cancel();
      }
      setState(() => hasText = controller.text.isNotEmpty);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    controller.removeListener(_syncClear);
    if (givenController == null) {
      controller.dispose();
    }
    super.dispose();
  }

  void searchLater(String value) {
    _debounce?.cancel();
    _debounce = Timer(delay, () => search(value.trim()));
  }

  void clearSearch() {
    _debounce?.cancel();
    controller.clear();
    search('');
  }
}
