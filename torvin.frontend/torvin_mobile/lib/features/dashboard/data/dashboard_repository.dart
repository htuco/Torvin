import 'package:torvin_core/torvin_core.dart';

import 'dashboard_models.dart';

/// Poziv Početne prijavljenog korisnika. Vlasnika server uzima iz tokena.
class DashboardRepository {
  const DashboardRepository(this._api);

  final ApiClient _api;

  Future<DashboardResponse> get() async => DashboardResponse.fromJson((await _api.get('/dashboard'))!);
}
