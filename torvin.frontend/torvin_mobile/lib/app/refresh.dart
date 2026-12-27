import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../features/budget/data/budget_providers.dart';
import '../features/cards/data/card_providers.dart';
import '../features/money_requests/data/money_request_providers.dart';
import '../features/notifications/data/notification_providers.dart';
import '../features/reversals/data/reversal_providers.dart';
import '../features/savings/data/savings_providers.dart';
import '../features/standing_orders/data/standing_order_providers.dart';
import '../features/transactions/data/transaction_providers.dart';

/// Nova notifikacija znači da je Worker, administrator ili drugi korisnik promijenio moje podatke (izvršen nalog, primljena
/// uplata, dopuna, blokirana kartica), pa se otvoreni ekrani učitaju iznova bez ručnog osvježavanja.
///
/// Dok je otvorena forma, osvježavanje čeka da se ona zatvori: kartica koju je korisnik izabrao može u međuvremenu nestati
/// iz liste, pa bi forma ostala bez nje i izgubila unos. Server karticu ionako provjerava pri slanju.
class RefreshOnNotification extends ConsumerStatefulWidget {
  const RefreshOnNotification({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RefreshOnNotification> createState() => _RefreshOnNotificationState();
}

class _RefreshOnNotificationState extends ConsumerState<RefreshOnNotification> {
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    UnsavedInput.openForms.addListener(_formsChanged);
  }

  @override
  void dispose() {
    UnsavedInput.openForms.removeListener(_formsChanged);
    super.dispose();
  }

  void _formsChanged() {
    if (!_waiting || UnsavedInput.openForms.value > 0) {
      return;
    }
    _waiting = false;
    // Forma se upravo uklanja iz stabla, pa provideri smiju tek poslije toga
    Future.microtask(() {
      if (mounted) {
        _refresh();
      }
    });
  }

  void _refresh() {
    refreshCards(ref);
    ref.invalidate(cardProvider);
    ref.invalidate(cardMovementsProvider);
    ref.invalidate(transactionHistoryProvider);
    ref.invalidate(transactionProvider);
    ref.invalidate(reversalForTransactionProvider);
    refreshMoneyRequests(ref);
    refreshStandingOrders(ref);
    refreshSavings(ref);
    refreshBudgets(ref);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(newNotificationsProvider, (_, _) {
      if (UnsavedInput.openForms.value > 0) {
        _waiting = true;
      } else {
        _refresh();
      }
    });
    return widget.child;
  }
}
