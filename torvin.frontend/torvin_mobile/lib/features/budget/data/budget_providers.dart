import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../dashboard/data/dashboard_providers.dart';
import 'budget_repository.dart';
import 'budget_response.dart';

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) => BudgetRepository(ref.watch(apiClientProvider)));

/// Mjesec budžeta: godina i mjesec 1–12.
typedef BudgetMonth = ({int year, int month});

/// Budžeti jednog mjeseca. Argument je mjesec, pa svaki mjesec ima svoju listu.
class BudgetList extends PagedNotifier<BudgetResponse> {
  BudgetList(this.month);

  final BudgetMonth month;

  @override
  Future<PagedResult<BudgetResponse>> fetchPage(int page) =>
      ref.read(budgetRepositoryProvider).getPage(year: month.year, month: month.month, page: page);
}

final budgetListProvider = AsyncNotifierProvider.autoDispose.family<BudgetList, PagedList<BudgetResponse>, BudgetMonth>(
  BudgetList.new,
  retry: noRetry,
);

final budgetProvider = FutureProvider.autoDispose.family<BudgetResponse, int>(
  (ref, id) => ref.read(budgetRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Kategorije transakcija su šifarnik, pa mogu ostati u kešu i poslije odjave.
final transactionCategoriesProvider = FutureProvider<List<TransactionCategoryResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).transactionCategories(),
  retry: noRetry,
);

/// Poslije svake promjene budžeta ili kategorije transakcije: liste svih mjeseci, detalji i kartica "Budžet" na
/// Početnoj.
void refreshBudgets(WidgetRef ref) {
  ref.invalidate(budgetListProvider);
  ref.invalidate(budgetProvider);
  ref.invalidate(dashboardProvider);
}
