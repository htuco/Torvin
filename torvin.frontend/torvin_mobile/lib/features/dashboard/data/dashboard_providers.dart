import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'dashboard_models.dart';
import 'dashboard_repository.dart';

final dashboardRepositoryProvider =
    Provider<DashboardRepository>((ref) => DashboardRepository(ref.watch(apiClientProvider)));

/// Početna prijavljenog korisnika. `autoDispose`, kao kartice: poslije odjave se odbaci. Osvježava je `refreshCards`.
final dashboardProvider = FutureProvider.autoDispose<DashboardResponse>(
  (ref) => ref.read(dashboardRepositoryProvider).get(),
  retry: noRetry,
);

/// Oko na Početnoj: sakriva ukupan balans i balanse kartica. Pamti se dok aplikacija radi, pa namjerno nije
/// `autoDispose` (ostaje i kad se Početna ponovo napravi).
class AmountsHidden extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final amountsHiddenProvider = NotifierProvider<AmountsHidden, bool>(AmountsHidden.new);
