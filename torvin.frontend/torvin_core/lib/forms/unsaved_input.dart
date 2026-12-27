import 'package:material_ui/material_ui.dart';

import '../widgets/torvin_dialog.dart';
import 'api_form_state.dart';

/// Forma koja pita prije izlaska kad unos nije sačuvan. Nazad, X i klik van dijaloga zovu `maybePop`, pa svi dođu
/// ovdje, a snimanje zatvara formu s `pop` i ne pita ništa.
mixin UnsavedInput<T extends StatefulWidget> on ApiFormState<T> {
  /// Broj otvorenih formi. Dok ih ima, podaci od kojih je forma napravljena se ne smiju zamijeniti ispod nje.
  static final ValueNotifier<int> openForms = ValueNotifier(0);

  /// Forma koja ne zavisi od tih podataka (lični podaci na profilu) ne zadržava osvježavanje ostalih ekrana.
  bool get holdsRefresh => true;

  Object? _initialInput;

  @override
  void initState() {
    super.initState();
    if (holdsRefresh) {
      openForms.value++;
    }
  }

  @override
  void dispose() {
    if (holdsRefresh) {
      openForms.value--;
    }
    super.dispose();
  }

  /// Sve što korisnik može promijeniti, kao record vrijednosti koje se porede.
  Object get input;

  /// Dok zahtjev traje forma ostaje otvorena, da se ishod ne izgubi.
  bool get exitBlocked => busy;

  /// Poslije snimanja forme koja ostaje otvorena.
  void inputSaved() => _initialInput = input;

  bool get _changed => input != _initialInput;

  /// Poslije svake izmjene polja `canPop` mora biti svjež, jer ga gest povlačenja s ivice čita unaprijed.
  @override
  void clearServerError(String field) {
    super.clearServerError(field);
    setState(() {});
  }

  /// Obavija sadržaj forme. Početni unos je onaj iz prvog crtanja, poslije `initState`.
  Widget guardInput(Widget child) {
    _initialInput ??= input;
    return PopScope<Object?>(canPop: !_changed && !exitBlocked, onPopInvokedWithResult: _onPop, child: child);
  }

  Future<void> _onPop(bool didPop, Object? _) async {
    if (didPop || exitBlocked) {
      return;
    }
    final discard = await showConfirmDialog(
      context,
      title: 'Odbaciti izmjene?',
      message: 'Uneseni podaci nisu sačuvani.',
      confirmLabel: 'Odbaci',
      destructive: true,
    );
    if (discard && mounted) {
      Navigator.of(context).pop();
    }
  }
}
