import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_dashboard_repository.dart';
import 'admin_dashboard_response.dart';

final adminDashboardRepositoryProvider = Provider<AdminDashboardRepository>(
  (ref) => AdminDashboardRepository(ref.watch(apiClientProvider)),
);

/// Period na prekidaču. Podrazumijevano je 30 dana, kao u 2a.
class DashboardRangeNotifier extends Notifier<AdminDashboardRange> {
  @override
  AdminDashboardRange build() => AdminDashboardRange.last30Days;

  void select(AdminDashboardRange range) => state = range;
}

final dashboardRangeProvider = NotifierProvider.autoDispose<DashboardRangeNotifier, AdminDashboardRange>(
  DashboardRangeNotifier.new,
);

/// Dashboard za izabrani period i lokalno vrijeme kad je učitan ("podaci osvježeni u 14:30").
typedef DashboardData = ({AdminDashboardResponse data, DateTime loadedAt});

/// Ekran otvoren s Dashboarda ga prekrije i brojevi tada zastare, jer administrator tamo može riješiti zahtjev. Učitaju
/// se ponovo tek kad se Dashboard opet vidi, preko "Nazad" ili menija.
final dashboardProvider = FutureProvider.autoDispose<DashboardData>((ref) async {
  // Riverpod ne prima izmjenu stanja usred samog nastavka, pa ide odmah poslije njega
  ref.onResume(
    () => Future.microtask(() {
      if (ref.mounted) {
        ref.invalidateSelf();
      }
    }),
  );
  final range = ref.watch(dashboardRangeProvider);
  final data = await ref.read(adminDashboardRepositoryProvider).get(range);
  return (data: data, loadedAt: DateTime.now());
}, retry: noRetry);
