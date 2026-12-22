import 'package:torvin_core/torvin_core.dart';

import 'admin_dashboard_response.dart';

/// Admin dashboard (`admin/dashboard`): sve brojke, grafikon i posljednje transakcije jednim pozivom.
class AdminDashboardRepository {
  const AdminDashboardRepository(this._api);

  final ApiClient _api;

  Future<AdminDashboardResponse> get(AdminDashboardRange range) async =>
      AdminDashboardResponse.fromJson((await _api.get('/admin/dashboard', query: {'range': range.apiName}))!);
}
