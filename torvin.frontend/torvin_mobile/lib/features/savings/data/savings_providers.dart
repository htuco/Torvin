import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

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

final savingsGoalProvider = FutureProvider.autoDispose.family<SavingsGoalResponse, int>(
  (ref, id) => ref.read(savingsRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Historija uplata i povlačenja jednog cilja.
class SavingsMovements extends PagedNotifier<SavingsMovementResponse> {
  SavingsMovements(this.goalId);

  final int goalId;

  @override
  Future<PagedResult<SavingsMovementResponse>> fetchPage(int page) =>
      ref.read(savingsRepositoryProvider).movements(goalId, page: page);
}

final savingsMovementsProvider =
    AsyncNotifierProvider.autoDispose.family<SavingsMovements, PagedList<SavingsMovementResponse>, int>(
      SavingsMovements.new,
      retry: noRetry,
    );

/// Poslije svake promjene cilja: liste (svi filteri), detalji, historija i kartica "Štednja" na Početnoj.
void refreshSavings(WidgetRef ref) {
  ref.invalidate(savingsGoalListProvider);
  ref.invalidate(savingsGoalProvider);
  ref.invalidate(savingsMovementsProvider);
  ref.invalidate(dashboardProvider);
}
