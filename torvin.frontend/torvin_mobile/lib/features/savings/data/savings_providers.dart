import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../cards/data/card_providers.dart';
import '../../dashboard/data/dashboard_providers.dart';
import 'savings_goal_response.dart';
import 'savings_repository.dart';

final savingsRepositoryProvider = Provider<SavingsRepository>((ref) => SavingsRepository(ref.watch(apiClientProvider)));

/// Moji ciljevi, najnoviji prvi. Argument je filter: `false` aktivni, `true` dostignuti, `null` svi.
class SavingsGoalList extends PagedNotifier<SavingsGoalResponse> {
  SavingsGoalList(this.achieved);

  final bool? achieved;

  @override
  Future<PagedResult<SavingsGoalResponse>> fetchPage(int page) =>
      ref.read(savingsRepositoryProvider).getPage(page: page, achieved: achieved);
}

final savingsGoalListProvider =
    AsyncNotifierProvider.autoDispose.family<SavingsGoalList, PagedList<SavingsGoalResponse>, bool?>(
      SavingsGoalList.new,
      retry: noRetry,
    );

/// Svi ciljevi za sažetak na vrhu (do 100, koliko staje u jednu stranicu), ili `null` kad ih ima više.
final savingsSummaryProvider = FutureProvider.autoDispose<List<SavingsGoalResponse>?>((ref) async {
  final page = await ref.read(savingsRepositoryProvider).getPage(page: 1, pageSize: PagedResult.maxPageSize);
  return page.items.length == page.totalCount ? page.items : null;
}, retry: noRetry);

final savingsGoalProvider = FutureProvider.autoDispose.family<SavingsGoalResponse, int>(
  (ref, id) => ref.read(savingsRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Cilj i filter njegove historije; `type: null` daje i uplate i povlačenja.
typedef SavingsMovementsKey = ({int goalId, SavingsMovementType? type});

/// Historija uplata i povlačenja jednog cilja.
class SavingsMovements extends PagedNotifier<SavingsMovementResponse> {
  SavingsMovements(this.key);

  final SavingsMovementsKey key;

  @override
  Future<PagedResult<SavingsMovementResponse>> fetchPage(int page) =>
      ref.read(savingsRepositoryProvider).movements(key.goalId, page: page, type: key.type);
}

final savingsMovementsProvider =
    AsyncNotifierProvider.autoDispose.family<SavingsMovements, PagedList<SavingsMovementResponse>, SavingsMovementsKey>(
      SavingsMovements.new,
      retry: noRetry,
    );

/// Poslije svake promjene cilja: liste (svi filteri), detalji, historija, kartica "Štednja" na Početnoj i historija
/// kartica, u kojoj stoji naziv cilja.
void refreshSavings(WidgetRef ref) {
  ref.invalidate(savingsGoalListProvider);
  ref.invalidate(savingsSummaryProvider);
  ref.invalidate(savingsGoalProvider);
  ref.invalidate(savingsMovementsProvider);
  ref.invalidate(dashboardProvider);
  ref.invalidate(cardMovementsProvider);
}
